#!/usr/bin/env python3
import argparse
import asyncio
import sys
import time
import numpy as np
import gc
import os
import pickle
from pathlib import Path

# Add project root to sys.path
REPO_ROOT = Path(__file__).resolve().parents[1]
sys.path.append(str(REPO_ROOT))

from trace_generation_board.core.collision.mpaccel.driver import MPAccelDriver
from trace_generation_board.core.collision.mpaccel.hal_pynq import PynqHALAdapter
from trace_generation_board.algorithm_evaluation.algorithm.bit_star import BITStar
from trace_generation_board.algorithm_evaluation.environment.mpaccel_env import MPAccelEnv
from trace_generation_board.utils.problem import ProblemManager

def get_robot_config():
    """
    Returns a 7-DOF robot configuration (e.g., IIWA) for the hardware accelerator.
    """
    # Simplified IIWA-like configuration
    # tx, ty, tz are relative offsets between joints.
    # spheres are relative to the link coordinate system.
    links = [
        {
            "rot_id": 0, "t": [0.0, 0.0, 0.15], "active": True, "joint_idx": 0,
            "spheres": [[0.0, 0.0, 0.0, 0.08**2], [0.0, 0.0, 0.07, 0.07**2]]
        },
        {
            "rot_id": 0, "t": [0.0, 0.0, 0.20], "active": True, "joint_idx": 1,
            "spheres": [[0.0, 0.0, 0.0, 0.08**2], [0.0, 0.02, 0.1, 0.07**2]]
        },
        {
            "rot_id": 0, "t": [0.0, 0.0, 0.20], "active": True, "joint_idx": 2,
            "spheres": [[0.0, 0.0, 0.0, 0.08**2], [0.0, 0.0, 0.1, 0.07**2]]
        },
        {
            "rot_id": 0, "t": [0.0, 0.0, 0.20], "active": True, "joint_idx": 3,
            "spheres": [[0.0, 0.0, 0.0, 0.08**2], [0.0, 0.0, 0.1, 0.07**2]]
        },
        {
            "rot_id": 0, "t": [0.0, 0.0, 0.20], "active": True, "joint_idx": 4,
            "spheres": [[0.0, 0.0, 0.0, 0.08**2], [0.0, 0.0, 0.1, 0.07**2]]
        },
        {
            "rot_id": 0, "t": [0.0, 0.0, 0.20], "active": True, "joint_idx": 5,
            "spheres": [[0.0, 0.0, 0.0, 0.07**2], [0.0, 0.0, 0.05, 0.06**2]]
        },
        {
            "rot_id": 0, "t": [0.0, 0.0, 0.10], "active": True, "joint_idx": 6,
            "spheres": [[0.0, 0.0, 0.0, 0.05**2]]
        }
    ]
    return {"links": links}

async def run_batch_test(args):
    from pynq import Overlay
    
    # 1. Load Bitstream
    print(f"[INFO] Loading overlay: {args.bit}")
    ol = Overlay(args.bit)
    ip = getattr(ol, 'mpaccel_top_0')
    
    # 2. Setup HAL and Driver
    hal = PynqHALAdapter(ip, use_interrupt=False) # Polling for speed
    driver = MPAccelDriver(hal)
    
    # 3. Load Problem Set
    problem_file = REPO_ROOT / "problems" / args.difficulty / "problems.pkl"
    if not problem_file.exists():
        # Fallback to direct file if subdirectory doesn't exist
        problem_file = REPO_ROOT / "problems" / f"iiwa_7_200.pkl"
        
    print(f"[INFO] Loading problems from: {problem_file}")
    pm = ProblemManager(str(problem_file))
    
    num_to_test = min(args.num, len(pm.problems))
    print(f"[INFO] Starting batch test: {num_to_test} problems from {args.difficulty}")

    robot_config = get_robot_config()
    stats = {
        "success": 0,
        "total_time": 0.0,
        "collision_checks": 0,
        "path_lengths": [],
    }

    for i in range(num_to_test):
        print(f"\n[TEST] Problem {i+1}/{num_to_test}")
        
        # Load problem data
        prob_data = pm.init_new_problem(i)
        # ProblemManager returns (halfExtents, position)
        # MPAccelEnv expects (center, halfExtents)
        obstacles = [(np.array(pos), np.array(he)) for he, pos in prob_data['obstacles']]
        start = np.array(prob_data['start'])
        goal = np.array(prob_data['goal'])
        
        # 4. Initialize Environment for this problem
        env = MPAccelEnv(driver, robot_config, obstacles)
        await env.init_hardware()
        env.set_problem(start, goal)
        
        # 5. Run Planner
        planner = BITStar(env, batch_size=args.batch, T=args.max_samples)
        
        t_start = time.perf_counter()
        try:
            result = await planner.plan(pathLengthLimit=float('inf'), dump_log=False, time_budget=args.timeout)
        except Exception as e:
            print(f"      [ERROR] Planner crashed: {e}")
            continue
        t_end = time.perf_counter()
        
        duration = t_end - t_start
        
        # Update Stats
        if result['success']:
            stats["success"] += 1
            stats["path_lengths"].append(result['cost'])
            print(f"      [PASS] Time: {duration:.4f}s, Checks: {result['collision_checks']}, Cost: {result['cost']:.4f}")
        else:
            print(f"      [FAIL] Time: {duration:.4f}s, Checks: {result['collision_checks']}")
            
        stats["total_time"] += duration
        stats["collision_checks"] += result['collision_checks']

    # 6. Final Summary
    print("\n" + "="*50)
    print(f"BATCH TEST SUMMARY - {args.difficulty}")
    print("-" * 50)
    print(f"Total Tested:      {num_to_test}")
    print(f"Success Rate:      {stats['success']}/{num_to_test} ({stats['success']/num_to_test*100:.1f}%)")
    if stats['success'] > 0:
        print(f"Avg Success Time:  {stats['total_time']/num_to_test:.4f} s")
        print(f"Avg Path Length:   {np.mean(stats['path_lengths']):.4f}")
    print(f"Total Coll Checks: {stats['collision_checks']}")
    if stats['collision_checks'] > 0:
        avg_latency = (stats['total_time'] / stats['collision_checks']) * 1000
        print(f"Avg Check Latency: {avg_latency:.4f} ms (System-wide)")
    print("="*50)

    # Cleanup
    del ip, ol
    gc.collect()
    await asyncio.sleep(0.5)

def main():
    parser = argparse.ArgumentParser(description="Batch test BIT* algorithm on MPAccel hardware")
    parser.add_argument("--bit", type=str, default="ready_to_test/ps_mpa.bit", help="Path to bitstream")
    parser.add_argument("--difficulty", type=str, default="G1", choices=["G1", "G2", "G3", "G4", "G5"], help="Difficulty level")
    parser.add_argument("--num", type=int, default=10, help="Number of problems to test")
    parser.add_argument("--batch", type=int, default=100, help="BIT* batch size")
    parser.add_argument("--max-samples", type=int, default=2000, help="Max samples (T_max)")
    parser.add_argument("--timeout", type=int, default=30, help="Timeout per problem (seconds)")
    
    args = parser.parse_args()

    loop = asyncio.new_event_loop()
    asyncio.set_event_loop(loop)
    
    try:
        loop.run_until_complete(run_batch_test(args))
    except KeyboardInterrupt:
        print("\n[INFO] Interrupted by user")
    except Exception as e:
        print(f"[FATAL] Global error: {e}")
        import traceback
        traceback.print_exc()
    finally:
        loop.close()

if __name__ == "__main__":
    main()
