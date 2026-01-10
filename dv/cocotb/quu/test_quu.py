import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import random

def pack_cdu_result(collision, idx, cx, cy, cz):
    def to_q2_14(val): return int(val) & 0xFFFF
    val = 0
    val |= (collision & 1) << 54
    val |= (idx & 0x3F) << 48
    val |= to_q2_14(cx) << 32
    val |= to_q2_14(cy) << 16
    val |= to_q2_14(cz) << 0
    return val

@cocotb.test()
async def test_quu_basic_update(dut):
    """Test QUU basic Read-Modify-Write flow for a collision."""
    
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())
    
    dut.rst_n.value = 0
    dut.cdu_valid_i.value = 0
    dut.cdu_result_i.value = 0
    dut.cfg_prob_thresh_i.value = 0 
    dut.cht_rdata_i.value = 0
    dut.cht_grant_i.value = 0
    dut.global_stop.value = 0
    
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    # 1. Send Collision Result on Lane 0
    res = pack_cdu_result(1, 10, 0, 0, 0)
    dut.cdu_result_i.value = res 
    dut.cdu_valid_i.value = 1    
    
    await RisingEdge(dut.clk)
    dut.cdu_valid_i.value = 0
    
    # 2. Wait for Read Request
    # It might take a few cycles for FIFO and FSM
    for i in range(10):
        await RisingEdge(dut.clk)
        if dut.cht_req_o.value == 1:
            break
            
    assert dut.cht_req_o.value == 1, "Should assert cht_req_o"
    assert dut.cht_we_o.value == 0, "Should be Read"
    
    # 3. Respond with Grant
    dut.cht_grant_i.value = 1
    await RisingEdge(dut.clk)
    dut.cht_grant_i.value = 0
    
    # 4. Wait Data (SRAM latency 1 cycle). 
    # FSM goes READ -> WAIT_DATA -> WRITE
    dut.cht_rdata_i.value = 0x15 
    
    # Wait for WRITE request
    for i in range(5):
        await RisingEdge(dut.clk)
        if dut.cht_req_o.value == 1 and dut.cht_we_o.value == 1:
            break

    assert dut.cht_req_o.value == 1, "Should assert cht_req_o for write"
    assert dut.cht_we_o.value == 1, "Should be Write"
    assert dut.cht_wdata_o.value == 0x25, f"Expected 0x25, got {dut.cht_wdata_o.value}"
    
    dut.cht_grant_i.value = 1
    await RisingEdge(dut.clk)
    dut.cht_grant_i.value = 0
    
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk) # Wait for output register to update based on new state
    assert dut.cht_req_o.value == 0, "Should return to IDLE"
    
    dut._log.info("Basic Collision Update Passed")

@cocotb.test()
async def test_quu_probabilistic_safe(dut):
    """Test QUU probabilistic update for safe results."""
    
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())
    
    dut.rst_n.value = 0
    dut.cfg_prob_thresh_i.value = 32768 
    dut.global_stop.value = 0
    
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    safe_res = pack_cdu_result(0, 20, 0, 0, 0)
    accepted_count = 0
    total_sent = 100
    
    for i in range(total_sent):
        dut.cdu_valid_i.value = 1
        dut.cdu_result_i.value = safe_res
        
        await RisingEdge(dut.clk)
        
        # Check if FSM is trying to read
        if dut.cht_req_o.value == 1 and dut.cht_we_o.value == 0:
            accepted_count += 1
            dut.cht_grant_i.value = 1
            await RisingEdge(dut.clk) # ST_WAIT_DATA
            dut.cht_grant_i.value = 0
            dut.cht_rdata_i.value = 0
            await RisingEdge(dut.clk) # ST_WRITE
            dut.cht_grant_i.value = 1
            await RisingEdge(dut.clk) # IDLE
            dut.cht_grant_i.value = 0
        else:
            # If busy writing previous, we might miss this check?
            # But the loop drives 1 per cycle.
            # If FSM is busy, FIFO fills up.
            pass
            
    dut.cdu_valid_i.value = 0
    
    # Drain remainder
    for i in range(50):
        if dut.cht_req_o.value == 1 and dut.cht_we_o.value == 0:
            accepted_count += 1
            dut.cht_grant_i.value = 1
            await RisingEdge(dut.clk)
            dut.cht_grant_i.value = 0
            await RisingEdge(dut.clk)
            dut.cht_grant_i.value = 1
            await RisingEdge(dut.clk)
            dut.cht_grant_i.value = 0
        await RisingEdge(dut.clk)
        
    dut._log.info(f"Accepted {accepted_count}/{total_sent} safe updates (Target ~50%)")
    assert accepted_count > 10 and accepted_count < 90

@cocotb.test()
async def test_quu_saturation(dut):
    """Test Counter Saturation."""
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())
    dut.rst_n.value = 0; await RisingEdge(dut.clk); dut.rst_n.value = 1
    
    dut.cfg_prob_thresh_i.value = 0
    dut.global_stop.value = 0
    dut.cdu_valid_i.value = 0
    
    res = pack_cdu_result(1, 10, 0,0,0)
    dut.cdu_valid_i.value = 1
    dut.cdu_result_i.value = res
    await RisingEdge(dut.clk)
    dut.cdu_valid_i.value = 0
    
    # Wait Read
    timeout = 20
    while dut.cht_req_o.value == 0 and timeout > 0: 
        await RisingEdge(dut.clk)
        timeout -= 1
        
    assert timeout > 0, "Timed out waiting for read"
    
    dut.cht_grant_i.value = 1
    await RisingEdge(dut.clk)
    dut.cht_grant_i.value = 0
    
    # Return Saturated Count (15)
    dut.cht_rdata_i.value = 0xF0 # COLL=15, NONCOLL=0
    
    # Wait for Write
    timeout = 5
    while (dut.cht_req_o.value == 0 or dut.cht_we_o.value == 0) and timeout > 0:
        await RisingEdge(dut.clk)
        timeout -= 1
        
    assert dut.cht_req_o.value == 1 and dut.cht_we_o.value == 1
    assert dut.cht_wdata_o.value == 0xF0, "Counter should saturate at 15"
    
    dut.cht_grant_i.value = 1
    await RisingEdge(dut.clk)
    dut._log.info("Saturation Passed")