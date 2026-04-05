import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, ReadOnly
import sys
import os

# Add common dir
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "common")))
from sgu_config import configure_link_params_via_port, configure_sgu_geom_via_port

class CHTDualPortMock:
    def __init__(self, dut):
        self.dut = dut
        # 1-bit CHT semantics: 0 = safe history, 1 = collision_seen.
        self.safe_bit = 0

    async def run(self):
        while True:
            await RisingEdge(self.dut.clk)
            
            # Active Port (Prio 0)
            act_req = self.dut.active_req_o.value
            # Shadow Port (Prio 1)
            sha_req = self.dut.shadow_req_o.value
            
            # Active Grant & Data (packed as [PARALLELISM-1:0][CHT_DATA_W-1:0])
            act_grant = 0
            act_data_flat = 0
            if act_req is not None and int(act_req) != 0:
                req_int = int(act_req)
                for i in range(4): # PARALLELISM
                    if (req_int >> i) & 1:
                        act_grant |= (1 << i)
                        # Return "safe" for each granted lane under 1-bit CHT mode.
                        act_data_flat |= (self.safe_bit << i)
            
            self.dut.active_grant_i.value = act_grant
            self.dut.active_rdata_i.value = act_data_flat

            # Shadow Grant & Data
            sha_grant = 0
            sha_data_flat = 0
            if sha_req is not None and int(sha_req) != 0:
                req_int = int(sha_req)
                for i in range(4):
                    if (req_int >> i) & 1:
                        sha_grant |= (1 << i)
                        sha_data_flat |= (self.safe_bit << i)
            
            self.dut.shadow_grant_i.value = sha_grant
            self.dut.shadow_rdata_i.value = sha_data_flat


@cocotb.test()
async def test_subsystem_basic(dut):
    # Setup
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    cht_mock = CHTDualPortMock(dut)
    cocotb.start_soon(cht_mock.run())

    # Reset
    dut.rst_n.value = 0
    dut.soft_rst_n_i.value = 0
    dut.sas_valid_i.value = 0
    dut.disp_q_coll_re_i.value = 1 # Always ready to read
    dut.disp_q_noncoll_re_i.value = 1
    dut.cdu_collision_found_i.value = 0
    dut.cdu_idle_i.value = 1
    dut.cfg_shift_i.value = 0
    
    await Timer(50, units="ns")
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1
    await RisingEdge(dut.clk)
    
    dut._log.info("Configuring SGU...")

    # 1. LLUT Config: Link 0 -> Start=0, Count=1
    # LLUT Addr Base = 0x000.
    # We write directly here for simplicity as llut_config.py might assume file reading.
    # Word 0 maps to Link 0? SGU implementation detail:
    # sphere_gen_top.sv: u_geom_mem (local_geom_sram) handles 0x000-0x0FF as LLUT.
    # It writes to `llut_mem`.
    # Layout: {count[5:0], start[3:0]}
    
    dut.cfg_we_i.value = 1
    dut.cfg_addr_i.value = 0
    dut.cfg_wdata_i.value = (1 << 4) | 0
    await RisingEdge(dut.clk)
    dut.cfg_we_i.value = 0
    
    # 2. Link Parameters (URDF)
    # Link 0: Fixed Identity
    await configure_link_params_via_port(dut, dut.clk, base_addr=0, link_idx=0, 
                                         rot_id=0, tx=0, ty=0, tz=0, 
                                         active=1, is_last=1, axis_type=3, joint_idx=0, invert_axis=0)
    
    # 3. Local Geom
    # Link 0, Sphere 0 -> (0,0,0), R=1.0
    # base_addr=0x500 (SGU_REG_OFFSET_GEOM), Row 0, Lane 0
    await configure_sgu_geom_via_port(dut, dut.clk, 0x500, 0, 0, 0.0, 0.0, 0.0, 1.0)
    
    dut._log.info("Configuration Complete")
    
    # Scenario 1: Drive Channel 0
    dut.sas_angles_i.value = 0 # All angles 0
    dut.sas_valid_i.value = 1 # Bit 0 = 1 (Channel 0)
    
    dut._log.info("Driving Channel 0...")

    # Wait for completion
    # We expect `disp_q_noncoll_empty_o` to go Low (since CHT returns Safe)
    
    received = False
    for i in range(200):
        await RisingEdge(dut.clk)
        if dut.disp_q_noncoll_empty_o.value == 0:
            dut._log.info("Received Dispatcher Task from Channel 0")
            received = True
            break
            
    assert received, "Dispatcher Queue 0 Empty Timeout"
    
    # Verify Active Channel
    assert dut.active_channel_o.value == 0, "Active Channel should be 0"
    
    # Stop Input
    dut.sas_valid_i.value = 0
    
    # Allow pipe to drain (Consumer is active)
    await Timer(200, units="ns")
    
    dut._log.info("Test Passed")

