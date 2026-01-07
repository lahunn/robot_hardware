import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge, Timer
import random
import os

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

@cocotb.test()
async def test_cdu_cluster_full_flow(dut):
    """Test CDU Cluster: Config, Parallel Execution, and Sticky Results."""
    
    clock = Clock(dut.clk, 1, units="ns")
    cocotb.start_soon(clock.start())
    
    # Reset
    dut.rst_n.value = 0
    dut.batch_start_i.value = 0
    dut.all_preds_done_i.value = 0
    dut.cdu_valid_i.value = 0
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    # 1. Load Octree Map via Configuration Interface (Broadcasting)
    dut._log.info("Loading Octree Map into all DEMs...")
    hex_path = "../../octree_map.hex"
    if not os.path.exists(hex_path): hex_path = "octree_map.hex"
    
    with open(hex_path, "r") as f:
        for i, line in enumerate(f):
            dut.cfg_we_i.value = 1
            dut.cfg_addr_i.value = i
            dut.cfg_data_i.value = int(line.strip(), 16)
            await RisingEdge(dut.clk)
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)

    # 2. Start a New Batch
    dut.batch_start_i.value = 1
    await RisingEdge(dut.clk)
    dut.batch_start_i.value = 0
    await RisingEdge(dut.clk)
    
    # 3. Parallel Dispatch to 4 Cores
    # Core 0: Collision (Obstacle 1 Center)
    # Core 1: Safe (Origin)
    # Core 2: Collision (Obstacle 2 Near)
    # Core 3: Safe (Far Corner)
    
    tasks = [
        (0.4, 0.4, -0.4, 0.0025),   # Coll 1
        (0.0, 0.0, 0.0, 0.0025),    # Safe
        (-0.45, -0.45, 0.45, 0.0025), # Coll 2
        (0.8, 0.8, 0.8, 0.0025)     # Safe
    ]
    
    dut._log.info("Dispatching 4 parallel tasks...")
    for i in range(4):
        # We need to set task i when Core i is ready
        assert dut.cdu_ready_o[i].value == 1, f"Core {i} should be idle"
        
    # Set all 4 lanes
    payloads = []
    for i, t in enumerate(tasks):
        payloads.append(pack_cdu_task(1, 0, i+10, t[0], t[1], t[2], t[3]))
    
    # Use a loop to drive individual packed elements if dut.cdu_task_i is flattened
    # In Verilator, cdu_task_i [3:0] is 4 * 80 = 320 bits
    full_payload = 0
    for i in range(4):
        full_payload |= (payloads[i] << (i * 80))
    
    dut.cdu_task_i.value = full_payload
    dut.cdu_valid_i.value = 0xF # Trigger all 4
    await RisingEdge(dut.clk)
    dut.cdu_valid_i.value = 0
    
    # 4. Signal that no more tasks are coming
    dut.all_preds_done_i.value = 1
    
    # 5. Wait for Batch Complete (done_o)
    dut._log.info("Waiting for batch completion interrupt...")
    timeout = 2000
    found_done = False
    for i in range(timeout):
        await RisingEdge(dut.clk)
        if dut.done_o.value == 1:
            found_done = True
            break
            
    assert found_done, "Batch complete interrupt (done_o) timed out"
    dut._log.info(f"Batch completed at T={cocotb.utils.get_sim_time('ns')}ns")
    
    # 6. Verify Results
    # Sticky bit should be 1 because Core 0 and Core 2 hit obstacles
    dut._log.info(f"Final Sticky Collision Flag: {dut.collision_o.value}")
    assert dut.collision_o.value == 1, "Sticky collision flag should be 1"
    
    # 7. Start another batch with ALL safe tasks
    dut._log.info("Starting a new batch with safe-only tasks...")
    dut.batch_start_i.value = 1
    await RisingEdge(dut.clk)
    dut.batch_start_i.value = 0
    dut.all_preds_done_i.value = 0
    
    safe_tasks = [(0.0, 0.0, 0.0, 0.0025)] * 4
    full_payload = 0
    for i in range(4):
        full_payload |= (pack_cdu_task(1, 0, i+20, 0, 0, 0, 0.0025) << (i * 80))
    
    dut.cdu_task_i.value = full_payload
    dut.cdu_valid_i.value = 0xF
    await RisingEdge(dut.clk)
    dut.cdu_valid_i.value = 0
    dut.all_preds_done_i.value = 1
    
    # Wait for done
    for i in range(timeout):
        await RisingEdge(dut.clk)
        if dut.done_o.value == 1: break
        
    dut._log.info(f"Safe Batch Final Collision Flag: {dut.collision_o.value}")
    assert dut.collision_o.value == 0, "Sticky collision flag should be 0 for safe batch"

    await Timer(50, units="ns")
