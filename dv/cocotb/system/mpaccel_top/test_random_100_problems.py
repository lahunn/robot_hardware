import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
from cocotbext.axi import AxiBus, AxiMaster
import numpy as np
import os
import sys
import logging
import pickle
import time

# Setup paths to import project root modules
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../"))
sys.path.append(PROJECT_ROOT)

from trace_generation_board.core.collision.mpaccel.driver import MPAccelDriver
from trace_generation_board.core.collision.mpaccel.hal_sim import CocotbHALAdapter
from trace_generation_board.algorithm_evaluation.algorithm.bit_star import BITStar
from trace_generation_board.algorithm_evaluation.environment.mpaccel_env import MPAccelEnv
from trace_generation.core.robot.modular_env import ModularEnv
from trace_generation.utils.planning_utils import uniform_sample, distance

@cocotb.test()
async def test_random_100_problems(dut):
    """
    Generate 100 random problems and solve them using BITStar running on top of RTL Hardware Accelerator.
    Collision detection is handled by the DUT (S-COPU Hardware).
    """
    # 1. Setup Clock & Reset
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    dut.rst_n.value = 0
    await Timer(100, unit="ns")
    dut.rst_n.value = 1

    # 2. Initialize HAL and Driver (Communicates with DUT via AXI)
    axi_master = AxiMaster(
        AxiBus.from_prefix(dut, "s_axi"), dut.clk, dut.rst_n, reset_active_level=False
    )
    
    # Silence the verbose AXI loggers
    logging.getLogger("cocotb.mpaccel_top.s_axi").setLevel(logging.WARNING)
    
    hal = CocotbHALAdapter(axi_master, dut=dut)
    driver = MPAccelDriver(hal)
    robot_config = MPAccelDriver.get_default_iiwa_config()

    # 3. Soft Env Helper (Used ONLY for generating random obstacles/start/goal)
    soft_env = ModularEnv("iiwa", collision_model_type="sphere", GUI=False)
    
    results = []
    success_count = 0
    num_eval = 100
    
    dut._log.info(f"[EVAL-HW] Starting Hardware-Accelerated Evaluation: {num_eval} random problems.")
    dut._log.info(f"[EVAL-HW] Pruning: Standard BIT* (g_score based)")

    while success_count < num_eval:
        # 4. Generate Random Problem Scenario
        # Note: We use the software env to ensure we generate a problem that's theoretically solvable
        soft_env.generate_random_obstacles(
            num_obstacles=8,
            workspace_range=(-0.7, 0.7),
            voxel_size_range=(0.12, 0.18),
            safe_zone_center=(0.0, 0.0, 0.0),
            safe_zone_radius=0.4
        )
        obstacles = soft_env.obstacle_manager.obstacles 
        
        # Sample start and goal
        start = uniform_sample(soft_env.robot_env.lower_bounds, soft_env.robot_env.upper_bounds, soft_env.config_dim)
        goal = uniform_sample(soft_env.robot_env.lower_bounds, soft_env.robot_env.upper_bounds, soft_env.config_dim)
        
        # Fast software pre-check to filter out invalid problems early
        if not soft_env._state_fp(start) or not soft_env._state_fp(goal) or distance(start, goal) < 0.6:
            continue
            
        # 5. Setup Hardware Environment
        # Convert obstacle format to what MPAccelEnv expects: [(pos_arr, he_arr), ...]
        hw_obstacles = [(np.array(pos), np.array(he)) for he, pos in obstacles]
        hw_env = MPAccelEnv(driver, robot_config, hw_obstacles, bound=soft_env.bound)
        
        # CRITICAL: This sends the obstacle map to the DUT via AXI
        await hw_env.init_hardware()
        hw_env.set_problem(np.array(start), np.array(goal))

        # 6. Run BITStar on Hardware
        # We use a batch size of 200 to match the CDU cluster parallelism (4 cores * 12 tasks)
        planner = BITStar(hw_env, batch_size=200, T=2000)
        
        dut._log.info(f"[EVAL-HW] Prob {success_count+1}/{num_eval} | Solving in RTL Simulation...")
        start_eval_time = time.time()
        
        # pathLengthLimit=1.2 means we stop if we find a path within 120% of min cost
        # refine_time_budget is high to allow simulation to proceed
        res = await planner.plan(pathLengthLimit=1.2, refine_time_budget=20, time_budget=300)
        
        if res["success"]:
            success_count += 1
            eval_data = {
                "problem_id": success_count,
                "sim_cost": float(res["cost"]),
                "collision_checks": int(res["collision_checks"]),
                "wall_time": time.time() - start_eval_time
            }
            results.append(eval_data)
            dut._log.info(f"  ✓ SUCCESS! Cost: {res['cost']:.4f}, Checks: {res['collision_checks']}")
            
            # Periodic save
            if success_count % 5 == 0:
                with open("hw_random_eval_partial.pkl", "wb") as f:
                    pickle.dump(results, f)
        else:
            dut._log.info(f"  ✗ FAILED to find path in RTL within limits.")

    # 7. Final Results Save
    output_path = "hw_random_eval_results.pkl"
    with open(output_path, "wb") as f:
        pickle.dump(results, f)
    
    dut._log.info(f"\n[DONE] Hardware Evaluation Finished. Final results: {output_path}")
    soft_env.close()