# -----------------------------------------------------------------------------
# Deep Test: Channel Switching
# -----------------------------------------------------------------------------
@cocotb.test()
async def test_channel_switching(dut):
    """Verify that the arbiter switches from Ch0 to Ch1 after Ch0 is done."""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    cht_mock = CHTDualPortMock(dut)
    cocotb.start_soon(cht_mock.run())

    # Reset
    dut.rst_n.value = 0
    dut.soft_rst_n_i.value = 0
    dut.sas_valid_i.value = 0
    dut.disp_q_coll_re_i.value = 1 
    dut.disp_q_noncoll_re_i.value = 1
    dut.cdu_collision_found_i.value = 0
    dut.cdu_idle_i.value = 1
    dut.cfg_shift_i.value = 0
    await Timer(50, units="ns")
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1
    await RisingEdge(dut.clk)

    # Config SGU (Identity Link 0, 1 Sphere)
    await configure_link_params_via_port(dut, dut.clk, 0, 0, 0, 0, 0, 0, 1, 1, 3, 0, 0)
    await configure_sgu_geom_via_port(dut, dut.clk, 0x500, 0, 0, 0.0, 0.0, 0.0, 1.0)
    dut.cfg_we_i.value = 1
    dut.cfg_addr_i.value = 0
    dut.cfg_wdata_i.value = (1 << 4) | 0
    await RisingEdge(dut.clk)
    dut.cfg_we_i.value = 0

    # 1. Drive BOTH Channels
    # Ch0: Valid @ Bit 0, Ch1: Valid @ Bit 1
    dut.sas_valid_i.value = 0x3 
    await RisingEdge(dut.clk)
    dut.sas_valid_i.value = 0 # Single pulse
    
    # 2. Monitor: Should start with Ch0
    await Timer(100, units="ns")
    assert dut.active_channel_o.value == 0, "Arbiter should pick Ch0 first"
    
    # 3. Wait for Ch0 to finish (Queue empty and SGU/Pred idle)
    # We simulate slow consumption if needed, but here re_i=1
    while not (dut.predictor_idle_o.value & 1) or not dut.disp_q_noncoll_empty_o.value:
        await RisingEdge(dut.clk)
    
    # 4. Wait for Arbiter to switch
    # Switching happens when Ch0 is empty AND pred_idle AND cdu_idle
    for _ in range(20):
        await RisingEdge(dut.clk)
        if dut.active_channel_o.value == 1:
            break
            
    assert dut.active_channel_o.value == 1, "Arbiter failed to switch to Ch1"
    dut._log.info("Successfully switched to Channel 1")

    # 5. Verify Ch1 processing
    # Wait for Ch1 task to appear
    received = False
    for _ in range(100):
        await RisingEdge(dut.clk)
        if dut.disp_q_noncoll_empty_o.value == 0:
            received = True
            break
    assert received, "No data from Channel 1 after switch"
    dut._log.info("Channel Switching Test Passed!")

# -----------------------------------------------------------------------------
# Deep Test: Collision Abort & Flush
# -----------------------------------------------------------------------------
@cocotb.test()
async def test_collision_abort_flush(dut):
    """Verify that a collision result flushes the current channel."""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    cht_mock = CHTDualPortMock(dut)
    cocotb.start_soon(cht_mock.run())

    # Reset
    dut.rst_n.value = 0
    dut.soft_rst_n_i.value = 0
    dut.sas_valid_i.value = 0
    dut.disp_q_coll_re_i.value = 0 # STALL consumption to fill queues
    dut.disp_q_noncoll_re_i.value = 0
    dut.cdu_collision_found_i.value = 0
    dut.cdu_idle_i.value = 1
    await Timer(50, units="ns")
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1
    await RisingEdge(dut.clk)

    # Config (10 spheres for Link 0 to make it last longer)
    # Link 0: Count=10
    dut.cfg_we_i.value = 1
    dut.cfg_addr_i.value = 0
    dut.cfg_wdata_i.value = (10 << 4) | 0 # 10 spheres
    await RisingEdge(dut.clk)
    dut.cfg_we_i.value = 0
    await configure_link_params_via_port(dut, dut.clk, 0, 0, 0, 0, 0, 0, 1, 1, 3, 0, 0)
    for i in range(10):
        await configure_sgu_geom_via_port(dut, dut.clk, 0x500, i//4, i%4, 0.0, 0.0, 0.0, 1.0)

    # 1. Drive Channel 0
    dut.sas_valid_i.value = 1
    await RisingEdge(dut.clk)
    dut.sas_valid_i.value = 0

    # 2. Wait for some data to enter Queue
    while dut.disp_q_noncoll_empty_o.value:
        await RisingEdge(dut.clk)
    dut._log.info("Channel 0 is active and has data in queue.")

    # 3. Simulate Collision Found in CDU
    dut.cdu_collision_found_i.value = 1
    await RisingEdge(dut.clk)
    dut.cdu_collision_found_i.value = 0
    
    # 4. Verify Flush & Arbiter Reset
    # Arbiter should return to IDLE immediately
    await RisingEdge(dut.clk)
    # Note: In IDLE, if no other channel has data, active_idx might persist 
    # but arb_state goes to IDLE.
    # The most visible sign is q_empty becomes 1 because of flush.
    assert dut.disp_q_noncoll_empty_o.value == 1, "Queue should be flushed after collision"
    dut._log.info("Queue successfully flushed.")

    # 5. Verify Predictor is Idle (reset/flush worked)
    assert (dut.predictor_idle_o.value & 1), "Predictor 0 should be idle after flush"
    
    dut._log.info("Collision Abort & Flush Test Passed!")
