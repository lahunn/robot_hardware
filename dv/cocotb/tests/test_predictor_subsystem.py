import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import random

# Helper to pack sphere input (reused from spatial_hasher test)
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
    """Flatten list of 75-bit integers into one large integer for packed array"""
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
    """Write to CHT via update port"""
    dut.update_we_i.value = 1
    dut.update_bank_i.value = bank
    dut.update_addr_i.value = addr
    # Data format: [7:4] coll, [3:0] noncoll
    dut.update_wdata_i.value = ((coll_cnt & 0xF) << 4) | (noncoll_cnt & 0xF)
    await RisingEdge(dut.clk)
    dut.update_we_i.value = 0
    # Wait one cycle for safety
    await RisingEdge(dut.clk)

@cocotb.test()
async def test_pred_pipeline_flow(dut):
    """Test Basic Pipeline Flow: Safe Sphere"""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    
    dut.cfg_shift_i.value = 1 # S=1 (Threshold = NonColl >> 1)
    dut.q_coll_full_i.value = 0
    dut.q_noncoll_full_i.value = 0
    
    # 1. Prepare CHT: Make location (0,0,0) safe.
    # Hash(0,0,0) -> Bank 0, Row 0.
    # Set Coll=0, NonColl=10.
    await write_cht(dut, bank=0, addr=0, coll_cnt=0, noncoll_cnt=10)
    
    # 2. Drive Input: One sphere at (0,0,0)
    await RisingEdge(dut.clk)
    dut.sgu_valid_i.value = 1
    
    # Pack 4 spheres. Lane 0 is valid safe. Others invalid.
    spheres = []
    spheres.append(pack_sphere(0, 0, 0, 100, 0, 0, 1)) # Lane 0
    spheres.append(pack_sphere(0, 0, 0, 0, 0, 0, 0))   # Lane 1
    spheres.append(pack_sphere(0, 0, 0, 0, 0, 0, 0))   # Lane 2
    spheres.append(pack_sphere(0, 0, 0, 0, 0, 0, 0))   # Lane 3
    
    # Assign to packed array inputs
    dut.sgu_data_i.value = pack_array(spheres)
    
    # 3. Wait and check output
    # Input consumed at T1 edge.
    # Output expected at T4 edge (Stage 1->2->3->Out). 3 cycles latency.
    
    # Cycle 1
    await RisingEdge(dut.clk)
    dut.sgu_valid_i.value = 0 # Single burst
    
    # Cycle 2
    await RisingEdge(dut.clk)
    
    # Cycle 3
    await RisingEdge(dut.clk)
    
    # Cycle 4: Check Output
    await Timer(1, units='ns') # Check combinational output
    
    # Expect: q_noncoll_we_o = 1, q_coll_we_o = 0
    assert dut.q_noncoll_we_o.value == 1, "Should write to Safe Queue"
    assert dut.q_coll_we_o.value == 0, "Should NOT write to Collision Queue"
    
    dut._log.info("Basic Pipeline Flow Passed")

@cocotb.test()
async def test_pred_collision_routing(dut):
    """Test Collision Routing"""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    
    dut.cfg_shift_i.value = 1
    dut.q_coll_full_i.value = 0
    dut.q_noncoll_full_i.value = 0
    
    # 1. Prepare CHT: Make location (1000, 1000, 1000) collision prone.
    # Hash(0x1000, 0x1000, 0x1000) -> idx=1.
    # Bank = {1,1,1} = 7. Row = {0,0,0} = 0.
    await write_cht(dut, bank=7, addr=0, coll_cnt=10, noncoll_cnt=0)
    
    # 2. Drive Input
    await RisingEdge(dut.clk)
    dut.sgu_valid_i.value = 1
    
    # Lane 0: Collision Sphere
    spheres = [0]*4
    spheres[0] = pack_sphere(0x1000, 0x1000, 0x1000, 100, 5, 0, 1)
    dut.sgu_data_i.value = pack_array(spheres)
    
    await RisingEdge(dut.clk)
    dut.sgu_valid_i.value = 0
    
    # Wait latency (3 cycles)
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    await Timer(1, units='ns')
    
    assert dut.q_coll_we_o.value == 1, "Should write to Collision Queue"
    assert dut.q_noncoll_we_o.value == 0, "Should NOT write to Safe Queue"
    
    # Verify task data (sphere_idx = 5)
    # Extract sphere_idx from task struct.
    # Task layout: ... sphere_idx[10:5] ...
    # Wait, cdu_task_t in RTL:
    # typedef struct packed {
    #     logic                    valid;       // 79
    #     logic [LINK_IDX_W-1:0]   link_id;     // 78:75 (4 bits)
    #     logic [SPHERE_IDX_W-1:0] sphere_idx;  // 74:69 (6 bits)
    #     ...
    # }
    task_val = int(dut.q_coll_wdata_o.value)
    sphere_idx = (task_val >> 69) & 0x3F
    assert sphere_idx == 5, f"Incorrect Sphere ID. Got {sphere_idx}"
    
    dut._log.info("Collision Routing Passed")

