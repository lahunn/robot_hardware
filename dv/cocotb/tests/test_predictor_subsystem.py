import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import random

def pack_sphere(cx, cy, cz, r2, sphere_idx, link_id, valid):
    def to_q2_14(val): return int(val) & 0xFFFF
    packed_val = 0
    packed_val |= to_q2_14(cx) << 59
    packed_val |= to_q2_14(cy) << 43
    packed_val |= to_q2_14(cz) << 27
    packed_val |= to_q2_14(r2) << 11
    packed_val |= (sphere_idx & 0x3F) << 5
    packed_val |= (link_id & 0xF) << 1
    packed_val |= (1 if valid else 0) << 0
    return packed_val

def pack_array(sphere_list):
    packed_val = 0
    for i, val in enumerate(sphere_list):
        packed_val |= (val << (75 * i))
    return packed_val

async def reset_dut(dut):
    dut.rst_n.value = 0
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

async def write_cht(dut, bank, addr, coll_cnt, noncoll_cnt):
    dut.update_we_i.value = 1
    dut.update_bank_i.value = bank
    dut.update_addr_i.value = addr
    dut.update_wdata_i.value = ((coll_cnt & 0xF) << 4) | (noncoll_cnt & 0xF)
    await RisingEdge(dut.clk)
    dut.update_we_i.value = 0
    await RisingEdge(dut.clk)

async def drive_sgu(dut, spheres):
    dut.sgu_valid_i.value = 1
    dut.sgu_data_i.value = pack_array(spheres)
    while True:
        await RisingEdge(dut.clk)
        if dut.sgu_ready_o.value == 1:
            break
    dut.sgu_valid_i.value = 0

@cocotb.test()
async def test_pred_pipeline_flow(dut):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    dut.cfg_shift_i.value = 1
    dut.q_coll_full_i.value = 0
    dut.q_noncoll_full_i.value = 0
    
    await write_cht(dut, bank=0, addr=0, coll_cnt=0, noncoll_cnt=10)
    
    spheres = [pack_sphere(0, 0, 0, 100, 0, 0, 1)] + [pack_sphere(0,0,0,0,0,0,0)]*3
    
    await drive_sgu(dut, spheres)
    
    await Timer(1, units='ns')
    assert dut.q_noncoll_we_o.value == 1
    assert dut.q_coll_we_o.value == 0
    dut._log.info("Basic Pipeline Flow Passed")

@cocotb.test()
async def test_pred_collision_routing(dut):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    dut.cfg_shift_i.value = 1
    dut.q_coll_full_i.value = 0
    dut.q_noncoll_full_i.value = 0
    
    await write_cht(dut, bank=7, addr=0, coll_cnt=10, noncoll_cnt=0)
    
    spheres = [pack_sphere(0x1000, 0x1000, 0x1000, 100, 5, 0, 1)] + [pack_sphere(0,0,0,0,0,0,0)]*3
    await drive_sgu(dut, spheres)
    
    await Timer(1, units='ns')
    assert dut.q_coll_we_o.value == 1
    assert dut.q_noncoll_we_o.value == 0
    dut._log.info("Collision Routing Passed")

@cocotb.test()
async def test_pred_ratio_boundary(dut):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    dut.cfg_shift_i.value = 2
    
    await write_cht(dut, bank=0, addr=1, coll_cnt=3, noncoll_cnt=12)
    await write_cht(dut, bank=0, addr=2, coll_cnt=4, noncoll_cnt=12)
    
    spheres = [0]*4
    spheres[0] = pack_sphere(0, 0, 0x2000, 100, 10, 0, 1)
    spheres[1] = pack_sphere(0, 0, 0x4000, 100, 11, 0, 1)
    
    dut.sgu_valid_i.value = 1
    dut.sgu_data_i.value = pack_array(spheres)
    
    # T1: Stall (Conflict)
    await RisingEdge(dut.clk)
    assert dut.sgu_ready_o.value == 0
    
    # T2: Stall (Data fetch)
    await RisingEdge(dut.clk)
    assert dut.sgu_ready_o.value == 0
    
    # T3: Ready (All Done)
    await RisingEdge(dut.clk)
    assert dut.sgu_ready_o.value == 1
    dut.sgu_valid_i.value = 0
    
    # T4: Output Ready
    await Timer(1, units='ns')
    assert dut.q_noncoll_we_o.value == 1, "Lane 0 (Safe) output"
    wdata = int(dut.q_noncoll_wdata_o.value)
    id_0 = (wdata >> 69) & 0x3F
    assert id_0 == 10
    
    assert dut.q_coll_we_o.value == 1, "Lane 1 (Coll) output"
    id_1 = (int(dut.q_coll_wdata_o.value) >> 69) & 0x3F
    assert id_1 == 11
    
    dut._log.info("Ratio Prediction & Bank Conflict Passed")

@cocotb.test()
async def test_multiple_collisions(dut):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    dut.cfg_shift_i.value = 0
    
    await write_cht(dut, bank=0, addr=0, coll_cnt=10, noncoll_cnt=0)
    await write_cht(dut, bank=1, addr=0, coll_cnt=10, noncoll_cnt=0)
    
    spheres = [0]*4
    spheres[0] = pack_sphere(0, 0, 0, 100, 20, 0, 1)
    spheres[1] = pack_sphere(0, 0, 0x1000, 100, 21, 0, 1)
    
    await drive_sgu(dut, spheres)
    
    # T2: First Collision
    await Timer(1, units='ns')
    assert dut.q_coll_we_o.value == 1
    id_A = (int(dut.q_coll_wdata_o.value) >> 69) & 0x3F
    
    # T3: Second Collision (REPLAY state)
    await RisingEdge(dut.clk)
    await Timer(1, units='ns')
    
    dut._log.info(f"T3 State: {dut.state.value} Stall: {dut.stall_pipeline.value}")
    
    assert dut.sgu_ready_o.value == 0, "Should stall during REPLAY"
    
    assert dut.q_coll_we_o.value == 1
    id_B = (int(dut.q_coll_wdata_o.value) >> 69) & 0x3F
    
    assert {id_A, id_B} == {20, 21}
    
    dut._log.info("Multiple Collisions Test Passed")
