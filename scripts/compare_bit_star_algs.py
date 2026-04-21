#!/usr/bin/env python3
import os
import sys
import numpy as np
import random
import time
import pickle
import asyncio

# Setup paths
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
sys.path.append(PROJECT_ROOT)
# To resolve relative imports in trace_generation
sys.path.append(os.path.join(PROJECT_ROOT, "trace_generation/algorithm_evaluation"))
# To resolve imports in trace_generation_board
sys.path.append(os.path.join(PROJECT_ROOT, "trace_generation_board/algorithm_evaluation"))

from trace_generation.core.robot.modular_env import ModularEnv
from trace_generation.algorithm_evaluation.algorithm.bit_star import BITStar as BITStarCPU
from trace_generation_board.algorithm_evaluation.algorithm.bit_star import BITStar as BITStarHW

class ProbeCounter:
    """Wrapper to count collision probe calls"""
    def __init__(self, env):
        self.env = env
        self.probe_calls = 0
        
    def _state_fp_probe(self, state):
        self.probe_calls += 1
        return self.env._state_fp_probe(state)
        
    def _edge_fp_probe(self, s1, s2):
        self.probe_calls += 1
        return self.env._edge_fp_probe(s1, s2)
        
    def __getattr__(self, name):
        return getattr(self.env, name)

async def run_hw_planner(planner, path_limit, time_budget):
    """Run the async BITStar from trace_generation_board"""
    return await planner.plan(pathLengthLimit=path_limit, time_budget=time_budget)

def compare_algs(prob_group="G5", prob_idx=0):
    problems_path = os.path.join(PROJECT_ROOT, f"problems/{prob_group}/problems.pkl")
    if not os.path.exists(problems_path):
        print(f"Error: Problem file {problems_path} not found.")
        return

    with open(problems_path, "rb") as f:
        problems = pickle.load(f)
    
    # G5 problem structure: [(halfExtents, position), ...], start, goal, _
    obstacles, start, goal, _ = problems[prob_idx]
    
    print(f"\n--- Comparing BIT* Algs on {prob_group}[{prob_idx}] ---")
    print(f"Start: {start}")
    print(f"Goal: {goal}")
    
    # Common parameters
    SEED = 42
    BATCH_SIZE = 50
    MAX_SAMPLES = 1000 # Increase samples for G5
    TIME_BUDGET = 20
    RRT_EPS = 0.1
    PATH_LIMIT = 1.2 # 120% of c_min

    # Initialize CPU Environment
    env = ModularEnv(
        robot_name="iiwa",
        collision_model_type="sphere",
        enable_self_collision=False,
    )
    env.load_obstacles(obstacles)
    env.init_state = start
    env.goal_state = goal
    env.collision_env.RRT_EPS = RRT_EPS

    # 1. Run original BITStar (trace_generation)
    print("\n[CPU VERSION] Running BITStar (trace_generation)...")
    np.random.seed(SEED)
    random.seed(SEED)
    
    cpu_env_wrapped = ProbeCounter(env)
    planner_cpu = BITStarCPU(cpu_env_wrapped, batch_size=BATCH_SIZE, T=MAX_SAMPLES)
    
    start_t = time.time()
    res_cpu = planner_cpu.plan(pathLengthLimit=PATH_LIMIT, dump_log=False, time_budget=TIME_BUDGET)
    duration_cpu = time.time() - start_t
    
    print(f"Result: Success={res_cpu['success']}, Cost={res_cpu['cost']:.4f}, Probes={cpu_env_wrapped.probe_calls}, Time={duration_cpu:.2f}s")

    # 2. Run new BITStar (trace_generation_board) - which is what the HW version uses
    print("\n[HW VERSION] Running BITStar (trace_generation_board) ON CPU ENV...")
    np.random.seed(SEED)
    random.seed(SEED)
    
    hw_env_wrapped = ProbeCounter(env)
    planner_hw = BITStarHW(hw_env_wrapped, batch_size=BATCH_SIZE, T=MAX_SAMPLES)
    
    start_t = time.time()
    res_hw = asyncio.run(run_hw_planner(planner_hw, PATH_LIMIT, TIME_BUDGET))
    duration_hw = time.time() - start_t
    
    print(f"Result: Success={res_hw['success']}, Cost={res_hw['cost']:.4f}, Probes={hw_env_wrapped.probe_calls}, Time={duration_hw:.2f}s")

    print("\n--- Summary ---")
    if res_cpu['success'] == res_hw['success']:
        print("Success consistency: MATCH")
        if res_cpu['success']:
            cost_diff = abs(res_cpu['cost'] - res_hw['cost'])
            print(f"Cost Difference: {cost_diff:.6f}")
    else:
        print("Success consistency: MISMATCH!")
        
    print(f"Probe Call Difference: {cpu_env_wrapped.probe_calls - hw_env_wrapped.probe_calls}")

    env.close()

if __name__ == "__main__":
    compare_algs()
