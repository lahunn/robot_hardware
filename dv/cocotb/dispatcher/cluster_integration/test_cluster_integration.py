import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
from cocotb.result import TestFailure
import random

# -----------------------------------------------------------------------------
# Constants & Helpers
# -----------------------------------------------------------------------------
TASK_WIDTH = 80
PARALLELISM = 4
NUM_CDUS = 4

def pack_task(valid=1, link_id=0, sphere_idx=0, cx=0, cy=0, cz=0, r2=0):
    """Packs fields into the 80-bit cdu_task_t format."""
    val = 0
    val |= (valid & 0x1) << 79
    val |= (link_id & 0xF) << 75
    val |= (sphere_idx & 0x3F) << 69
    val |= (int(cx) & 0xFFFF) << 53
    val |= (int(cy) & 0xFFFF) << 37
    val |= (int(cz) & 0xFFFF) << 21
    val |= (int(r2) & 0xFFFF) << 5
    # Bits 0-4 are padding
    return val

def unpack_task(val):
    """Unpacks integer into dictionary."""
    valid = (val >> 79) & 0x1
    link_id = (val >> 75) & 0xF
    sphere_idx = (val >> 69) & 0x3F
    cx = (val >> 53) & 0xFFFF
    cy = (val >> 37) & 0xFFFF
    cz = (val >> 21) & 0xFFFF
    r2 = (val >> 5) & 0xFFFF
    return {
        "valid": valid,
        "link_id": link_id,
        "sphere_idx": sphere_idx,
        "cx": cx, "cy": cy, "cz": cz, "r2": r2
    }

async def setup_dut(dut):
    """Resets the DUT and starts the clock."""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    
    dut.rst_n.value = 0
    dut.soft_rst_n_i.value = 0
    dut.all_preds_done_i.value = 0
    dut.predictor_idle_i.value = 0
    dut.q_coll_we_i.value = 0
    dut.q_coll_wdata_i.value = 0
    dut.q_noncoll_we_i.value = 0
    dut.q_noncoll_wdata_i.value = 0
    dut.result_ready_i.value = 0
    dut.cfg_we_i.value = 0
    dut.cfg_addr_i.value = 0
    dut.cfg_data_i.value = 0
    
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1
    await RisingEdge(dut.clk)

async def drive_noncoll_tasks(dut, tasks):
    """
    Drives up to PARALLELISM tasks into the non-collision queue.
    'tasks' is a list of integers.
    """
    packed_val = 0
    for i in range(PARALLELISM):
        t = tasks[i] if i < len(tasks) else 0
        packed_val |= (t << (i * TASK_WIDTH))
        
    dut.q_noncoll_wdata_i.value = packed_val
    dut.q_noncoll_we_i.value = 1
    await RisingEdge(dut.clk)
    dut.q_noncoll_we_i.value = 0

async def init_dem(dut):
    """Initialize DEM with a dummy root node (empty)."""
    # Write to Address 0: Child Status = 0 (Leaf), Base Index = 0
    # octree_node_t: {16b child_status, 8b child_base_idx}
    # We write 0 to make it a leaf node immediately -> minimal processing time
    dut.cfg_addr_i.value = 0
    dut.cfg_data_i.value = 0 
    dut.cfg_we_i.value = 1
    await RisingEdge(dut.clk)
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)

# -----------------------------------------------------------------------------
# Tests
# -----------------------------------------------------------------------------

@cocotb.test()
async def test_integration_throughput(dut):
    """
    Verify high throughput dispatch and result collection.
    - Initialize DEM with dummy data (quick processing).
    - Flood Dispatcher with tasks.
    - Ensure all tasks flow through to Result Interface.
    """
    await setup_dut(dut)
    await init_dem(dut)
    
    dut.result_ready_i.value = 0xF # Always ready to accept results
    
    # 1. Generate Tasks
    NUM_TASKS = 64
    tasks = [pack_task(valid=1, sphere_idx=i) for i in range(NUM_TASKS)]
    
    # 2. Feed Tasks in Background
    async def feeder():
        for i in range(0, NUM_TASKS, 4):
            # Wait if fifo full (simplified check, assumes DUT handles flow control)
            while dut.q_noncoll_full_o.value == 1:
                await RisingEdge(dut.clk)
            await drive_noncoll_tasks(dut, tasks[i:i+4])
        
        dut.all_preds_done_i.value = 1
        
    cocotb.start_soon(feeder())
    
    # 3. Collect Results
    received_count = 0
    received_ids = set()
    
    timeout = 2000 # cycles
    for _ in range(timeout):
        await RisingEdge(dut.clk)
        
        # Check result valid bits
        valid_mask = dut.result_valid_o.value.integer
        if valid_mask != 0:
            for i in range(NUM_CDUS):
                if (valid_mask >> i) & 1:
                    # Extract result
                    # Note: cdu_result_t struct packing depends on SV definition.
                    # Assuming sphere_idx is reachable or just counting completions.
                    # For simplicity, we trust the count here.
                    received_count += 1
                    
        if received_count >= NUM_TASKS:
            break
            
    dut._log.info(f"Received {received_count}/{NUM_TASKS} results")
    assert received_count == NUM_TASKS, f"Lost tasks! Expected {NUM_TASKS}, got {received_count}"

@cocotb.test()
async def test_integration_stall_recovery(dut):
    """
    Verify system recovers from stalls.
    - Stop accepting results (Back-pressure from Result Collector).
    - This should back-pressure CDUs -> Dispatcher -> Queue.
    - Then resume.
    """
    await setup_dut(dut)
    await init_dem(dut)
    
    # 1. Send some tasks
    tasks = [pack_task(valid=1, sphere_idx=i) for i in range(16)]
    for i in range(0, 16, 4):
        await drive_noncoll_tasks(dut, tasks[i:i+4])
        
    dut.all_preds_done_i.value = 1
    
    # 2. Assert Result Back-pressure immediately
    dut.result_ready_i.value = 0 
    
    # Wait some time (tasks processed by CDUs but stuck at output)
    for _ in range(50):
        await RisingEdge(dut.clk)
        
    # Verify no results lost (none should be accepted yet strictly speaking, 
    # but protocols vary. Here we check eventually)
    
    # 3. Release Back-pressure
    dut.result_ready_i.value = 0xF
    
    received_count = 0
    for _ in range(200):
        await RisingEdge(dut.clk)
        valid_mask = dut.result_valid_o.value.integer
        if valid_mask != 0:
            for i in range(NUM_CDUS):
                if (valid_mask >> i) & 1:
                    received_count += 1
        if received_count >= 16:
            break
            
    assert received_count == 16, f"Stall recovery failed. Got {received_count}"
