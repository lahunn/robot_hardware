import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
from cocotbext.axi import AxiBus, AxiMaster
import numpy as np
import os
import sys

# Setup paths to import our driver
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../"))
sys.path.append(PROJECT_ROOT)

from trace_generation.core.collision.mpaccel.driver import MPAccelDriver
from trace_generation.core.collision.mpaccel.hal_sim import CocotbHALAdapter


@cocotb.test()
async def test_driver_verification(dut):
    """
    Full-stack verification: Uses the production MPAccelDriver 
    to drive the actual SystemVerilog RTL in simulation.
    Supports AXI Full / Burst mode.
    """

    # 1. Setup Clock & Reset
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    dut.rst_n.value = 0
    await Timer(100, units="ns")
    dut.rst_n.value = 1

    # 2. Initialize AXI Master and Driver
    axi_master = AxiMaster(
        AxiBus.from_prefix(dut, "s_axi"), dut.clk, dut.rst_n, reset_active_level=False
    )
    hal_sim = CocotbHALAdapter(axi_master)
    driver = MPAccelDriver(hal=hal_sim)

    dut._log.info("Driver Initialized with cocotb HAL Adapter.")

    # 3. Step 1: Initialize Robot (SGU Config)
    # Simple robot config with 2 links and 1 sphere each
    robot_config = {
        "links": [
            {
                "rot_id": 0,
                "t": [0.1, 0.0, 0.0],
                "active": True,
                "joint_idx": 0,
                "spheres": [[0.0, 0.0, 0.0, 0.05**2]],  # [x, y, z, r2]
            },
            {
                "rot_id": 0,
                "t": [0.1, 0.0, 0.0],
                "active": True,
                "joint_idx": 1,
                "spheres": [[0.0, 0.0, 0.0, 0.05**2]],
            },
        ]
    }
    await driver.init_robot(robot_config)
    dut._log.info("Robot configuration loaded.")

    # 4. Step 2: Load Environment (CDU Config)
    # Load a single occupied root node
    octree = [{"status": [2] * 8, "base_idx": 0}]
    await driver.update_environment(octree)
    dut._log.info("Environment octree loaded.")

    # 5. Step 3: Run Collision Check (SAS Batching)
    # Test task: Move from zero pose to 0.1 rad
    state_start = np.array([0.0] * 7)
    state_end = np.array([0.1] * 7)

    driver.add_edge_task(state_start, state_end, eps=0.02)

    dut._log.info("Executing batch collision check...")
    results = await driver.execute_batch()

    dut._log.info(f"Collision Results: {results}")

    # Simple sanity check: Driver should return a list of results
    assert len(results) == 1, "Should have 1 result for 1 task."

    dut._log.info("Verification PASSED!")
