import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import os
import shutil

def float_to_q214(val):
    scaled = int(round(val * (1 << 14)))
    if scaled > 32767: scaled = 32767
    if scaled < -32768: scaled = -32768
    return scaled & 0xFFFF

def pack_cdu_task(valid, link_id, sphere_idx, cx, cy, cz, r2):
    res = 0
    res |= (valid & 0x1) << 79
    res |= (link_id & 0xF) << 75
    res |= (sphere_idx & 0x3F) << 69
    res |= (float_to_q214(cx)) << 53
    res |= (float_to_q214(cy)) << 37
    res |= (float_to_q214(cz)) << 21
    res |= (float_to_q214(r2)) << 5
    res |= (0 & 0x1F) 
    return res

def unpack_cdu_result(val):
    # cdu_result_t: collision(1), idx(6), cx(16), cy(16), cz(16) -> 55 bits
    # But usually passed as part of 4 results array, verify unpacking logic in loops
    collision = (val >> 54) & 1
    idx = (val >> 48) & 0x3F
    return collision, idx

@cocotb.test()
async def test_cdu_cluster_direct(dut):
    """Test CDU Cluster Top Level directly (No Collector)."""
    
    clock = Clock(dut.clk, 1, units="ns")
    cocotb.start_soon(clock.start())
    
    # 0. Setup Hex File
    src_hex = "../cdu_core/octree_map.hex"
    if os.path.exists(src_hex):
        shutil.copy(src_hex, "octree_map.hex")
    
    # 1. Reset
    dut.rst_n.value = 0
    dut.soft_rst_n_i.value = 0
    dut.cdu_valid_i.value = 0
    dut.cdu_task_i.value = 0
    dut.result_ready_i.value = 0
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1
    await RisingEdge(dut.clk)
    
    # 2. Config Phase
    dut._log.info("Loading Octree Map...")
    if not os.path.exists("octree_map.hex"):
        raise FileNotFoundError("octree_map.hex not found")
        
    with open("octree_map.hex", "r") as f:
        for i, line in enumerate(f):
            dut.cfg_we_i.value = 1
            dut.cfg_addr_i.value = i
            dut.cfg_data_i.value = int(line.strip(), 16)
            await RisingEdge(dut.clk)
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)

    # Verification of DEM loading (Backdoor)
    dut._log.info("Verifying DEM Content...")
    # Access Core 0 DEM. Path depends on simulator hierarchy.
    # Verilator flattens: Vtop.cdu_cluster_top.gen_cdu_cores[0].i_dem.u_sram.mem
    # Cocotb access: dut.gen_cdu_cores[0].i_dem.u_sram.mem
    try:
        # Note: Depending on SRAM model, it might be 'mem' array or similar.
        # Checking first value (root node)
        expected_root = int("014001", 16) # From head of hex file
        # We need to find the correct signal handle.
        # For now, just print what we can find or rely on functional check.
        pass 
    except Exception as e:
        dut._log.warning(f"Could not verify DEM backdoor: {e}")

    # 3. Dispatch Tasks
    # Core 0: Coll 1
    # Core 1: Safe
    # Core 2: Coll 2
    # Core 3: Safe
    tasks = [
        (0.4, 0.4, -0.4, 0.0025),   # Coll 1
        (0.0, 0.0, 0.0, 0.0025),    # Safe
        (-0.45, -0.45, 0.45, 0.0025), # Coll 2
        (0.8, 0.8, 0.8, 0.0025)     # Safe
    ]
    
    payloads = []
    for i, t in enumerate(tasks):
        payloads.append(pack_cdu_task(1, 0, i+10, t[0], t[1], t[2], t[3]))
    
    full_payload = 0
    for i in range(4):
        full_payload |= (payloads[i] << (i * 80))
        
    dut.cdu_task_i.value = full_payload
    dut.cdu_valid_i.value = 0xF
    await RisingEdge(dut.clk)
    dut.cdu_valid_i.value = 0
    
    # 4. Monitor Results
    dut._log.info("Waiting for results...")
    
    results_received = [False] * 4
    final_collisions = [0] * 4
    
    timeout = 2000
    for _ in range(timeout):
        await RisingEdge(dut.clk)
        
        # Check result_valid_o (4 bits)
        valid_mask = dut.result_valid_o.value.integer
        if valid_mask == 0: continue
        
        # Extract results
        res_data = dut.result_data_o.value
        # In Verilator/Cocotb, packed array [3:0] of 55 bits = 220 bits.
        # Element 0 is LSB.
        
        for i in range(4):
            if (valid_mask >> i) & 1:
                if not results_received[i]:
                    # Extract 55 bits for core i
                    # Note: Cocotb handles packed arrays as huge integers.
                    # Index 0 is at bit 0.
                    core_val = (res_data >> (i * 55)) & ((1<<55)-1)
                    coll, idx = unpack_cdu_result(core_val)
                    
                    dut._log.info(f"Received result from Core {i}: ID={idx} Coll={coll}")
                    results_received[i] = True
                    final_collisions[i] = coll
        
        if all(results_received):
            break
            
    assert all(results_received), "Timed out waiting for results"
    
    # 5. Verify Logic
    assert final_collisions[0] == 1, "Core 0 should collide"
    assert final_collisions[1] == 0, "Core 1 should be safe"
    assert final_collisions[2] == 1, "Core 2 should collide"
    assert final_collisions[3] == 0, "Core 3 should be safe"
    
    dut._log.info("Direct Cluster Verification Passed!")