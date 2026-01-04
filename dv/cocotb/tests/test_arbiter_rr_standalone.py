import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, ReadOnly

@cocotb.test()
async def test_arbiter_rr_standalone(dut):
    """Verify Round-Robin Arbitration fairness"""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    
    # Reset
    dut.rst_n.value = 0
    dut.update_en.value = 0
    dut.req.value = 0
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    dut._log.info("Reset done")
    
    dut.update_en.value = 1
    
    # Case 1: Single Request (Bit 0)
    # Priority is initially at Bit 0 (from reset)
    dut.req.value = 0b0001
    await Timer(1, units='ns') # Combinational settle
    
    assert dut.grant.value == 0b0001, f"Expected grant 0001, got {dut.grant.value.binstr}"
    assert dut.any_grant.value == 1
    
    await RisingEdge(dut.clk) 
    # Priority should update to Bit 1 (rotate left from 0)
    
    # Case 2: Contention (All requesting)
    dut.req.value = 0b1111
    
    # Sequence of grants should be 2->4->8->1->2...
    expected_grants = [0b0010, 0b0100, 0b1000, 0b0001, 0b0010]
    
    for i, expected in enumerate(expected_grants):
        await Timer(1, units='ns')
        dut._log.info(f"Step {i}: req={dut.req.value.binstr}, grant={dut.grant.value.binstr}, priority_mask={dut.priority_mask.value.binstr}")
        
        assert dut.grant.value == expected, f"Step {i}: Expected {bin(expected)}, got {dut.grant.value.binstr}"
        
        await RisingEdge(dut.clk) # Update priority
        
    dut._log.info("Arbiter RR test passed!")
