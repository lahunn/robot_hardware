import cocotb
from cocotb.triggers import RisingEdge, Timer
from cocotb.clock import Clock
import random

async def reset_dut(dut):
    dut.rst_n.value = 0
    await Timer(20, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    dut._log.info("Reset complete")

@cocotb.test()
async def test_csr_r_w(dut):
    """
    Test CSR Read/Write functionality and default values.
    """
    # 1. Initialize Clock
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    
    # 2. Initialize Inputs
    dut.cfg_en.value = 0
    dut.cfg_we.value = 0
    dut.cfg_addr.value = 0
    dut.cfg_wdata.value = 0
    
    # Mock inputs from system
    dut.sys_busy_i.value = 0
    dut.sys_done_i.value = 0
    dut.collision_bitmap_i.value = 0
    dut.motion_status_i.value = 0
    
    # 3. Reset
    await reset_dut(dut)
    
    # -------------------------------------------------------------
    # Test 1: Default Value of REG_CTRL (0x00)
    # Default: step_size = 1 (bit [7:3]), everything else 0 => 0x08
    # -------------------------------------------------------------
    dut.cfg_en.value = 1
    dut.cfg_we.value = 0 # Read
    dut.cfg_addr.value = 0x000
    
    await Timer(1, units="ns") # Comb logic delay
    
    rdata = int(dut.cfg_rdata.value)
    expected_default = (1 << 3)
    assert rdata == expected_default, f"Default CTRL mismatch. Got 0x{rdata:x}, exp 0x{expected_default:x}"
    dut._log.info(f"Test 1 Passed: Default CTRL is 0x{rdata:x}")

    await RisingEdge(dut.clk)

    # -------------------------------------------------------------
    # Test 2: Write to REG_CTRL
    # Enable Mode=2 (bit [2:1]=10) and Step=5 (bit [7:3]=00101)
    # Value = (5 << 3) | (2 << 1) = 40 | 4 = 44 = 0x2C
    # -------------------------------------------------------------
    write_val = 0x2C
    
    dut.cfg_en.value = 1
    dut.cfg_we.value = 1
    dut.cfg_addr.value = 0x000
    dut.cfg_wdata.value = write_val
    
    await RisingEdge(dut.clk)
    dut.cfg_en.value = 0 # Disable
    
    # Read Back
    dut.cfg_en.value = 1
    dut.cfg_we.value = 0
    dut.cfg_addr.value = 0x000
    
    await Timer(1, units="ns")
    rdata = int(dut.cfg_rdata.value)
    assert rdata == write_val, f"Write CTRL mismatch. Got 0x{rdata:x}, exp 0x{write_val:x}"
    dut._log.info(f"Test 2 Passed: Write Readback 0x{rdata:x}")
    await RisingEdge(dut.clk)

    # -------------------------------------------------------------
    # Test 3: Self-Clearing 'start' bit
    # Write start=1 (bit 0). It should be 0 on next read.
    # -------------------------------------------------------------
    # Keep previous config (0x2C) and set Start (0x1) => 0x2D
    write_val_start = 0x2D
    
    dut.cfg_en.value = 1
    dut.cfg_we.value = 1
    dut.cfg_addr.value = 0x000
    dut.cfg_wdata.value = write_val_start
    await RisingEdge(dut.clk)
    
    # Check that output signal 'ctrl_reg_o.start' pulsed high can be tricky if it clears same cycle
    # In RTL: reg_ctrl <= cfg_wdata; // in one process
    # But also: if (reg_ctrl.start) reg_ctrl.start <= 0; // Logic for this depends on ordering or cycle delay
    # In always_ff, updates happen at end of time step.
    # If reg_ctrl.start was 0, it becomes 1. 
    # In NEXT cycle, if (reg_ctrl.start) is true, it becomes 0.
    
    # So Cycle N: Write 1.
    # Cycle N+1: Read should still be 1 ?? OR does it clear immediately?
    # Looking at RTL:
    # if (reg_ctrl.start) begin reg_ctrl.start <= 1'b0; end
    # if (cfg_en && cfg_we) begin ... reg_ctrl <= cfg_wdata; end
    
    # If both if blocks are in same always_ff:
    # Last assignment wins if non-blocking. 
    # Usually we put the clear logic first, or the write logic first?
    # In the file: clear is first, write is second.
    # So if Write happens, it overwrites the clear.
    # So Cycle N: Write 1. reg_ctrl becomes 1.
    # Cycle N+1: reg_ctrl.start is 1. "if(reg_ctrl.start)" is true. It schedules <= 0.
    #            (Assuming no new write).
    # Cycle N+2: reg_ctrl.start is 0.
    
    dut.cfg_en.value = 0
    dut.cfg_we.value = 0
    
    # Let's check Cycle N+1 (Immediate Readback)
    dut.cfg_en.value = 1
    dut.cfg_we.value = 0
    await Timer(1, units="ns")
    rdata = int(dut.cfg_rdata.value)
    
    # Should see the 1
    assert (rdata & 1) == 1, f"Self-Clear: Start bit should be 1 immediately after write. Got 0x{rdata:x}"
    
    await RisingEdge(dut.clk)
    # Cycle N+2
    await Timer(1, units="ns")
    rdata = int(dut.cfg_rdata.value)
    
    # Should see the 0
    assert (rdata & 1) == 0, f"Self-Clear: Start bit should be 0 one cycle after. Got 0x{rdata:x}"
    dut._log.info("Test 3 Passed: Self-Clearing Start Bit works")

    # -------------------------------------------------------------
    # Test 4: Read Only Status Inputs
    # -------------------------------------------------------------
    await RisingEdge(dut.clk)
    mock_status = 0x12345678
    mock_bitmap = 0xABCD
    
    dut.motion_status_i.value = mock_status
    dut.collision_bitmap_i.value = mock_bitmap
    
    # Read 0x0C (Motion Status)
    dut.cfg_en.value = 1
    dut.cfg_addr.value = 0x00C
    await Timer(1, units="ns")
    assert int(dut.cfg_rdata.value) == mock_status
    
    # Read 0x08 (Collision)
    dut.cfg_addr.value = 0x008
    await Timer(1, units="ns")
    assert int(dut.cfg_rdata.value) == mock_bitmap
    
    dut._log.info("Test 4 Passed: Read Only Status Registers")
    
    await RisingEdge(dut.clk)
    
