#!/usr/bin/env python3
import argparse
import asyncio
import sys
import time
import numpy as np
import gc
import os
import pickle
import csv
from pathlib import Path

# Add project root to sys.path
REPO_ROOT = Path(__file__).resolve().parents[1]
sys.path.append(str(REPO_ROOT))

from trace_generation_board.core.collision.mpaccel.driver import MPAccelDriver
from trace_generation_board.core.collision.mpaccel.hal_pynq import PynqHALAdapter
from trace_generation_board.algorithm_evaluation.algorithm.bit_star import BITStar
from trace_generation_board.algorithm_evaluation.environment.mpaccel_env import MPAccelEnv
from trace_generation_board.utils.problem import ProblemManager

def sort_csv_by_cycles(csv_file_path):
    """
    Post-processes the CSV file to sort all entries by cycle count (ascending).
    """
    if not os.path.exists(csv_file_path):
        print(f"[WARNING] Cannot sort: {csv_file_path} does not exist.")
        return

    with open(csv_file_path, 'r', newline='') as f:
        reader = list(csv.DictReader(f))
    
    if not reader:
        return

    # Sort by cycles (ascending). We treat cycles as integers.
    # SKIPPED problems with 0 cycles will appear at the top.
    sorted_data = sorted(reader, key=lambda x: int(x['cycles']))

    with open(csv_file_path, 'w', newline='') as f:
        writer = csv.DictWriter(f, fieldnames=reader[0].keys())
        writer.writeheader()
        writer.writerows(sorted_data)
    
    print(f"[INFO] Results post-processed: Sorted by cycle count in {csv_file_path}")

async def run_single_problem(idx, pm, driver, robot_config, args):
    """
    Handles the execution of a single planning problem.
    """
    # Load problem data
    prob_data = pm.init_new_problem(idx)
    # ProblemManager returns (halfExtents, position)
    # MPAccelEnv expects (center, halfExtents)
    obstacles = [(np.array(pos), np.array(he)) for he, pos in prob_data['obstacles']]
    start = np.array(prob_data['start'])
    goal = np.array(prob_data['goal'])
    
    # 1. Initialize Environment for this problem
    env = MPAccelEnv(driver, robot_config, obstacles)
    await env.init_hardware()
    env.set_problem(start, goal)
    
    # 2. Pre-check start and goal validity
    # This prevents the planner from wasting time on impossible problems
    start_free, _, _ = await env._state_fp_probe(start)
    goal_free, _, _ = await env._state_fp_probe(goal)
    
    if not start_free or not goal_free:
        print(f"      [SKIP] Problem {idx+1}: Start or Goal is in collision!")
        return "SKIPPED", 0, 0.0
    
    # 3. Setup Planner
    planner = BITStar(env, batch_size=args.batch, T=args.max_samples)
    
    # 4. Clear hardware cycle counter before planning
    await driver.clear_cycle_counter()
    
    # 5. Run Planning
    # Note: We align time_budget and refine_time_budget for consistent behavior
    t_start = time.perf_counter()
    try:
        result = await planner.plan(
            pathLengthLimit=2.5, 
            dump_log=False, 
            time_budget=args.timeout,
            refine_time_budget=args.timeout
        )
    except Exception as e:
        print(f"      [ERROR] Planner crashed on problem {idx+1}: {e}")
        return None, 0, 0.0
    t_end = time.perf_counter()
    
    duration = t_end - t_start
    hw_cycles = driver.total_hw_cycles
    return result, hw_cycles, duration

