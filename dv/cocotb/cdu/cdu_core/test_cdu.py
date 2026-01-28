import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge, Timer
import random
import os
import sys

# Add path for common utils
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'common')))
from dem_config import load_hex_file

def float_to_q214(val):
    scaled = int(round(val * (1 << 14)))
    if scaled > 32767: scaled = 32767
    if scaled < -32768: scaled = -32768
    return scaled & 0xFFFF

def q214_to_float(val):
    if val & 0x8000:
        val -= 0x10000
    return val / (1 << 14)

def pack_cdu_task(valid, link_id, sphere_idx, cx, cy, cz, r2):
    res = 0
    res |= (valid & 0x1) << 79
    res |= (link_id & 0xF) << 75
    res |= (sphere_idx & 0x3F) << 69
    res |= (float_to_q214(cx)) << 53
    res |= (float_to_q214(cy)) << 37
    res |= (float_to_q214(cz)) << 21
    res |= (float_to_q214(r2)) << 5
    res |= (0 & 0x1F) # padding
    return res

def unpack_cdu_result(val):
    res = {}
    res['collision'] = (val >> 54) & 0x1
    res['sphere_idx'] = (val >> 48) & 0x3F
    return res

async def run_one_task(dut, valid, link_id, sphere_idx, cx, cy, cz, r2):
    """Helper to issue a task and wait for result."""
    dut.task_payload_i.value = pack_cdu_task(valid, link_id, sphere_idx, cx, cy, cz, r2)
    dut.task_valid_i.value = 1
    await RisingEdge(dut.clk)
    dut.task_valid_i.value = 0
    
    timeout = 3000
    for i in range(timeout):
        await RisingEdge(dut.clk)
        if dut.result_valid_o.value:
            res = unpack_cdu_result(dut.result_payload_o.value.integer)
            return res
    return None

@cocotb.test()
async def test_cdu_core_comprehensive(dut):
    """Comprehensive test for CDU core with various scenarios."""
    
    clock = Clock(dut.clk, 1, units="ns")
    cocotb.start_soon(clock.start())
    
    # Reset
    dut.rst_n.value = 0
    dut.task_valid_i.value = 0
    dut.result_ready_i.value = 1
    dut.dem_rdata_i.value = 0
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    # 1. Load Octree Map
    # Locate hex file
    hex_path = "octree_map.hex"
    if not os.path.exists(hex_path):
        hex_path = "../../octree_map.hex"
        
    map_data = load_hex_file(hex_path)
            
    async def dem_responder():
        while True:
            await RisingEdge(dut.clk)
            if dut.dem_re_o.value:
                addr = dut.dem_addr_o.value.integer
                await Timer(0.1, units="ns")
                if addr < len(map_data):
                    dut.dem_rdata_i.value = map_data[addr]
                else:
                    dut.dem_rdata_i.value = 0
                    
    cocotb.start_soon(dem_responder())

    # --- Test Cases ---
    
    # Obstacle 1: Center (0.4, 0.4, -0.4), half_ext 0.1
    # Obstacle 2: Center (-0.4, -0.4, 0.4), half_ext 0.1

    test_scenarios = [
        # { "name": "Collision 1 (Center)", "pos": (0.4, 0.4, -0.4), "r2": 0.0025, "exp": 1 },
        { "name": "Collision 1 (Edge)",   "pos": (0.31, 0.31, -0.31), "r2": 0.0001, "exp": 1 },
        { "name": "Safe (Origin)",       "pos": (0.0, 0.0, 0.0), "r2": 0.01, "exp": 0 },
        { "name": "Safe (Far Corner)",   "pos": (0.8, 0.8, 0.8), "r2": 0.01, "exp": 0 },
        { "name": "Collision 2 (Center)", "pos": (-0.4, -0.4, 0.4), "r2": 0.0025, "exp": 1 },
        { "name": "Collision 2 (Near)",   "pos": (-0.45, -0.45, 0.45), "r2": 0.0025, "exp": 1 },
        { "name": "Safe (Between)",      "pos": (0.4, -0.4, 0.0), "r2": 0.01, "exp": 0 },
    ]

    for i, ts in enumerate(test_scenarios):
        dut._log.info(f"Running Case {i}: {ts['name']} at {ts['pos']}")
        res = await run_one_task(dut, 1, 0, i, ts['pos'][0], ts['pos'][1], ts['pos'][2], ts['r2'])
        
        if res is None:
            dut._log.error(f"Case {i} failed: Timeout")
            assert False, f"Timeout in case {i}"
            
        dut._log.info(f"Case {i} result: collision={res['collision']}")
        assert res['collision'] == ts['exp'], f"Mismatch in {ts['name']}: expected {ts['exp']}, got {res['collision']}"
        await RisingEdge(dut.clk)

    dut._log.info("All comprehensive test cases passed!")
    await Timer(50, units="ns")
