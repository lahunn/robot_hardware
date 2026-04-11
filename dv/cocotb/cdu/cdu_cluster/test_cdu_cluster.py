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

from dem_config import (
    configure_dem_via_port, 
    generate_octree_data, 
    GRID_RES, 
    MAX_LEVEL, 
    coord_to_idx_min, 
    coord_to_idx_max
)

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
        q_c = float_to_q214(c)
        q_min = float_to_q214(min_v)
        q_max = float_to_q214(max_v)
        
        # Sign extension and clamping logic matching SV
        qc_s = q_c if q_c < 0x8000 else q_c - 0x10000
        qmin_s = q_min if q_min < 0x8000 else q_min - 0x10000
        qmax_s = q_max if q_max < 0x8000 else q_max - 0x10000

        if qc_s < qmin_s: p = qmin_s
        elif qc_s > qmax_s: p = qmax_s
        else: p = qc_s
        return qc_s - p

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
    # Matching SV: result_intersect = (dist_sq <= r2_ext)
    r2_ext = (q_r2 if q_r2 < 0x8000 else q_r2 - 0x10000) << 14
    
    return 1 if dist_sq <= r2_ext else 0

def get_occupied_node_aabbs(obstacles):
    """
    Extracts all AABBs of nodes marked as 'Full' (Status 2) in the octree.
    Matches the logic in dem_config.py generate_octree_data.
    """
    grid = np.zeros((GRID_RES, GRID_RES, GRID_RES), dtype=bool)
    for center, half_ext in obstacles:
        x_min, x_max = center[0] - half_ext[0], center[0] + half_ext[0]
        y_min, y_max = center[1] - half_ext[1], center[1] + half_ext[1]
        z_min, z_max = center[2] - half_ext[2], center[2] + half_ext[2]
        ix_min, ix_max = coord_to_idx_min(x_min), coord_to_idx_max(x_max)
        iy_min, iy_max = coord_to_idx_min(y_min), coord_to_idx_max(y_max)
        iz_min, iz_max = coord_to_idx_min(z_min), coord_to_idx_max(z_max)
        grid[ix_min : ix_max + 1, iy_min : iy_max + 1, iz_min : iz_max + 1] = True

    occupied_aabbs = []
    # (xr, yr, zr, level)
    queue = [((-1.0, 1.0), (-1.0, 1.0), (-1.0, 1.0), 0)]
    
    idx = 0
    while idx < len(queue):
        xr, yr, zr, level = queue[idx]
        idx += 1
        
        mid_x = (xr[0] + xr[1]) / 2.0
        mid_y = (yr[0] + yr[1]) / 2.0
        mid_z = (zr[0] + zr[1]) / 2.0
        x_slices = [(xr[0], mid_x), (mid_x, xr[1])]
        y_slices = [(yr[0], mid_y), (mid_y, yr[1])]
        z_slices = [(zr[0], mid_z), (mid_z, zr[1])]

        # Calculate grid indices for current node
        g_x0 = int(round((xr[0] + 1.0) / 2.0 * GRID_RES))
        g_x1 = int(round((xr[1] + 1.0) / 2.0 * GRID_RES))
        g_y0 = int(round((yr[0] + 1.0) / 2.0 * GRID_RES))
        g_y1 = int(round((yr[1] + 1.0) / 2.0 * GRID_RES))
        g_z0 = int(round((zr[0] + 1.0) / 2.0 * GRID_RES))
        g_z1 = int(round((zr[1] + 1.0) / 2.0 * GRID_RES))

        for k in range(8):
            xi, yi, zi = k & 1, (k >> 1) & 1, (k >> 2) & 1
            sub_xr, sub_yr, sub_zr = x_slices[xi], y_slices[yi], z_slices[zi]
            
            # Map to grid slices
            gx_m = (g_x0 + g_x1) // 2
            gy_m = (g_y0 + g_y1) // 2
            gz_m = (g_z0 + g_z1) // 2
            
            gs_x = (g_x0, gx_m) if xi == 0 else (gx_m, g_x1)
            gs_y = (g_y0, gy_m) if yi == 0 else (gy_m, g_y1)
            gs_z = (g_z0, gz_m) if zi == 0 else (gz_m, g_z1)
            
            block = grid[gs_x[0]:gs_x[1], gs_y[0]:gs_y[1], gs_z[0]:gs_z[1]]
            
            if not np.any(block):
                continue
            elif np.all(block) or level + 1 == MAX_LEVEL:
                # Status 2: Full node
                c = ((sub_xr[0] + sub_xr[1]) / 2.0, (sub_yr[0] + sub_yr[1]) / 2.0, (sub_zr[0] + sub_zr[1]) / 2.0)
                h = ((sub_xr[1] - sub_xr[0]) / 2.0, (sub_yr[1] - sub_yr[0]) / 2.0, (sub_zr[1] - sub_zr[0]) / 2.0)
                occupied_aabbs.append((c, h))
            else:
                # Status 1: Partial node
                queue.append((sub_xr, sub_yr, sub_zr, level + 1))
                
    return occupied_aabbs

