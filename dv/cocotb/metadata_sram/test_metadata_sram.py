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
async def test_metadata_write_read(dut):
    """
    Test writing to the metadata SRAM via the 32-bit Generic Bus
    and reading back via the wide internal interface.
    """
    
    # 1. Initialize Clock
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    
    # 2. Reset
    dut.cfg_en.value = 0
    dut.cfg_we.value = 0
    dut.cfg_addr.value = 0
    dut.cfg_wdata.value = 0
    dut.read_addr_i.value = 0
    
    await reset_dut(dut)
    
    # 3. Write Sequence
    # We will write a specific pattern to Motion ID 3
    motion_id = 3
    
    # Per sas_metadata_sram.sv:
    # row_addr = cfg_addr[8:5] (Motion ID)
    # bank_sel = cfg_addr[4:2] (Bank Index 0-7)
    
    # We need to construct the 256-bit expected value
    # Let's generate 8 random 32-bit words
    test_data = [random.randint(0, 0xFFFFFFFF) for _ in range(8)]
    
    dut._log.info(f"Test Data for Motion ID {motion_id}: {[hex(x) for x in test_data]}")
    
    # Perform Writes
    for bank_idx in range(8):
        # Calculate Address
        # bits [8:5] = motion_id
        # bits [4:2] = bank_idx
        # bits [1:0] = 0 (Byte offset, ignored by logic but let's keep it 0)
        addr = (motion_id << 5) | (bank_idx << 2)
        
        await RisingEdge(dut.clk)
        dut.cfg_en.value = 1
        dut.cfg_we.value = 1
        dut.cfg_addr.value = addr
        dut.cfg_wdata.value = test_data[bank_idx] # Write integer
        
        dut._log.info(f"Write: Addr=0x{addr:03x} (Row={motion_id}, Bank={bank_idx}) Data=0x{test_data[bank_idx]:08x}")
        
    await RisingEdge(dut.clk)
    dut.cfg_en.value = 0
    dut.cfg_we.value = 0
    
    # Wait a few cycles
    await Timer(50, units="ns")
    
    # 4. Read Verification
    dut._log.info("Verifying Read...")
    
    # Set Read Address
    await RisingEdge(dut.clk)
    dut.read_addr_i.value = motion_id
    
    # Wait for sync read (1 cycle latency in sram_model)
    await RisingEdge(dut.clk) # Setup
    await RisingEdge(dut.clk) # Data Available (if 1 cycle latency)
    
    # Wait one more just to be safe or check waveform
    await Timer(1, units="ns") 
    
    # Capture Wide Data
    # read_data_o is 256 bits.
    # struct packed {
    #   logic [15:0] motion_id;   // [255:240] -> Bank 7 upper
    #   ...
    #   joint_angles_t start_pose; // [111:0] -> Bank 0, 1, 2, 3 lower
    # }
    
    # sram_metadata_sram logic:
    # array of banks: bank_dout[0] is bits [31:0]
    # Check assignment in RTL:
    # assign read_data_o = {bank_dout[7], bank_dout[6], ..., bank_dout[0]};
    # (Assuming simple valid concatenation, need to verify RTL assign in a moment)
    
    read_val = dut.read_data_o.value
    
    dut._log.info(f"Read Back Wide: 0x{int(read_val):064x}") 
    # (64 hex chars for 256 bits)
    
    # Reconstruct expected 256-bit integer
    expected_val = 0
    for i in range(8):
        # bank 0 is LSBs
        expected_val |= (test_data[i] << (32 * i))
        
    dut._log.info(f"Expected      : 0x{expected_val:064x}")
    
    assert int(read_val) == expected_val, f"Read mismatch! Got {hex(read_val)} exp {hex(expected_val)}"
    
    dut._log.info("Test Passed!")
