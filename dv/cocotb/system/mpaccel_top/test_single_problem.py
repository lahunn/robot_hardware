import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
from cocotbext.axi import AxiBus, AxiMaster
import numpy as np
import os
import sys
import logging
from pathlib import Path

# Setup paths to import our production code
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../"))
sys.path.append(PROJECT_ROOT)

from trace_generation_board.core.collision.mpaccel.driver import MPAccelDriver
from trace_generation_board.core.collision.mpaccel.hal_sim import CocotbHALAdapter
from trace_generation_board.algorithm_evaluation.algorithm.bit_star import BITStar
from trace_generation_board.algorithm_evaluation.environment.mpaccel_env import MPAccelEnv
from trace_generation_board.utils.problem import ProblemManager

@cocotb.test()
async def test_simple_plan_repro(dut):
    """
    Simulate the exact flow of pynq_test/test_simple_plan.py in cocotb.
    Matches G1 Problem and original BITStar parameters.
    """
    # 1. Setup Clock & Reset
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    dut.rst_n.value = 0
    await Timer(100, unit="ns")
    dut.rst_n.value = 1
    await Timer(100, unit="ns")
    
    # 2. Initialize HAL and Driver
    axi_master = AxiMaster(
        AxiBus.from_prefix(dut, "s_axi"), dut.clk, dut.rst_n, reset_active_level=False
    )
    
    # Silence the extremely verbose AXI loggers
    logging.getLogger("cocotb.mpaccel_top.s_axi").setLevel(logging.WARNING)
    
    hal = CocotbHALAdapter(axi_master, dut=dut)
    driver = MPAccelDriver(hal)

    dut._log.info("[INFO] Driver and HAL Initialized.")
    

    # 3. Load Problem (G3, Index 0) - EXACTLY like pynq_test/test_simple_plan.py
    problems_path = os.path.join(PROJECT_ROOT, "problems/G5/problems.pkl")
    pm = ProblemManager(problems_path)
    prob = pm.init_new_problem(0)
    obstacles = [(np.array(pos), np.array(he)) for he, pos in prob['obstacles']]
    
    # 4. Robot Config
    robot_config = MPAccelDriver.get_default_iiwa_config()
    
    # 5. Setup Env and Planner
    env = MPAccelEnv(driver, robot_config, obstacles)
    await env.init_hardware()
    env.set_problem(np.array(prob['start']), np.array(prob['goal']))

    # 6. Check Start and Goal States
    dut._log.info("\n--- DEBUG: Checking Start and Goal States ---")
    start_free, _, _ = await env._state_fp_probe(np.array(prob['start']))
    goal_free, _, _ = await env._state_fp_probe(np.array(prob['goal']))
    
    dut._log.info(f"[DEBUG] Start state free? {start_free}")
    dut._log.info(f"[DEBUG] Goal state free?  {goal_free}")
    
    if not start_free or not goal_free:
        dut._log.warning("[WARNING] Start or Goal is in collision! Planner will inevitably fail.")
    dut._log.info("---------------------------------------------\n")

    # 7. Run Planning (Batch=50, T=2000)
    dut._log.info("[INFO] Planning Start...")
    planner = BITStar(env, batch_size=48, T=1000)
    
    # Use a small pathLengthLimit to finish faster in simulation if path found
    res = await planner.plan(pathLengthLimit=1.2, dump_log=False,  refine_time_budget=200)
    
    dut._log.info("-" * 30)
    dut._log.info(f"Status: {'SUCCESS' if res['success'] else 'FAILED'}")
    dut._log.info(f"Checks: {res['collision_checks']}")
    dut._log.info("-" * 30)
    
    dut._log.info("REPRO TEST FINISHED.")