@cocotb.test()
async def test_pred_ratio_boundary(dut):
    """Test Ratio Prediction Logic"""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    
    dut.cfg_shift_i.value = 2 # S=2 (Threshold = NonColl >> 2)
    # NonColl=12 -> Threshold = 3.
    # Case A: Coll=3. 3 > 3 is False -> Safe.
    # Case B: Coll=4. 4 > 3 is True -> Coll.
    
    # Setup CHT
    # Bank 0, Addr 1 -> Case A
    await write_cht(dut, bank=0, addr=1, coll_cnt=3, noncoll_cnt=12)
    # Bank 0, Addr 2 -> Case B
    await write_cht(dut, bank=0, addr=2, coll_cnt=4, noncoll_cnt=12)
    
    # Prepare Inputs
    # Sphere A (Safe Case): cx=0, cy=0, cz=0x2000. (Bank 0, Row 1)
    # Sphere B (Coll Case): cx=0, cy=0, cz=0x4000. (idx_z=4 -> row=2. Bank 0)
    
    await RisingEdge(dut.clk)
    dut.sgu_valid_i.value = 1
    
    spheres = [0]*4
    spheres[0] = pack_sphere(0, 0, 0x2000, 100, 10, 0, 1) # Expected Safe
    spheres[1] = pack_sphere(0, 0, 0x4000, 100, 11, 0, 1) # Expected Coll
    dut.sgu_data_i.value = pack_array(spheres)
    
    await RisingEdge(dut.clk)
    dut.sgu_valid_i.value = 0
    
    # Latency wait
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    
    # At output cycle:
    # We have mixed outputs!
    # L0 is Safe -> q_noncoll
    # L1 is Coll -> q_coll
    
    await Timer(1, units='ns')
    
    # Check Coll Queue
    assert dut.q_coll_we_o.value == 1
    # Check ID
    task_coll = int(dut.q_coll_wdata_o.value)
    id_coll = (task_coll >> 69) & 0x3F
    assert id_coll == 11, f"Expected Sphere 11 in Coll Queue, got {id_coll}"
    
    # Check Safe Queue
    assert dut.q_noncoll_we_o.value == 1
    
    # Check bits. q_noncoll_wdata_o is array[4].
    wdata_flat = int(dut.q_noncoll_wdata_o.value)
    
    # Task 0 (LSB 80 bits).
    task_0 = wdata_flat & ((1<<80)-1)
    # Check valid bit [79]
    valid_0 = (task_0 >> 79) & 1
    id_0 = (task_0 >> 69) & 0x3F
    
    assert valid_0 == 1, "Lane 0 should be valid in Safe Queue"
    assert id_0 == 10, f"Expected Sphere 10 in Safe Queue, got {id_0}"
    
    # Task 1 (Next 80 bits) should be INVALID (because it went to Coll Queue)
    task_1 = (wdata_flat >> 80) & ((1<<80)-1)
    valid_1 = (task_1 >> 79) & 1
    assert valid_1 == 0, "Lane 1 should be invalid in Safe Queue"
    
    dut._log.info("Ratio Prediction Passed")

@cocotb.test()
async def test_multiple_collisions(dut):
    """Test Serializer with Multiple Collisions"""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    
    dut.cfg_shift_i.value = 0 # Strict check
    
    # L0 -> Bank 0 (Coll)
    # L1 -> Bank 1 (Coll)
    await write_cht(dut, bank=0, addr=0, coll_cnt=10, noncoll_cnt=0)
    await write_cht(dut, bank=1, addr=0, coll_cnt=10, noncoll_cnt=0)
    
    # Drive inputs
    await RisingEdge(dut.clk)
    dut.sgu_valid_i.value = 1
    
    spheres = [0]*4
    # L0: (0,0,0) -> B0
    spheres[0] = pack_sphere(0, 0, 0, 100, 20, 0, 1)
    # L1: (0,0,0x1000) -> B1
    spheres[1] = pack_sphere(0, 0, 0x1000, 100, 21, 0, 1)
    dut.sgu_data_i.value = pack_array(spheres)
    
    await RisingEdge(dut.clk)
    dut.sgu_valid_i.value = 0
    
    # Wait for outputs
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    
    # T4: First Collision should come out.
    await Timer(1, units='ns')
    assert dut.q_coll_we_o.value == 1
    task_A = int(dut.q_coll_wdata_o.value)
    id_A = (task_A >> 69) & 0x3F
    
    # Check Stall
    assert dut.sgu_ready_o.value == 0, "Should stall SGU during serialization"
    
    # T5: Second Collision
    await RisingEdge(dut.clk)
    await Timer(1, units='ns')
    assert dut.q_coll_we_o.value == 1
    task_B = int(dut.q_coll_wdata_o.value)
    id_B = (task_B >> 69) & 0x3F
    
    assert id_A != id_B, "Should output different spheres"
    assert {id_A, id_B} == {20, 21}
    
    # Check Stall Released
    assert dut.sgu_ready_o.value == 1
    
    dut._log.info("Multiple Collisions Test Passed")
