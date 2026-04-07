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
import time


async def run_single_problem(dut, problem_set, problem_idx):
    """
    执行单个问题的完整流程，返回耗时（秒）和结果
    """
    problems_path = os.path.join(PROJECT_ROOT, f"problems/{problem_set}/problems.pkl")
    pm = ProblemManager(problems_path)
    prob = pm.init_new_problem(problem_idx)
    obstacles = [(np.array(pos), np.array(he)) for he, pos in prob['obstacles']]
    robot_config = MPAccelDriver.get_default_iiwa_config()
    driver = dut._driver
    env = MPAccelEnv(driver, robot_config, obstacles)
    await env.init_hardware()
    env.set_problem(np.array(prob['start']), np.array(prob['goal']))
    start_free, _, _ = await env._state_fp_probe(np.array(prob['start']))
    goal_free, _, _ = await env._state_fp_probe(np.array(prob['goal']))
    if not start_free or not goal_free:
        dut._log.warning(f"[WARNING] {problem_set}-{problem_idx}: Start or Goal is in collision! Planner will fail.")
    import cocotb.utils
    planner = BITStar(env, batch_size=16, T=2000)
    t0 = cocotb.utils.get_sim_time('ns')
    res = await planner.plan(pathLengthLimit=float('inf'), dump_log=False)
    t1 = cocotb.utils.get_sim_time('ns')
    sim_time_s = (t1 - t0) * 1e-9
    dut._log.info(f"[{problem_set}-{problem_idx}] Status: {'SUCCESS' if res['success'] else 'FAILED'}, SimTime: {sim_time_s:.6f}s, Checks: {res['collision_checks']}")
    return sim_time_s, res['success']


@cocotb.test()
async def test_simple_plan_repro(dut):
    """
    遍历G1-G5各10个问题，分别计算平均耗时
    """
    # 1. Setup Clock & Reset
    cocotb.start_soon(Clock(dut.clk, 2.22, units="ns").start())
    dut.rst_n.value = 0
    await Timer(100, units="ns")
    dut.rst_n.value = 1

    # 2. Initialize HAL and Driver
    axi_master = AxiMaster(
        AxiBus.from_prefix(dut, "s_axi"), dut.clk, dut.rst_n, reset_active_level=False
    )
    logging.getLogger("cocotb.mpaccel_top.s_axi").setLevel(logging.WARNING)
    hal = CocotbHALAdapter(axi_master, dut=dut)
    driver = MPAccelDriver(hal)
    dut._driver = driver  # 挂载到dut，便于run_single_problem使用
    dut._log.info("[INFO] Driver and HAL Initialized.")

    sets = [f"G{i}" for i in range(1,6)]
    num_problems = 10
    for g in sets:
        times = []
        success_cnt = 0
        for idx in range(num_problems):
            t, succ = await run_single_problem(dut, g, idx)
            times.append(t)
            if succ:
                success_cnt += 1
        avg_time = sum(times) / len(times) if times else float('nan')
        dut._log.info(f"[SUMMARY] {g}: avg_time={avg_time:.4f}s, success={success_cnt}/{num_problems}")
