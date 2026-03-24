#!/usr/bin/env python3
import asyncio, sys, time, numpy as np, gc
from pathlib import Path
from pynq import Overlay

# Add project root to sys.path
REPO_ROOT = Path(__file__).resolve().parents[1]
sys.path.append(str(REPO_ROOT))

from trace_generation_board.core.collision.mpaccel.driver import MPAccelDriver
from trace_generation_board.core.collision.mpaccel.hal_pynq import PynqHALAdapter
from trace_generation_board.algorithm_evaluation.algorithm.bit_star import BITStar
from trace_generation_board.algorithm_evaluation.environment.mpaccel_env import MPAccelEnv
from trace_generation_board.utils.problem import ProblemManager

async def run_simple_test():
    # 1. Load Hardware
    print("[INFO] Loading Bitstream...")
    ol = Overlay("ready_to_test/ps_mpa.bit")
    hal = PynqHALAdapter(ol.mpaccel_top_0, use_interrupt=False) # Fast Polling
    driver = MPAccelDriver(hal)

    # 2. Load Problem (G1, Index 0)
    pm = ProblemManager(str(REPO_ROOT / "problems/G5/problems.pkl"))
    prob = pm.init_new_problem(0)
    obstacles = [(np.array(pos), np.array(he)) for he, pos in prob['obstacles']]
    
    # 3. Robot Config (7-DOF IIWA from Driver)
    robot_config = MPAccelDriver.get_default_iiwa_config()
    
    # 4. Setup Env and Planner
    env = MPAccelEnv(driver, robot_config, obstacles)
    await env.init_hardware()
    env.set_problem(np.array(prob['start']), np.array(prob['goal']))

    print("\n--- DEBUG: Checking Start and Goal States ---")
    start_free, _, _ = await env._state_fp_probe(np.array(prob['start']))
    goal_free, _, _ = await env._state_fp_probe(np.array(prob['goal']))
    print(f"[DEBUG] Start state free? {start_free}")
    print(f"[DEBUG] Goal state free?  {goal_free}")
    if not start_free or not goal_free:
        print("[WARNING] Start or Goal is in collision! Planner will inevitably fail.")
    print("---------------------------------------------\n")

    print(f"[INFO] Planning Start...")
    planner = BITStar(env, batch_size=50, T=100)
    
    t0 = time.perf_counter()
    res = await planner.plan(pathLengthLimit=float('inf'), dump_log=False)
    t1 = time.perf_counter()

    # 5. Output
    print("-" * 30)
    print(f"Status: {'SUCCESS' if res['success'] else 'FAILED'}")
    print(f"Time:   {t1-t0:.4f}s")
    print(f"Checks: {res['collision_checks']}")
    print("-" * 30)

    # Cleanup
    del ol
    gc.collect()
    await asyncio.sleep(0.2)

if __name__ == "__main__":
    # Use manual loop management for PYNQ stability
    loop = asyncio.new_event_loop()
    asyncio.set_event_loop(loop)
    try:
        loop.run_until_complete(run_simple_test())
    finally:
        loop.close()
