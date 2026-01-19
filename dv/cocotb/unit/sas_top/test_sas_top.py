# Testbench for SAS Top Level (Integration)

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer

async def reset_dut(dut):
    dut.rst_n.value = 0
    dut.cfg_we.value = 0
    dut.cfg_addr.value = 0
    dut.cfg_wdata.value = 0
    dut.rx_valid.value = 0
    dut.rx_data.value = 0
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

@cocotb.test()
async def test_sas_integration(dut):
    """Verify complete SAS flow with Mock S-COPU."""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await reset_dut(dut)
    
    # 1. Fill Pose Buffer
    # We send 2 poses.
    # Pose 0: All zeros (LSB 0 -> Safe)
    # Pose 1: Angle[0] = 1 (LSB 1 -> Collision)
    
    # Write Pose 0
    dut.rx_valid.value = 1
    dut.rx_data.value = 0 # 112 bits of 0
    await RisingEdge(dut.clk)
    
    # Write Pose 1
    # joint_angles_t is packed. angles[0] is [31:16]? No.
    # struct packed { logic signed [15:0] angles [7]; }
    # angles[6] is MSB, angles[0] is LSB in packed struct?
    # Usually: [6] [5] ... [0].
    # So angles[0] is bits [15:0].
    # Set bit 0 to 1.
    dut.rx_data.value = 1 
    await RisingEdge(dut.clk)
    
    dut.rx_valid.value = 0
    
    # 2. Configure Metadata
    # Motion 0: Start=0, Count=2.
    # ID=0.
    # [31:24] id=0, [23:14] start=0, [13:8] count=2, [7:0] pad=0.
    # Val = (0<<24) | (0<<14) | (2<<8) | 0 = 0x00000200
    
    # Write to 0x5000 (Meta 0)
    dut.cfg_we.value = 1
    dut.cfg_addr.value = 0x5000
    dut.cfg_wdata.value = 0x00000200
    await RisingEdge(dut.clk)
    
    dut.cfg_we.value = 0
    
    # 3. Start Batch
    # Write 1 to 0x5040
    dut.cfg_we.value = 1
    dut.cfg_addr.value = 0x5040
    dut.cfg_wdata.value = 1
    await RisingEdge(dut.clk)
    dut.cfg_we.value = 0
    
    # 4. Wait for processing
    # QG should send Pose 0 (Safe) -> S-COPU -> RPU (No Coll).
    # QG should send Pose 1 (Coll) -> S-COPU -> RPU (Coll).
    # RPU should set Collision Mask [0] = 1.
    # QG should see stop signal and stop.
    
    for _ in range(50):
        await RisingEdge(dut.clk)
        
    # 5. Check Result
    # Read 0x5050 (Collision Mask)
    # Expect bit 0 set.
    
    # Simulate Read
    dut.cfg_addr.value = 0x5050
    # Wait combinational delay (or next edge for logic)
    await Timer(1, units="ns") 
    
    rdata = int(dut.cfg_rdata.value)
    dut._log.info(f"Read RPU Collision Mask: {hex(rdata)}")
    
    assert (rdata & 1) == 1, "Motion 0 should have collided!"
    
    dut._log.info("Test Passed!")
