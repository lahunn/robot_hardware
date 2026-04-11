import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import os
import sys
import random
import numpy as np

# Add path for common utils and project root
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", ".."))
sys.path.append(PROJECT_ROOT)
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "common")))

from dem_config import configure_dem_via_port, generate_octree_data
from trace_generation.core.collision.geometric_collision_detection import Sphere, AABB, sphere_aabb

def float_to_q214(val):
    scaled = int(round(val * (1 << 14)))
    if scaled > 32767:
        scaled = 32767
    if scaled < -32768:
        scaled = -32768
    return scaled & 0xFFFF

def pack_cdu_task(cx, cy, cz, r2, task_width=64):
    """
    Layout from scopu_pkg.sv:
    cx(16) | cy(16) | cz(16) | radius_sq(16) -> 64 bits
    """
    res = 0
    res |= (float_to_q214(cx) & 0xFFFF) << 48
    res |= (float_to_q214(cy) & 0xFFFF) << 32
    res |= (float_to_q214(cz) & 0xFFFF) << 16
    res |= (float_to_q214(r2) & 0xFFFF) << 0
    return res

def unpack_cdu_result(val, result_width=49):
    """
    Layout from scopu_pkg.sv:
    collision(1) | cx(16) | cy(16) | cz(16)
    """
    collision = (val >> (result_width - 1)) & 1
    return collision

def bit_accurate_sphere_aabb(sphere_cx, sphere_cy, sphere_cz, sphere_r2, aabb_min, aabb_max):
    """
    Python implementation matching hardware intersection_unit.sv Q2.14 logic.
    """
    def clamp_dist(c, min_v, max_v):
        # Hardware: fp16_q214_t p = (c < min_v) ? min_v : (c > max_v) ? max_v : c;
        # return c - p;
        q_c = float_to_q214(c)
        q_min = float_to_q214(min_v)
        q_max = float_to_q214(max_v)
        
        if q_c < q_min: p = q_min
        elif q_c > q_max: p = q_max
        else: p = q_c
        return q_c - p

    dx = clamp_dist(sphere_cx, aabb_min[0], aabb_max[0])
    dy = clamp_dist(sphere_cy, aabb_min[1], aabb_max[1])
    dz = clamp_dist(sphere_cz, aabb_min[2], aabb_max[2])
    
    # 16x16 -> 32 bit signed
    dx2 = dx * dx
    dy2 = dy * dy
    dz2 = dz * dz
    dist_sq = dx2 + dy2 + dz2
    
    q_r2 = float_to_q214(sphere_r2)
    # Hardware: r2_ext = 34'($signed(s1_r2)) <<< 14;
    r2_ext = q_r2 << 14
    
    # SV: intersect_o = (dist_sq <= r2_ext)
    # Returns 0 for collision in our conventions? No, hardware returns 1 for intersect.
    # In cdu_core.sv: is_collision <= 1'b1 if alu_intersect.
    # So 1 means collision.
    return 1 if dist_sq <= r2_ext else 0

def golden_octree_check(cx, cy, cz, r2, octree_data, dem_large=True):
    """
    Simplified software octree traversal to act as golden model for CDU.
    Checks against voxels.
    """
    # For now, we use a simpler approach: check against original obstacles
    # but allow conservative results. 
    # A true golden model would traverse the same 'octree_data' array.
    pass

@cocotb.test()
async def test_cdu_cluster_direct(dut):
    """Test CDU Cluster with basic scenarios."""
    clock = Clock(dut.clk, 1, unit="ns")
    cocotb.start_soon(clock.start())

    num_cdus = len(dut.cdu_valid_i)
    task_width = len(dut.cdu_task_i) // num_cdus
    result_width = len(dut.result_data_o) // num_cdus
    dut._log.info(f"Detected: NUM_CDUS={num_cdus}, TASK_W={task_width}, RESULT_W={result_width}")

    # Reset
    dut.rst_n.value = 0
    dut.soft_rst_n_i.value = 0
    dut.cdu_valid_i.value = 0
    dut.cdu_task_i.value = 0
    dut.result_ready_i.value = 0
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1
    await RisingEdge(dut.clk)

    # Scenarios
    dem_large = (len(dut.cfg_addr_i) == 10)
    example_obstacles = [
        ((0.4, 0.4, -0.4), (0.1, 0.1, 0.1)),
        ((-0.45, -0.45, 0.45), (0.1, 0.1, 0.1))
    ]
    octree_data = [int(x, 16) for x in generate_octree_data(example_obstacles, dem_large=dem_large)]
    await configure_dem_via_port(dut, dut.clk, octree_data)

    tasks = [
        (0.4, 0.4, -0.4, 0.0025),  # Expected: Coll (Golden: 1)
        (0.0, 0.0, 0.0, 0.0025),   # Expected: Safe (Golden: 0)
        (-0.45, -0.45, 0.45, 0.0025), # Expected: Coll (Golden: 1)
        (0.8, 0.8, 0.8, 0.0025),   # Expected: Safe (Golden: 0)
    ]

    full_payload = 0
    valid_mask = 0
    for i, t in enumerate(tasks):
        if i < num_cdus:
            payload = pack_cdu_task(t[0], t[1], t[2], t[3], task_width)
            full_payload |= (payload << (i * task_width))
            valid_mask |= (1 << i)

    dut.cdu_task_i.value = full_payload
    dut.cdu_valid_i.value = valid_mask
    dut.result_ready_i.value = (1 << num_cdus) - 1
    await RisingEdge(dut.clk)
    dut.cdu_valid_i.value = 0

    results_received = [False] * min(len(tasks), num_cdus)
    final_collisions = [0] * len(results_received)

    for _ in range(2000):
        await RisingEdge(dut.clk)
        v_mask = dut.result_valid_o.value.to_unsigned()
        if v_mask == 0: continue
        res_data = dut.result_data_o.value.to_unsigned()
        for i in range(len(results_received)):
            if (v_mask >> i) & 1:
                if not results_received[i]:
                    core_val = (res_data >> (i * result_width)) & ((1 << result_width) - 1)
                    final_collisions[i] = unpack_cdu_result(core_val, result_width)
                    results_received[i] = True
        if all(results_received): break

    assert all(results_received), "Timeout waiting for results"
    for i in range(len(results_received)):
        expected = 1 if i % 2 == 0 else 0
        assert final_collisions[i] == expected, f"Core {i} result mismatch: got {final_collisions[i]}, expected {expected}"

    dut._log.info("Basic test passed. Starting randomized golden model comparison...")

