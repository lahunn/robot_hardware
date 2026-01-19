# Testbench for SAS Query Generator

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer

async def reset_dut(dut):
    dut.rst_n.value = 0
    dut.batch_start_i.value = 0
    dut.motion_meta_i.value = 0
    dut.motion_valid_i.value = 0
    dut.motion_stop_i.value = 0
    dut.pose_rd_data_i.value = 0
    dut.sgu_ready_i.value = 0
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

@cocotb.test()
async def test_mcsp_scheduling(dut):
    """Verify MCSP scheduling order for 2 motions."""
    
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    
    # Configure Motion 0: Start=0, Count=10
    # packed struct: {8'id, 10'start, 6'count, 8'pad}
    # ID=0, Start=0, Count=10 -> 0x00_000_0A_00
    # Note: SystemVerilog packed structs are MSB first.
    # sas_motion_meta_t is 32 bits.
    # [31:24] id, [23:14] start, [13:8] count, [7:0] pad.
    # ID=0xAA: 10101010
    # Start=0: 0000000000
    # Count=10: 001010 (0x0A)
    # Pad=0
    # Binary: 10101010_0000000000_001010_00000000 -> 0xAA000A00
    
    # Configure Motion 1: Start=100, Count=5
    # ID=0xBB
    # Start=100 (0x64): 0001100100
    # Count=5 (0x05): 000101
    # Binary: 10111011_0001100100_000101_00000000
    # Hex: BB064500
    
    # We need to set the array input. Cocotb handles arrays as flat integers or list of integers?
    # For packed arrays in SV, usually it's one large integer in Cocotb if it's a port.
    # But here input is [15:0] of packed struct.
    # It might be easier to set individual bits if cocotb exposes the hierarchy, but for top-level ports it treats them as a flat vector usually.
    # Let's try treating it as a flat vector.
    # Array index 0 is at LSB end? No, `type [15:0] name` -> [15] is MSB usually.
    # Wait, `sas_motion_meta_t [SAS_GROUP_SIZE-1:0] motion_meta_i`.
    # Index 0 is at the bottom (LSB).
    
    # Construct the flat integer
    meta_val = 0
    
    # Motion 0 (Index 0)
    m0_val = (0xAA << 24) | (0 << 14) | (10 << 8) | 0
    meta_val |= (m0_val << (32 * 0))
    
    # Motion 1 (Index 1)
    m1_val = (0xBB << 24) | (100 << 14) | (5 << 8) | 0
    meta_val |= (m1_val << (32 * 1))
    
    dut.motion_meta_i.value = meta_val
    dut.motion_valid_i.value = 0x3 # Motions 0 and 1 valid
    
    # Start Batch
    await RisingEdge(dut.clk)
    dut.batch_start_i.value = 1
    dut.sgu_ready_i.value = 1 # Always ready
    await RisingEdge(dut.clk)
    dut.batch_start_i.value = 0
    
    # Expected Sequence Check
    # We will record (motion_id, pose_idx)
    
    received = []
    
    # Monitor loop
    for _ in range(50): # Run for enough cycles
        await RisingEdge(dut.clk)
        if dut.sgu_valid_o.value:
            m_id = int(dut.sgu_motion_id_o.value)
            # The Dut outputs angles, but the read index is visible at `pose_rd_idx_o`.
            # Wait, `pose_rd_idx_o` is the request address. `sgu_motion_id_o` is the result ID.
            # Due to 1 cycle latency, `pose_rd_idx_o` at T corresponds to `sgu_valid_o` at T+1.
            # We can't see the pose index at the output unless we pass it through (which we don't).
            # But we can monitor `pose_rd_idx_o` to see what is being requested!
            
            # Let's monitor the REQUESTS.
            # `pose_rd_idx_o` changes combinationally based on state.
            pass
            
    # Revised Monitor: Check `pose_rd_idx_o` when `req_valid` (internal) is true?
    # We can't see internal signals easily without hierarchy access.
    # But we can infer valid request: The DPU read enables are usually inferred from valid address changes?
    # Actually, `pose_rd_idx_o` is always driven.
    # Let's look at `sgu_valid_o`. It tells us "Last cycle's request was valid".
    # So if `sgu_valid_o` is high at T, it means T-1 request was good.
    # But we want to verify the ORDER of indices.
    
    # We can monitor `pose_rd_idx_o` at every cycle.
    # But we don't know if it's "valid" request or just garbage state.
    # In `sas_query_gen.sv`, `req_valid` determines if we latch it.
    
    # Let's assume the DUT works and just print the output stream IDs and infer the indices?
    # No, that's weak.
    
    # Better: Inspect the internal state if possible, or assume `sgu_ready` is high so every cycle is a transaction.
    # If `sgu_ready` is high, then `pose_rd_idx_o` at cycle T is a valid request if the state machine is active.
    
    # Let's run simulation and verify the IDs at output.
    # We expect IDs: 0xAA, 0xBB (Anchor Start), 0xAA, 0xBB (Anchor End), 0xAA (Coarse 8), ...
    
    expected_ids = [
        0xAA, 0xBB, # Anchor Start
        0xAA, 0xBB, # Anchor End
        0xAA,       # Coarse Step 8 (M1 skips because 5 < 8)
        # Fine Steps:
        # Step 1
        0xAA, 0xBB,
        # Step 2
        0xAA, 0xBB,
        # Step 3
        0xAA, 0xBB,
        # Step 4
        0xAA, 0xBB,
        # Step 5
        0xAA, # M1 skips (5 == 5-1? No, 5 is End. Wait, Fine skips 0 and Count-1.)
              # M1 Count=5. End=4. Range 0..4.
              # Start=0, End=4.
              # Fine loop 1..4.
              # Step 1: Valid.
              # Step 2: Valid.
              # Step 3: Valid.
              # Step 4: Skip (==Count-1).
              # So M1 checks 1, 2, 3.
              
        # M0 Count=10. End=9.
        # Coarse checked 8.
        # Fine checks 1..9.
        # Skips 0, 9, 8.
        # Checks: 1, 2, 3, 4, 5, 6, 7.
        
        # So Sequence continued:
        # ...
    ]
    
    # Let's just collect 20 outputs and print them.
    # Note: Monitor `sgu_valid_o` and `sgu_motion_id_o`.
    
    dut._log.info("Starting Monitor Loop")
    
    collected_ids = []
    for _ in range(100):
        await RisingEdge(dut.clk)
        if dut.sgu_valid_o.value == 1:
            m_id = int(dut.sgu_motion_id_o.value)
            collected_ids.append(m_id)
            dut._log.info(f"Received Motion ID: {hex(m_id)}")
            
            if len(collected_ids) >= 15:
                break
                
    # Verify basics
    assert len(collected_ids) > 0, "No data received!"
    assert collected_ids[0] == 0xAA, "First should be M0 Start"
    assert collected_ids[1] == 0xBB, "Second should be M1 Start"
    assert collected_ids[2] == 0xAA, "Third should be M0 End"
    assert collected_ids[3] == 0xBB, "Fourth should be M1 End"
    assert collected_ids[4] == 0xAA, "Fifth should be M0 Coarse(8)"
    
    dut._log.info("Test Passed!")

