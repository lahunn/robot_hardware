import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, ReadOnly
import random

async def reset_dut(dut):
    dut.rst_n.value = 0
    dut.flush_i.value = 0
    dut.we_i.value = 0
    dut.re_i.value = 0
    dut.wdata_i.value = 0
    await Timer(50, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

@cocotb.test()
async def test_asymmetric_fifo_basic(dut):
    """Verify basic wide-write and narrow-read functionality."""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)

    # 1. Check initial state
    assert dut.empty_o.value == 1, "FIFO should be empty after reset"
    assert dut.full_o.value == 0, "FIFO should not be full after reset"

    # 2. Write one line (4 tasks)
    tasks_to_write = []
    for i in range(4):
        sphere_idx = i + 1
        task_val = (1 << 79) | (sphere_idx << 69) # valid bit + sphere_idx
        tasks_to_write.append(task_val)

    packed_wdata = 0
    for i, t in enumerate(tasks_to_write):
        packed_wdata |= (t << (i * 80))

    dut.wdata_i.value = packed_wdata
    dut.we_i.value = 1
    await RisingEdge(dut.clk)
    dut.we_i.value = 0
    
    while dut.empty_o.value == 1:
        await RisingEdge(dut.clk)

    # 3. Read back 4 times
    for i in range(4):
        assert dut.empty_o.value == 0, f"FIFO should not be empty during read {i}"
        
        # Initiate Read in Active Phase
        dut.re_i.value = 1
        await RisingEdge(dut.clk)
        dut.re_i.value = 0
        
        # Sample data after NBA updates
        await Timer(1, units="ps") # Small delay to move past NBA
        
        read_task = int(dut.rdata_o.value)
        read_sphere_idx = (read_task >> 69) & 0x3F
        
        dut._log.info(f"Read {i}: Expected {i+1}, Got {read_sphere_idx}")
        assert read_sphere_idx == i + 1, f"Data mismatch at read {i}: Expected sphere_idx {i+1}, got {read_sphere_idx}"
        
    assert dut.empty_o.value == 1, "FIFO should be empty after reading all items"

@cocotb.test()
async def test_asymmetric_fifo_throughput(dut):
    """Verify continuous read throughput (latency hiding)."""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)

    # Fill 2 lines (8 tasks total)
    for line in range(2):
        packed_wdata = 0
        for i in range(4):
            sphere_idx = line * 4 + i + 1
            task = (1 << 79) | (sphere_idx << 69)
            packed_wdata |= (task << (i * 80))
        dut.wdata_i.value = packed_wdata
        dut.we_i.value = 1
        await RisingEdge(dut.clk)
    
    dut.we_i.value = 0
    
    while dut.empty_o.value == 1:
        await RisingEdge(dut.clk)

    # Read continuously
    dut.re_i.value = 1
    await RisingEdge(dut.clk) # Pipeline fill

    for i in range(8):
        # Wait for NBA updates
        await Timer(1, units="ps")
        
        read_task = int(dut.rdata_o.value)
        sphere_idx = (read_task >> 69) & 0x3F
        dut._log.info(f"Read cycle {i}, sphere_idx: {sphere_idx}")
        assert sphere_idx == i + 1, f"Throughput mismatch at cycle {i}: Expected {i+1}, got {sphere_idx}"
        
        # Move back to Active phase to modify re_i
        await RisingEdge(dut.clk)
        if i == 6: # Set re_i=0 on the 7th cycle (request for 8th item)
            dut.re_i.value = 0

    await RisingEdge(dut.clk)
    assert dut.empty_o.value == 1

@cocotb.test()
async def test_asymmetric_fifo_flush(dut):
    """Verify flush functionality."""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)

    # Write one line
    dut.we_i.value = 1
    dut.wdata_i.value = (1 << 79)
    await RisingEdge(dut.clk)
    dut.we_i.value = 0
    
    while dut.empty_o.value == 1:
        await RisingEdge(dut.clk)
    assert dut.empty_o.value == 0

    # Flush
    dut.flush_i.value = 1
    await RisingEdge(dut.clk)
    dut.flush_i.value = 0
    await RisingEdge(dut.clk)
    assert dut.empty_o.value == 1