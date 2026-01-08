import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import numpy as np

@cocotb.test()
async def test_sgu_switching_latency(dut):
    """
    Measures the exact clock cycle gaps during:
    1. Link-to-link transitions.
    2. Batch-to-batch transitions.
    """
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    
    dut.rst_n.value = 0
    dut.angles_valid_i.value = 0
    dut.ready_i.value = 1 # Always ready for timing measurement
    await Timer(50, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    # Configure SGU with 3 links (simple)
    # Link 0: 4 spheres (1 row)
    # Link 1: 4 spheres (1 row)
    # Link 2: 4 spheres (1 row, last)
    for i in range(3):
        # LLUT
        dut.cfg_addr_i.value = 0x000 + (i * 4)
        dut.cfg_wdata_i.value = ((i & 0xF) << 6) | 4 
        dut.cfg_we_i.value = 1
        await RisingEdge(dut.clk)
        # Identity Pose
        for w_idx in range(8):
            dut.cfg_addr_i.value = 0x100 + (i * 32) + (w_idx * 4)
            val = 0
            if w_idx == 7: val = (1 << 31) | (int(i==2) << 30) | (3 << 28) | (0 << 24)
            dut.cfg_wdata_i.value = val
            await RisingEdge(dut.clk)
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)

    # Trigger Batch 1
    dut.angles_valid_i.value = 1
    await RisingEdge(dut.clk)
    while not dut.angles_ready_o.value: await RisingEdge(dut.clk)
    dut.angles_valid_i.value = 0
    
    valid_timeline = []
    eof_time = None
    
    # Record 200 cycles
    for cycle in range(200):
        await RisingEdge(dut.clk)
        v = dut.sphere_valid_o.value
        eof = dut.all_preds_done_o.value
        valid_timeline.append(int(v))
        if eof: eof_time = cycle
        
        # Trigger Batch 2 immediately after Batch 1 is "accepted" by FK
        if cycle == 20:
            dut.angles_valid_i.value = 1
        if dut.angles_ready_o.value and dut.angles_valid_i.value:
            dut.angles_valid_i.value = 0

    # Analyze gaps
    dut._log.info("Timeline (1=Valid, 0=Bubble):")
    line = "".join(map(str, valid_timeline))
    dut._log.info(line)
    
    # Detect clusters
    import re
    clusters = [m.start() for m in re.finditer('1', line)]
    if clusters:
        dut._log.info(f"First sphere at cycle: {clusters[0]}")
        # Find gaps between 1s
        gaps = []
        for i in range(len(clusters)-1):
            gap = clusters[i+1] - clusters[i]
            if gap > 1:
                gaps.append(gap - 1)
        dut._log.info(f"Bubbles detected (cycles): {gaps}")
    
    if eof_time:
        dut._log.info(f"EOF pulsed at cycle: {eof_time}")
        # Check distance between last sphere and EOF
        last_sphere = clusters[-1] if clusters else 0
        dut._log.info(f"Distance from last sphere to EOF: {eof_time - last_sphere} cycles")

    dut._log.info("SGU Timing Analysis Finished.")