@cocotb.test()
async def test_cdu_cluster_rigorous_randomized(dut):
    """Test CDU Cluster with randomized tasks and rigorous voxel-based golden model comparison."""
    from trace_generation_board.utils.problem import ProblemManager
    
    clock = Clock(dut.clk, 1, unit="ns")
    cocotb.start_soon(clock.start())
    
    num_cdus = len(dut.cdu_valid_i)
    task_width = len(dut.cdu_task_i) // num_cdus
    result_width = len(dut.result_data_o) // num_cdus
    
    # 1. Setup Environment
    prob_path = os.path.join(PROJECT_ROOT, "problems", "G1", "problems.pkl")
    pm = ProblemManager(prob_path)
    prob = pm.init_new_problem(0)
    obstacles = [((float(p[0]), float(p[1]), float(p[2])), (float(h[0]), float(h[1]), float(h[2]))) 
                for h, p in prob["obstacles"]]

    # Generate Voxelized Golden Model (Truth)
    voxel_obstacles = get_occupied_node_aabbs(obstacles)
    dut._log.info(f"Voxelization complete: {len(voxel_obstacles)} occupied nodes found.")

    # Reset and Configure HW
    dut.rst_n.value = 0
    dut.soft_rst_n_i.value = 0
    dut.cdu_valid_i.value = 0
    await Timer(5, units="ns")
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1
    
    octree_data = [int(x, 16) for x in generate_octree_data(obstacles)]
    await configure_dem_via_port(dut, dut.clk, octree_data)

    # 2. Test Loop
    rng = random.Random(1234)
    num_batches = 50
    for b in range(num_batches):
        test_tasks = []
        golden_results = []
        
        for _ in range(num_cdus):
            cx = rng.uniform(-0.9, 0.9)
            cy = rng.uniform(-0.9, 0.9)
            cz = rng.uniform(-0.9, 0.9)
            r2 = 0.0025
            test_tasks.append((cx, cy, cz, r2))
            
            # Rigorous Golden Check against Voxelized AABBs
            is_coll = 0
            for v_center, v_he in voxel_obstacles:
                v_min = [v_center[i] - v_he[i] for i in range(3)]
                v_max = [v_center[i] + v_he[i] for i in range(3)]
                if bit_accurate_sphere_aabb(cx, cy, cz, r2, v_min, v_max):
                    is_coll = 1
                    break
            golden_results.append(is_coll)

        # Dispatch
        full_payload = 0
        for i, t in enumerate(test_tasks):
            payload = pack_cdu_task(t[0], t[1], t[2], t[3], task_width)
            full_payload |= (payload << (i * task_width))
        
        dut.cdu_task_i.value = full_payload
        dut.cdu_valid_i.value = (1 << num_cdus) - 1
        dut.result_ready_i.value = (1 << num_cdus) - 1
        await RisingEdge(dut.clk)
        dut.cdu_valid_i.value = 0

        # Collect and Compare
        hw_results = [0] * num_cdus
        received = [False] * num_cdus
        for _ in range(1000):
            await RisingEdge(dut.clk)
            v_mask = dut.result_valid_o.value.to_unsigned()
            if v_mask == 0: continue
            res_data = dut.result_data_o.value.to_unsigned()
            for i in range(num_cdus):
                if (v_mask >> i) & 1:
                    hw_results[i] = unpack_cdu_result((res_data >> (i * result_width)) & ((1 << result_width) - 1), result_width)
                    received[i] = True
            if all(received): break
        
        assert all(received), f"Batch {b} timeout"
        
        for i in range(num_cdus):
            if hw_results[i] != golden_results[i]:
                dut._log.error(f"BIT MISMATCH! Batch {b} Core {i}")
                dut._log.error(f"Task: {test_tasks[i]}")
                dut._log.error(f"HW: {hw_results[i]}, Golden: {golden_results[i]}")
                assert False, "Bit-equivalent mismatch detected"

    dut._log.info("Rigorous randomized test passed with 100% bit-equivalence!")
