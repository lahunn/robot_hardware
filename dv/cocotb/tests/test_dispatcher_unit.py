import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge, Timer
import random

def pack_cdu_task(valid, link_id, sphere_idx, cx, cy, cz, r2):
    res = 0
    res |= (valid & 0x1) << 79
    res |= (link_id & 0xF) << 75
    res |= (sphere_idx & 0x3F) << 69
    res |= (int(cx) & 0xFFFF) << 53
    res |= (int(cy) & 0xFFFF) << 37
    res |= (int(cz) & 0xFFFF) << 21
    res |= (int(r2) & 0xFFFF) << 5
    res |= (0 & 0x1F) 
    return res

@cocotb.test()
async def test_dispatcher_priority_and_lazy(dut):
    """Test priority, lazy scheduling, and bubble filtering."""
    
    clock = Clock(dut.clk, 1, units="ns")
    cocotb.start_soon(clock.start())
    
    # Helper to reset state
    async def do_reset():
        dut.rst_n.value = 0
        dut.global_stop.value = 1 # Flush FIFOs
        await RisingEdge(dut.clk)
        dut.rst_n.value = 1
        dut.global_stop.value = 0
        dut.all_preds_done_i.value = 0
        dut.q_coll_we_i.value = 0
        dut.q_noncoll_we_i.value = 0
        dut.cdu_ready_i.value = 0xF
        await RisingEdge(dut.clk)

    await do_reset()
    
    # 1. Test Lazy Scheduling
    dut._log.info("Testing Lazy Scheduling (Blocked)...")
    task_safe = pack_cdu_task(valid=1, link_id=0, sphere_idx=10, cx=0, cy=0, cz=0, r2=100)
    dut.q_noncoll_wdata_i.value = (task_safe << 240) | (task_safe << 160) | (task_safe << 80) | task_safe
    dut.q_noncoll_we_i.value = 1
    await RisingEdge(dut.clk)
    dut.q_noncoll_we_i.value = 0
    await RisingEdge(dut.clk)
    assert dut.cdu_valid_o.value == 0, "Safe task should be blocked"
    
    # 2. Test Trigger by all_preds_done_i
    dut._log.info("Testing Trigger by all_preds_done_i...")
    dut.all_preds_done_i.value = 1
    await RisingEdge(dut.clk)
    assert dut.cdu_valid_o.value != 0, "Safe task should be released"
    
    # Flush for next step
    await do_reset()

    # 3. Test Priority
    dut._log.info("Testing Priority (Collision first)...")
    # Safe task ID 20
    task_safe_2 = pack_cdu_task(valid=1, link_id=0, sphere_idx=20, cx=0, cy=0, cz=0, r2=0)
    dut.q_noncoll_wdata_i.value = (task_safe_2 << 240) | (task_safe_2 << 160) | (task_safe_2 << 80) | task_safe_2
    dut.q_noncoll_we_i.value = 1
    await RisingEdge(dut.clk)
    dut.q_noncoll_we_i.value = 0
    
    # Coll task ID 42
    task_coll = pack_cdu_task(valid=1, link_id=1, sphere_idx=42, cx=1, cy=1, cz=1, r2=1)
    dut.q_coll_wdata_i.value = task_coll
    dut.q_coll_we_i.value = 1
    await RisingEdge(dut.clk)
    dut.q_coll_we_i.value = 0
    
    dut.all_preds_done_i.value = 1
    await RisingEdge(dut.clk)
    
    valid_bits = dut.cdu_valid_o.value.integer
    found_coll = False
    for i in range(4):
        if (valid_bits >> i) & 1:
            payload = (dut.cdu_task_o.value.integer >> (i * 80)) & 0xFFFFFFFFFFFFFFFFFFFF
            idx = (payload >> 69) & 0x3F
            dut._log.info(f"Dispatched task ID={idx}")
            if idx == 42: found_coll = True
            
    assert found_coll, "Collision task (42) should have priority"
    
    await do_reset()

    # 4. Test Bubble Filtering
    dut._log.info("Testing Bubble Filtering...")
    # 4 Bubbles (valid=0)
    task_bubble = pack_cdu_task(valid=0, link_id=0, sphere_idx=55, cx=0, cy=0, cz=0, r2=0)
    dut.q_noncoll_wdata_i.value = (task_bubble << 240) | (task_bubble << 160) | (task_bubble << 80) | task_bubble
    dut.q_noncoll_we_i.value = 1
    await RisingEdge(dut.clk)
    dut.q_noncoll_we_i.value = 0
    
    dut.all_preds_done_i.value = 1 
    
    for i in range(10):
        await RisingEdge(dut.clk)
        if dut.cdu_valid_o.value != 0:
            payload = (dut.cdu_task_o.value.integer >> (0 * 80)) & 0xFFFFFFFFFFFFFFFFFFFF
            idx = (payload >> 69) & 0x3F
            dut._log.error(f"Cycle {i}: Unexpected dispatch of ID={idx}")
            assert False, "Bubbles should be filtered"

    dut._log.info("Dispatcher comprehensive test passed!")
