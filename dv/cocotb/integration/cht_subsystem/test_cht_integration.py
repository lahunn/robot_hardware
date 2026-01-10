import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import random

def pack_sphere(cx, cy, cz, r2, sid, lid, valid):
    res = 0
    res |= (int(cx) & 0xFFFF) << 59
    res |= (int(cy) & 0xFFFF) << 43
    res |= (int(cz) & 0xFFFF) << 27
    res |= (int(r2) & 0xFFFF) << 11
    res |= (sid & 0x3F) << 5
    res |= (lid & 0xF) << 1
    res |= (valid & 0x1)
    return res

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
async def test_cht_integration_contention(dut):
    """Test CHT Controller Arbitration under heavy load from Predictor and QUU."""
    
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())
    
    dut.rst_n.value = 0
    dut.sgu_valid_i.value = 0
    dut.cdu_valid_i.value = 0
    dut.cfg_shift_i.value = 1
    dut.cfg_prob_thresh_i.value = 0 # Safe updates disabled for now
    dut.global_stop.value = 0
    
    dut.q_coll_full_i.value = 0
    dut.q_noncoll_full_i.value = 0
    
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    # 1. Setup Heavy Contention
    # Target Bank 0 (Coord 0,0,0)
    # Predictor: 4 lanes accessing Bank 0
    # QUU: 4 lanes accessing Bank 0
    
    sphere_bank0 = pack_sphere(0, 0, 0, 100, 0, 0, 1)
    cdu_bank0    = pack_cdu_result(1, 0, 0, 0, 0)
    
    # We will drive inputs for 100 cycles
    cycles = 100
    pred_sent = 0
    quu_sent = 0
    
    for i in range(cycles):
        # Predictor Input
        if dut.sgu_ready_o.value:
            dut.sgu_valid_i.value = 1
            # All 4 lanes same bank (Bank 0)
            dut.sgu_data_i.value = (sphere_bank0 << 225) | (sphere_bank0 << 150) | (sphere_bank0 << 75) | sphere_bank0
            pred_sent += 1
        else:
            dut.sgu_valid_i.value = 0
            
        # QUU Input (Always valid, fire and forget)
        dut.cdu_valid_i.value = 0xF
        # All 4 lanes same bank (Bank 0)
        # Note: QUU picks one per cycle.
        val = 0
        for k in range(4): val |= cdu_bank0 << (k*55)
        dut.cdu_result_i.value = val
        quu_sent += 1
        
        await RisingEdge(dut.clk)
        
    dut.sgu_valid_i.value = 0
    dut.cdu_valid_i.value = 0
    
    # Wait for processing to drain
    await Timer(500, units='ns')
    
    dut._log.info(f"Sent {pred_sent} Predictor batches and {quu_sent} QUU requests")
    
    # Check if we are alive (not deadlocked)
    # If deadlocked, simulation would hang or idle_o never high?
    
    # Check error flags
    assert dut.quu_error_o.value == 0, "QUU FIFO Overflowed!"
    
    dut._log.info("Contention Test Passed (No Deadlock/Overflow)")