@cocotb.test()
async def test_cdu_cluster_randomized(dut):
    """Test CDU Cluster with randomized problems and golden model comparison."""
    from trace_generation_board.utils.problem import ProblemManager
    
    clock = Clock(dut.clk, 1, unit="ns")
    cocotb.start_soon(clock.start())
    
    num_cdus = len(dut.cdu_valid_i)
    task_width = len(dut.cdu_task_i) // num_cdus
    result_width = len(dut.result_data_o) // num_cdus
    dem_large = (len(dut.cfg_addr_i) == 10)

    rng = random.Random(42)
    
    # Load a problem from the project
    prob_path = os.path.join(PROJECT_ROOT, "problems", "G1", "problems.pkl")
    if not os.path.exists(prob_path):
        dut._log.warning(f"Problem file not found at {prob_path}, skipping randomized test.")
        return

    pm = ProblemManager(prob_path)
    prob = pm.init_new_problem(0)
    obstacles = []
    for he, pos in prob["obstacles"]:
        obstacles.append(((float(pos[0]), float(pos[1]), float(pos[2])), (float(he[0]), float(he[1]), float(he[2]))))

    # Configure hardware
    octree_data = [int(x, 16) for x in generate_octree_data(obstacles, dem_large=dem_large)]
    await configure_dem_via_port(dut, dut.clk, octree_data)

    # Test N batches of tasks
    num_batches = 100
    for b in range(num_batches):
        test_tasks = []
        golden_results = []
        
        # Sample random tasks
        for _ in range(num_cdus):
            cx = rng.uniform(-0.8, 0.8)
            cy = rng.uniform(-0.8, 0.8)
            cz = rng.uniform(-0.8, 0.8)
            r2 = 0.0025 # Fixed radius for simplicity
            test_tasks.append((cx, cy, cz, r2))
            
            # Golden model: check against all AABBs
            is_coll = 0
            for center, he in obstacles:
                aabb_min = [center[i] - he[i] for i in range(3)]
                aabb_max = [center[i] + he[i] for i in range(3)]
                if bit_accurate_sphere_aabb(cx, cy, cz, r2, aabb_min, aabb_max):
                    is_coll = 1
                    break
            golden_results.append(is_coll)

        # Dispatch to HW
        full_payload = 0
        for i, t in enumerate(test_tasks):
            payload = pack_cdu_task(t[0], t[1], t[2], t[3], task_width)
            full_payload |= (payload << (i * task_width))
        
        dut.cdu_task_i.value = full_payload
        dut.cdu_valid_i.value = (1 << num_cdus) - 1
        await RisingEdge(dut.clk)
        dut.cdu_valid_i.value = 0

        # Collect results
        hw_results = [0] * num_cdus
        received = [False] * num_cdus
        for _ in range(2000):
            await RisingEdge(dut.clk)
            v_mask = dut.result_valid_o.value.to_unsigned()
            if v_mask == 0: continue
            res_data = dut.result_data_o.value.to_unsigned()
            for i in range(num_cdus):
                if (v_mask >> i) & 1:
                    hw_results[i] = unpack_cdu_result((res_data >> (i * result_width)) & ((1 << result_width) - 1), result_width)
                    received[i] = True
            if all(received): break
        
        # Compare
        for i in range(num_cdus):
            # CDU is conservative due to voxelization. 
            # HW=Free (0) while Golden=Collide (1) is a CRITICAL FAILURE.
            # HW=Collide (1) while Golden=Free (0) is acceptable (voxelization artifact).
            if hw_results[i] == 0 and golden_results[i] == 1:
                dut._log.error(f"Batch {b} Core {i}: UNSAFE MISMATCH! HW says Free, Golden says Collide.")
                dut._log.error(f"Task: {test_tasks[i]}")
                assert False, "Unsafe mismatch detected"
            elif hw_results[i] == 1 and golden_results[i] == 0:
                dut._log.info(f"Batch {b} Core {i}: Conservative mismatch (HW Collide, Golden Free). Normal for Octree.")
            else:
                pass # Match

    dut._log.info("Randomized golden model comparison passed!")
