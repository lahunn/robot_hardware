import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge, Timer
import random

async def reset_dut(dut):
    dut.rst_n.value = 0
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

@cocotb.test()
async def test_cht_ctrl_basic_rw(dut):
    """Test basic Write (via Update) and Read (via Lane)"""
    
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    
    # Initialize inputs
    dut.quu_req_i.value = 0
    dut.quu_we_i.value = 0
    dut.lane_req_i.value = 0
    dut.lane_bank_i.value = 0
    dut.lane_addr_i.value = 0
    dut.quu_bank_i.value = 0
    dut.quu_addr_i.value = 0
    dut.quu_wdata_i.value = 0
    
    # Step 1: Write data to Bank 0, Addr 0x10 using Update Port
    await RisingEdge(dut.clk)
    dut.quu_req_i.value = 1
    dut.quu_we_i.value = 1
    dut.quu_bank_i.value = 0
    dut.quu_addr_i.value = 0x10
    dut.quu_wdata_i.value = 0xAA
    
    await RisingEdge(dut.clk)
    dut.quu_req_i.value = 0
    dut.quu_we_i.value = 0
    
    # Step 2: Read data from Bank 0, Addr 0x10 using Lane 0
    await RisingEdge(dut.clk)
    dut.lane_req_i.value = 1      # Lane 0 request (bit 0)
    
    # For packed arrays in Verilator/Cocotb, assignment might be tricky.
    # lane_bank_i is logic [3:0][2:0]. Cocotb sees it as a single integer often.
    # 4 lanes * 3 bits = 12 bits. Lane 0 is LSB [2:0].
    # lane_addr_i is 4 lanes * 9 bits = 36 bits. Lane 0 is LSB [8:0].
    
    # Lane 0 bank = 0. Lane 1..3 bank = don't care.
    dut.lane_bank_i.value = 0 
    
    # Lane 0 addr = 0x10. Lane 1..3 addr = don't care.
    dut.lane_addr_i.value = 0x10
    
    # Wait for grant combinational logic
    await Timer(1, units='ns')
    assert dut.lane_grant_o.value & 1, "Lane 0 should be granted"
    
    # Timeline:
    # T0 (RisingEdge): Request Asserted. Lane 0 granted.
    # T1 (RisingEdge): SRAM captures addr. Controller captures lane_bank.
    # T2 (RisingEdge): SRAM output updates. Controller output updates.
    
    await RisingEdge(dut.clk) # T1
    await RisingEdge(dut.clk) # T2
    await Timer(1, units='ns') # Delta delay for output to stabilize
    
    # Check data for Lane 0 (LSB 8 bits)
    # Note: Output is [3:0][7:0], so 32 bits total. Lane 0 is bits [7:0].
    rdata_all = int(dut.lane_rdata_o.value)
    rdata_l0 = rdata_all & 0xFF
    
    assert rdata_l0 == 0xAA, f"Read data mismatch! Exp: 0xAA, Got: {rdata_l0:02x}"
    
    dut._log.info("Basic RW Test Passed")

@cocotb.test()
async def test_cht_ctrl_arbitration(dut):
    """Test Arbitration Priorities"""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    
    # Scenario: Lane 0 and Lane 1 request Bank 3 simultaneously.
    # Lane 0 should win.
    
    await RisingEdge(dut.clk)
    dut.lane_req_i.value = 0b0011     # L0 and L1 req
    
    # Construct packed inputs
    # Lane 0 Bank = 3, Lane 1 Bank = 3.
    # [L3_bank, L2_bank, L1_bank, L0_bank]
    # L1=3 (011), L0=3 (011) -> 0...011011
    dut.lane_bank_i.value = (3 << 3) | 3
    
    dut.lane_addr_i.value = 0 # Addr doesn't matter for arbitration
    
    await Timer(1, units='ns') # Wait for comb logic
    
    grants = int(dut.lane_grant_o.value)
    
    assert (grants & 1) == 1, "Lane 0 should be granted"
    assert (grants & 2) == 0, "Lane 1 should NOT be granted (conflict)"
    
    dut._log.info("Arbitration Test Passed")

@cocotb.test()
async def test_cht_ctrl_update_priority(dut):
    """Test Update Port Priority over Lanes"""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    
    # Scenario: Update requests Bank 5. Lane 2 requests Bank 5.
    # Update should win.
    
    await RisingEdge(dut.clk)
    dut.quu_req_i.value = 1
    dut.quu_we_i.value = 1
    dut.quu_bank_i.value = 5
    
    dut.lane_req_i.value = 0b0100 # Lane 2
    # Lane 2 Bank = 5. L2 is bits [8:6]
    dut.lane_bank_i.value = (5 << 6)
    
    await Timer(1, units='ns')
    
    grants = int(dut.lane_grant_o.value)
    assert (grants & 4) == 0, "Lane 2 should NOT be granted (Update priority)"
    
    dut._log.info("Update Priority Test Passed")

@cocotb.test()
async def test_cht_ctrl_parallel_access(dut):
    """Test Parallel Access to Different Banks"""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    
    # Scenario: L0->B0, L1->B1, L2->B2, L3->B3
    # All should be granted.
    
    await RisingEdge(dut.clk)
    dut.lane_req_i.value = 0xF
    
    # Construct packed bank signals
    # L3=3, L2=2, L1=1, L0=0
    # Binary: 011 010 001 000
    # Hex: 0x688? No. 3(011), 2(010), 1(001), 0(000)
    # 011 010 001 000
    
    val = (3 << 9) | (2 << 6) | (1 << 3) | 0
    dut.lane_bank_i.value = val
    dut.lane_addr_i.value = 0
    
    await Timer(1, units='ns')
    
    grants = int(dut.lane_grant_o.value)
    assert grants == 0xF, f"All lanes should be granted, got {grants:04b}"
    
    dut._log.info("Parallel Access Test Passed")
