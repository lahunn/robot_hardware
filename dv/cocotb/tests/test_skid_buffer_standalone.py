import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, ReadOnly

@cocotb.test()
async def test_skid_buffer_standalone(dut):
    """Debug Skid Buffer"""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    
    dut.rst_n.value = 0
    dut.valid_i.value = 0
    dut.ready_i.value = 0
    dut.data_i.value = 0
    
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    
    dut._log.info("Reset done")
    
    # Case: Fill empty buffer while stalled
    dut.ready_i.value = 0
    dut.valid_i.value = 1
    dut.data_i.value = 0xAA
    
    dut._log.info(f"Driving inputs: ready_i=0, valid_i=1, data_i=0xAA")
    
    await RisingEdge(dut.clk)
    await Timer(1, units='ns') # Wait for propagation
    
    dut._log.info(f"Cycle 1: valid_o={dut.valid_o.value}, ready_o={dut.ready_o.value}")
    dut._log.info(f"Internal: out_valid={dut.out_valid.value}, buf_valid={dut.buf_valid.value}")
    
    assert dut.valid_o.value == 1, "valid_o should be 1"
    assert dut.data_o.value == 0xAA, "data_o should be 0xAA"
    
    # Next cycle
    dut.data_i.value = 0xBB
    dut._log.info(f"Driving inputs: ready_i=0, valid_i=1, data_i=0xBB")
    
    await RisingEdge(dut.clk)
    await Timer(1, units='ns')
    
    dut._log.info(f"Cycle 2: valid_o={dut.valid_o.value}, ready_o={dut.ready_o.value}")
    dut._log.info(f"Internal: out_valid={dut.out_valid.value}, buf_valid={dut.buf_valid.value}")
    
    assert dut.ready_o.value == 0, "ready_o should be 0 (full)"
    assert dut.buf_valid.value == 1, "buf_valid should be 1"
