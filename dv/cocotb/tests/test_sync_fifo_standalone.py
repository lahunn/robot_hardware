import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, ReadOnly

@cocotb.test()
async def test_sync_fifo_standalone(dut):
    """Verify FIFO ordering, full/empty flags"""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    
    # Initialize
    dut.flush.value = 0
    dut.we.value = 0
    dut.re.value = 0
    dut.wdata.value = 0
    
    # Reset
    dut.rst_n.value = 0
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    
    dut._log.info("Reset done")

    DEPTH = 16
    
    # 1. Fill FIFO
    dut._log.info("Filling FIFO...")
    for i in range(DEPTH):
        assert dut.full.value == 0, f"FIFO full prematurely at {i}"
        dut.we.value = 1
        dut.wdata.value = i
        
        await RisingEdge(dut.clk)
        # Wait for logic to settle? No, synchronous write.
        # But full flag updates on clock edge.
        
    dut.we.value = 0
    await Timer(1, units='ns')
    
    assert dut.full.value == 1, "FIFO should be full"
    assert dut.empty.value == 0
    assert dut.count.value == DEPTH
    
    # 2. Drain FIFO
    dut._log.info("Draining FIFO...")
    for i in range(DEPTH):
        assert dut.empty.value == 0
        dut.re.value = 1
        
        # Data should be available (FWFT or standard?)
        # Implementation: assign rdata = mem[rptr]; -> FWFT-like (combinational read from rptr)
        # rptr updates on clock.
        # So data at rptr is valid immediately.
        
        await Timer(1, units='ns')
        rdata = int(dut.rdata.value)
        assert rdata == i, f"Data mismatch. Expected {i}, got {rdata}"
        
        await RisingEdge(dut.clk)
        
    dut.re.value = 0
    await Timer(1, units='ns')
    
    assert dut.empty.value == 1, "FIFO should be empty"
    assert dut.count.value == 0
    
    dut._log.info("FIFO test passed!")
