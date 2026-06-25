#!/usr/bin/env python3
import sys
import os
import numpy as np
import ctypes
from pathlib import Path

# Add paths to imports
REPO_ROOT = Path(__file__).resolve().parents[1]
sys.path.append(str(REPO_ROOT))

from trace_generation_board.core.collision.mpaccel.config import generate_octree_data
from trace_generation_board.utils.problem import ProblemManager

# --- Ctypes Setup ---
class Obstacle(ctypes.Structure):
    _fields_ = [
        ("center", ctypes.c_float * 3),
        ("half_ext", ctypes.c_float * 3)
    ]

lib_path = str(REPO_ROOT / "vitis" / "src" / "liboctree.so")
octree_lib = ctypes.CDLL(lib_path)
octree_lib.generate_octree.argtypes = [ctypes.POINTER(Obstacle), ctypes.c_uint32, ctypes.POINTER(ctypes.c_uint32)]
octree_lib.generate_octree.restype = ctypes.c_uint32

def main():
    print("--- Octree Generator Comparison (G1-0) ---")
    
    # 1. Load Problem
    problem_file = REPO_ROOT / "problems" / "G1" / "problems.pkl"
    pm = ProblemManager(str(problem_file))
    prob_data = pm.init_new_problem(0)
    obstacles = [(np.array(pos), np.array(he)) for he, pos in prob_data['obstacles']]
    
    print(f"[INFO] Loaded {len(obstacles)} obstacles.")

    # 2. Run Python Generator
    py_octree = generate_octree_data(obstacles)
    py_size = len(py_octree)
    print(f"[PYTHON] Generated {py_size} nodes.")

    # 3. Prepare data for C Generator
    c_obstacles = (Obstacle * len(obstacles))()
    for i, (center, half_ext) in enumerate(obstacles):
        c_obstacles[i].center[:] = center.tolist()
        c_obstacles[i].half_ext[:] = half_ext.tolist()
        
    output_mem = (ctypes.c_uint32 * 2048)()
    
    # 4. Run C Generator
    c_size = octree_lib.generate_octree(c_obstacles, len(obstacles), output_mem)
    c_octree = [output_mem[i] for i in range(c_size)]
    print(f"[C]      Generated {c_size} nodes.")

    # 5. Compare
    print("\n--- Analysis ---")
    if py_size == c_size:
        print("Size matches exactly.")
        diff_count = sum(1 for i in range(py_size) if py_octree[i] != c_octree[i])
        if diff_count == 0:
            print("[RESULT] Data is 100% IDENTICAL.")
        else:
            print(f"[RESULT] Data differs in {diff_count} nodes ({(diff_count/py_size)*100:.2f}% disparity).")
    else:
        print("Size mismatch!")
        print(f"Size difference: {abs(py_size - c_size)} nodes.")
        
        # Compare overlapping parts
        min_size = min(py_size, c_size)
        diff_count = sum(1 for i in range(min_size) if py_octree[i] != c_octree[i])
        print(f"In the first {min_size} nodes, {diff_count} nodes are different.")
        
        # Breakdown the differences
        py_full = sum(1 for v in py_octree if (v >> 10) == 0xFFFF) # Heuristic for fully blocked
        c_full = sum(1 for v in c_octree if (v >> 10) == 0xFFFF)
        print(f"[STAT] Nodes marking entirely FULL octants: Python={py_full}, C={c_full}")

if __name__ == "__main__":
    main()
