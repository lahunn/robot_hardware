import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
from cocotbext.axi import AxiBus, AxiMaster
import numpy as np
import os
import sys

# Setup paths to import our production driver from trace_generation_board
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../"))
sys.path.append(PROJECT_ROOT)

from trace_generation_board.core.collision.mpaccel.driver import MPAccelDriver
from trace_generation_board.core.collision.mpaccel.hal_sim import CocotbHALAdapter

@cocotb.test()
async def test_issue_repro(dut):
    """
    Reproduce the 'Hardware Blindness' and 'Timeout' issues in simulation.
    """
    # 1. Setup Clock & Reset
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    dut.rst_n.value = 0
    await Timer(100, units="ns")
    dut.rst_n.value = 1

    # 2. Initialize AXI Master and Driver
    # Note: Using the board-side driver logic
    axi_master = AxiMaster(
        AxiBus.from_prefix(dut, "s_axi"), dut.clk, dut.rst_n, reset_active_level=False
    )
    hal_sim = CocotbHALAdapter(axi_master, dut=dut)
    driver = MPAccelDriver(hal=hal_sim)

    dut._log.info("--- REPRO: Driver Initialized ---")

    # 3. Step 1: Configure Robot (Use the EXACT IIWA config from driver)
    robot_config = MPAccelDriver.get_default_iiwa_config()
    await driver.init_robot(robot_config)
    dut._log.info("--- REPRO: IIWA Hardware Config Loaded ---")

    # 4. Step 2: Load Massive Obstacle (Force Octree to be FULL)
    # This matches the board-side test where we injected (center=0, half_ext=2)
    obstacles = [(np.array([0.0, 0.0, 0.0]), np.array([2.0, 2.0, 2.0]))]
    await driver.update_environment(obstacles)
    dut._log.info("--- REPRO: Massive Obstacle Loaded (Expect FULL Octree) ---")

    # Clear all 16 SAS motion slots
    for slot in range(16):
        base_addr = 0x4000 + slot * 32
        for word_idx in range(8):
            await hal_sim.write(base_addr + word_idx * 4, 0)

    # 5. Step 3: Test Point Checks (Mirroring the 'is_point_free' that timed out)
    # We test the Start state (0,0,0...) and a random state
    test_poses = [
        np.array([0.0] * 7),
        np.array([0.5] * 7)
    ]

    for i, pose in enumerate(test_poses):
        dut._log.info(f"--- REPRO: Checking Pose {i}: {pose} ---")
        
        # In hardware, a point check is an edge with steps=1 (count=0 in SAS RAM)
        driver.add_edge_task(pose, pose, eps=1.0)
        
        try:
            # This is where the Timeout happened on the board
            results = await driver.execute_batch()
            dut._log.info(f"--- REPRO: Result for Pose {i} = {results} (Free=True, Collided=False) ---")
        except Exception as e:
            dut._log.error(f"--- REPRO: DETECTED HANG/TIMEOUT at Pose {i}: {e} ---")
            
            # Analyze Result Collector state if timed out
            # We can peek into the DUT signals directly in simulation
            try:
                busy = dut.u_result_collector.is_busy_o.value
                done = dut.u_result_collector.irq_done_o.value
                sticky = dut.u_result_collector.collision_sticky.value
                sent = dut.u_result_collector.all_tasks_sent_i.value
                dut._log.error(f"--- DEBUG: Collector State: busy={busy}, done={done}, sticky_coll={sticky}, sent_all={sent}")
            except AttributeError:
                dut._log.error("--- DEBUG: Could not access internal collector signals.")
            
            raise e

    dut._log.info("REPRO TEST FINISHED.")
