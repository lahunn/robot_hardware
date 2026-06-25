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
import csv


async def run_single_problem(dut, problem_set, problem_idx):
    """
    执行单个问题的完整流程，返回耗时（秒）、状态、碰撞检测次数和硬件周期数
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
    
    # Pre-check start and goal validity
    start_free, _, _ = await env._state_fp_probe(np.array(prob['start']))
    goal_free, _, _ = await env._state_fp_probe(np.array(prob['goal']))
    
    if not start_free or not goal_free:
        dut._log.warning(f"[SKIP] {problem_set}-{problem_idx}: Start or Goal is in collision!")
        return 0, "SKIPPED", 0, 0

    import cocotb.utils
    planner = BITStar(env, batch_size=16, T=1000)
    
    # Clear hardware cycle counter before planning
    await driver.clear_cycle_counter()
    
    t0 = cocotb.utils.get_sim_time('ns')
    res = await planner.plan(
        pathLengthLimit=2.5, 
        dump_log=False, 
        time_budget=200,
        refine_time_budget=200
    )
    t1 = cocotb.utils.get_sim_time('ns')
    
    sim_time_s = ((t1 - t0) * 1e-9)/4
    status = "SUCCESS" if res['success'] else "FAILED"
    checks = res['collision_checks']
    hw_cycles = driver.total_hw_cycles
    
    dut._log.info(f"[{problem_set}-{problem_idx}] Status: {status}, SimTime: {sim_time_s:.6f}s, Cycles: {hw_cycles}, Checks: {checks}")
    
    return sim_time_s, status, checks, hw_cycles


@cocotb.test()
async def test_simple_plan_repro(dut):
    """
    遍历 G1-G5，确保每组测试 10 个有效问题
    """
    # 1. Setup Clock & Reset (Fixed unit warning)
    cocotb.start_soon(Clock(dut.clk, 2.22, unit="ns").start())
    dut.rst_n.value = 0
    await Timer(100, unit="ns")
    dut.rst_n.value = 1

    # 2. Initialize HAL and Driver
    axi_master = AxiMaster(
        AxiBus.from_prefix(dut, "s_axi"), dut.clk, dut.rst_n, reset_active_level=False
    )
    logging.getLogger("cocotb.mpaccel_top.s_axi").setLevel(logging.WARNING)
    hal = CocotbHALAdapter(axi_master, dut=dut)
    driver = MPAccelDriver(hal)
    dut._driver = driver  # 挂载到 dut
    dut._log.info("[INFO] Driver and HAL Initialized.")

    sets = [f"G{i}" for i in range(1, 6)]
    TARGET_VALID_PROBLEMS = 35
    MAX_PROBLEM_INDEX = 35

    # Open CSV for recording
    with open('record.csv', 'w', newline='') as csvfile:
        fieldnames = ['problem', 'sim_time', 'hw_cycles', 'total_checks', 'status']
        writer = csv.DictWriter(csvfile, fieldnames=fieldnames)
        writer.writeheader()

        for g in sets:
            times = []
            cycles = []
            success_cnt = 0
            valid_cnt = 0
            problem_idx = 0
            
            while valid_cnt < TARGET_VALID_PROBLEMS and problem_idx < MAX_PROBLEM_INDEX:
                sim_time, status, checks, hw_cycles = await run_single_problem(dut, g, problem_idx)
                
                if status != "SKIPPED":
                    # Record to CSV
                    writer.writerow({
                        'problem': f"{g}-{problem_idx}",
                        'sim_time': f"{sim_time:.6f}",
                        'hw_cycles': hw_cycles,
                        'total_checks': checks,
                        'status': status
                    })
                    csvfile.flush() # Ensure data is written
                    
                    times.append(sim_time)
                    cycles.append(hw_cycles)
                    valid_cnt += 1
                    if status == "SUCCESS":
                        success_cnt += 1
                
                problem_idx += 1
                
            avg_time = sum(times) / len(times) if times else float('nan')
            avg_cycles = sum(cycles) / len(cycles) if cycles else float('nan')
            dut._log.info(f"[SUMMARY] {g}: avg_time={avg_time:.4f}s, avg_cycles={avg_cycles:.0f}, success={success_cnt}/{valid_cnt} (Target: {TARGET_VALID_PROBLEMS})")

    dut._log.info("Multi-problem test finished, results saved to record.csv.")

