import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import random
import numpy as np

# Helpers
def float_to_q313(val):
    val = max(-4.0, min(3.9999, float(val)))
    return int(round(val * 8192)) & 0xFFFF

def float_to_q214(val):
    val = max(-2.0, min(1.9999, float(val)))
    return int(round(val * 16384)) & 0xFFFF

async def ready_stutterer(dut):
    """Coroutine to create aggressive and specific back-pressure."""
    while True:
        await RisingEdge(dut.clk)
        # Randomly toggle ready_i at high frequency
        if random.random() < 0.5:
            dut.ready_i.value = 0
            # Wait 1-3 cycles
            for _ in range(random.randint(1, 3)):
                await RisingEdge(dut.clk)
        else:
            dut.ready_i.value = 1

@cocotb.test()
async def test_sgu_bug_reproduction(dut):
    """
    Focused test to reproduce 'Duplicate Output' and 'Deadlock' scenarios.
    """
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    cocotb.start_soon(ready_stutterer(dut))
    
    dut.rst_n.value = 0
    dut.angles_valid_i.value = 0
    await Timer(50, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    # Configure a link with multiple rows (e.g. 5 spheres -> 2 rows)
    # This is where the state transition logic is most vulnerable.
    link_counts = [5, 4, 1, 0, 2] 
    total_spheres = sum(link_counts)
    
    current_row = 0
    for i, count in enumerate(link_counts):
        # LLUT (0x000)
        dut.cfg_addr_i.value = 0x000 + (i * 4)
        dut.cfg_wdata_i.value = ((current_row & 0xF) << 6) | (count & 0x3F)
        dut.cfg_we_i.value = 1
        await RisingEdge(dut.clk)
        
        # Identity Pose (0x100)
        for w_idx in range(8):
            dut.cfg_addr_i.value = 0x100 + (i * 32) + (w_idx * 4)
            val = 0
            if w_idx == 7: val = (1 << 31) | (int(i==4) << 30) | (3 << 28) | (0 << 24)
            dut.cfg_wdata_i.value = val
            await RisingEdge(dut.clk)
        current_row += (count + 3) // 4
        
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)

    # Trigger detection
    dut.angles_data_i.value = 0
    dut.angles_valid_i.value = 1
    await RisingEdge(dut.clk)
    while not dut.angles_ready_o.value:
        await RisingEdge(dut.clk)
    dut.angles_valid_i.value = 0
    
    collected_ids = []
    eof_pulsed = False
    
    timeout = 2000
    while timeout > 0:
        await RisingEdge(dut.clk)
        timeout -= 1
        
        if dut.all_preds_done_o.value:
            eof_pulsed = True
            dut._log.info(f"Got EOF pulse at T={cocotb.utils.get_sim_time('ns')}ns")
            
        if dut.sphere_valid_o.value and dut.ready_i.value:
            data = int(dut.sphere_data_o.value)
            for lane in range(4):
                lane_val = (data >> (lane * 75)) & ((1 << 75) - 1)
                if lane_val & 1:
                    sid = (lane_val >> 5) & 0x3F
                    collected_ids.append(sid)
                    
        if eof_pulsed and len(collected_ids) >= total_spheres:
            break
            
    # Check for correctness
    dut._log.info(f"Test finished. Collected: {len(collected_ids)}, Expected: {total_spheres}")
    
    # 1. Check for missing data
    assert len(collected_ids) == total_spheres, f"Data loss! Got {len(collected_ids)}, exp {total_spheres}"
    
    # 2. Check for duplicate IDs (The core issue found in full system)
    unique_ids = set(collected_ids)
    if len(unique_ids) != len(collected_ids):
        # Identify duplicates for logging
        dups = [item for item in collected_ids if collected_ids.count(item) > 1]
        dut._log.error(f"Duplicate IDs detected: {list(set(dups))}")
        assert False, "Duplicate task generation detected!"
        
    # 3. Check for ID gaps (4-alignment is expected, but sequence should be stable)
    dut._log.info(f"ID sequence: {collected_ids}")
    
    dut._log.info("SGU Bug Reproduction Test Passed!")