async def run_batch_test(args):
    from pynq import Overlay
    import csv
    
    # 1. Load Bitstream
    print(f"[INFO] Loading overlay: {args.bit}")
    ol = Overlay(args.bit)
    ip = getattr(ol, 'mpaccel_top_0')
    
    # 2. Setup HAL and Driver
    hal = PynqHALAdapter(ip, use_interrupt=False) # Polling for speed
    driver = MPAccelDriver(hal)
    
    csv_file_path = Path(__file__).resolve().parent / "hardware_record.csv"
    robot_config = MPAccelDriver.get_default_iiwa_config()
    
    difficulties = ["G1", "G2", "G3", "G4", "G5"]
    if args.difficulty != "all":
        difficulties = [args.difficulty]

    print(f"[INFO] Results will be saved to: {csv_file_path}")
    with open(csv_file_path, 'w', newline='') as csvfile:
        fieldnames = ['difficulty', 'problem', 'cycles', 'time', 'total_checks', 'status', 'cost']
        writer = csv.DictWriter(csvfile, fieldnames=fieldnames)
        writer.writeheader()

        for diff in difficulties:
            problem_file = REPO_ROOT / "problems" / diff / "problems.pkl"
            if not problem_file.exists():
                print(f"[WARNING] Problem file not found: {problem_file}")
                continue
                
            print(f"\n[INFO] Loading problems from: {problem_file}")
            pm = ProblemManager(str(problem_file))
            
            target_success = args.num
            current_problem_idx = 0
            print(f"[INFO] Starting batch test for {diff}: Target {target_success} successful plans.")

            stats = {
                "success": 0,
                "total_cycles": 0,
                "total_time": 0.0,
                "collision_checks": 0,
                "path_lengths": [],
                "skipped": 0,
                "tested": 0
            }

            while stats["success"] < target_success and current_problem_idx < len(pm.problems):
                print(f"\n[TEST] Problem Index {current_problem_idx} (Total Tested: {stats['tested']}, Successes: {stats['success']}/{target_success})")
                
                result, cycles, duration = await run_single_problem(current_problem_idx, pm, driver, robot_config, args)
                
                if result == "SKIPPED":
                    stats["skipped"] += 1
                    status = "SKIPPED"
                    checks = 0
                    cost = 0.0
                elif result is None:
                    status = "ERROR"
                    checks = 0
                    cost = 0.0
                else:
                    stats["tested"] += 1
                    status = "SUCCESS" if result['success'] else "FAILED"
                    checks = result['collision_checks']
                    cost = result.get('cost', 0.0)

                    # Update Stats
                    if result['success']:
                        stats["success"] += 1
                        stats["path_lengths"].append(cost)
                        print(f"      [PASS] Time: {duration:.4f}s, Cycles: {cycles}, Checks: {checks}, Cost: {cost:.4f}")
                    else:
                        print(f"      [FAIL] Time: {duration:.4f}s, Cycles: {cycles}, Checks: {checks}")
                        
                    stats["total_cycles"] += cycles
                    stats["total_time"] += duration
                    stats["collision_checks"] += checks

                writer.writerow({
                    'difficulty': diff,
                    'problem': f"{diff}-{current_problem_idx}",
                    'cycles': cycles,
                    'time': f"{duration:.6f}",
                    'total_checks': checks,
                    'status': status,
                    'cost': f"{cost:.4f}" if status == "SUCCESS" else ""
                })
                csvfile.flush()
                
                current_problem_idx += 1

            # Final Summary per difficulty
            print("\n" + "="*50)
            print(f"BATCH TEST SUMMARY - {diff}")
            print("-" * 50)
            print(f"Total Attempted (Indices): {current_problem_idx}")
            print(f"Skipped (Invalid):         {stats['skipped']}")
            print(f"Valid Problems Tested:     {stats['tested']}")
            print(f"Successes:                 {stats['success']}/{target_success} (Target reached: {'Yes' if stats['success']>=target_success else 'No'})")
            if stats['success'] > 0:
                print(f"Avg Success Time:          {stats['total_time']/stats['success']:.4f} s")
                print(f"Avg Success Cycles:        {stats['total_cycles']/stats['success']:.0f}")
                print(f"Avg Path Length:           {np.mean(stats['path_lengths']):.4f}")
            print(f"Total Coll Checks:         {stats['collision_checks']}")
            if stats['collision_checks'] > 0:
                avg_cycle_per_check = stats["total_cycles"] / stats["collision_checks"]
                print(f"Avg Cycles/Check:          {avg_cycle_per_check:.2f}")
            print("="*50)

    # 7. Post-process CSV: Sort by cycles
    sort_csv_by_cycles(csv_file_path)

    # Cleanup
    del ip, ol
    gc.collect()
    await asyncio.sleep(0.5)

def main():
    parser = argparse.ArgumentParser(description="Batch test BIT* algorithm on MPAccel hardware")
    parser.add_argument("--bit", type=str, default="ready_to_test/ps_mpa.bit", help="Path to bitstream")
    parser.add_argument("--difficulty", type=str, default="all", choices=["all", "G1", "G2", "G3", "G4", "G5"], help="Difficulty level")
    parser.add_argument("--num", type=int, default=10, help="Target number of successful problems per difficulty")
    parser.add_argument("--batch", type=int, default=16, help="BIT* batch size")
    parser.add_argument("--max-samples", type=int, default=1000, help="Max samples (T_max)")
    parser.add_argument("--timeout", type=int, default=200, help="Timeout per problem (seconds)")

    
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
