#!/usr/bin/env python3
import sys
import os
import numpy as np
from pathlib import Path

# Add paths to imports
REPO_ROOT = Path(__file__).resolve().parents[1]
sys.path.append(str(REPO_ROOT))

from trace_generation_board.core.collision.mpaccel.config import (
    generate_octree_data, pack_sas_motion_config, pack_llut_entry, pack_link_params, pack_sphere_geom
)
from trace_generation_board.core.collision.mpaccel.driver import MPAccelDriver
from trace_generation_board.utils.problem import ProblemManager

def generate_header(output_path):
    print(f"[INFO] Exporting test data (G1-G5) to {output_path}...")
    
    difficulties = ["G1", "G2", "G3", "G4", "G5"]
    robot_config = MPAccelDriver.get_default_iiwa_config()
    links = robot_config.get("links", [])
    
    with open(output_path, 'w') as f:
        f.write("#ifndef TEST_DATA_H\n#define TEST_DATA_H\n\n")
        f.write("#include <stdint.h>\n\n")
        
        # 1. Export Robot Config (Common for all problems)
        f.write("// --- Robot Configuration (IIWA) ---\n")
        
        # LLUT
        llut_words = []
        urdf_words = []
        geom_words = []
        current_geom_row = 0
        
        for i, link in enumerate(links[:8]):
            spheres = link.get("spheres", [])
            cnt = len(spheres)
            llut_words.append(pack_llut_entry(cnt, current_geom_row))
            
            w0, w1 = pack_link_params(
                rot_id=link.get("rot_id", 0),
                tx=link["t"][0], ty=link["t"][1], tz=link["t"][2],
                active=link.get("active", True),
                is_last=(i == len(links)-1),
                axis_type=link.get("axis_type", 3),
                joint_idx=link.get("joint_idx", 0),
                invert_axis=bool(link.get("invert_axis", 0))
            )
            urdf_words.extend([w0, w1])
            
            for si, s in enumerate(spheres[:32]):
                sw0, sw1 = pack_sphere_geom(s[0], s[1], s[2], s[3])
                geom_words.extend([sw0, sw1])
                # Note: This is a simplification, real SGU uses 32-byte rows
            
            current_geom_row += (cnt + 3) // 4

        f.write("const uint32_t TEST_ROBOT_LLUT[] = {\n")
        for val in llut_words: f.write(f"    0x{val:08x},\n")
        f.write("};\n\n")

        f.write("const uint32_t TEST_ROBOT_URDF[] = {\n")
        for val in urdf_words: f.write(f"    0x{val:08x},\n")
        f.write("};\n\n")

        for diff in difficulties:
            # 1. Load the problem set
            problem_file = REPO_ROOT / "problems" / diff / "problems.pkl"
            if not problem_file.exists():
                print(f"[WARNING] Problem file not found: {problem_file}")
                continue
                
            pm = ProblemManager(str(problem_file))
            num_problems = len(pm.problems)
            
            f.write(f"// --- Difficulty {diff} ---\n")
            f.write(f"const uint32_t TEST_PROBLEM_COUNT_{diff} = {num_problems};\n\n")

            # Export Start/Goal as before
            f.write(f"const float TEST_STARTS_{diff}[][7] = {{\n")
            for i in range(num_problems):
                p = pm.init_new_problem(i); f.write("    {" + ", ".join([f"{v:.6f}f" for v in p['start']]) + "},\n")
            f.write("};\n\n")

            f.write(f"const float TEST_GOALS_{diff}[][7] = {{\n")
            for i in range(num_problems):
                p = pm.init_new_problem(i); f.write("    {" + ", ".join([f"{v:.6f}f" for v in p['goal']]) + "},\n")
            f.write("};\n\n")

            # NEW: Export Obstacles for each problem
            # We first export a flat array of all obstacles, then an array of pointers/indices
            all_obs_for_diff = []
            obs_counts = []
            for i in range(num_problems):
                prob = pm.init_new_problem(i)
                # obstacles in prob: list of (halfExtents, position)
                obs_list = prob['obstacles']
                obs_counts.append(len(obs_list))
                for he, pos in obs_list:
                    # obstacle_t: float center[3], half_ext[3]
                    all_obs_for_diff.append(list(pos) + list(he))

            f.write(f"const float TEST_OBSTACLE_POOL_{diff}[][6] = {{\n")
            for obs in all_obs_for_diff:
                f.write("    {" + ", ".join([f"{v:.6f}f" for v in obs]) + "},\n")
            f.write("};\n\n")

            f.write(f"const uint32_t TEST_OBSTACLE_COUNTS_{diff}[] = {{\n")
            f.write("    " + ", ".join([str(c) for c in obs_counts]) + "\n")
            f.write("};\n\n")
            
            # Helper to find where each problem's obstacles start in the pool
            offsets = [0]
            for c in obs_counts[:-1]: offsets.append(offsets[-1] + c)
            f.write(f"const uint32_t TEST_OBSTACLE_OFFSETS_{diff}[] = {{\n")
            f.write("    " + ", ".join([str(o) for o in offsets]) + "\n")
            f.write("};\n\n")
            
        f.write("#endif // TEST_DATA_H\n")
    
    print("[SUCCESS] Multi-difficulty data exported.")

if __name__ == "__main__":
    vitis_src = REPO_ROOT / "vitis" / "src"
    vitis_src.mkdir(parents=True, exist_ok=True)
    generate_header(vitis_src / "test_data.h")