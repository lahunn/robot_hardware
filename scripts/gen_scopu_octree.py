import numpy as np
import math
import sys
import os
import random

# S-COPU Parameters (matching scopu_pkg.sv)
WORLD_SIZE = 2.0
MAX_LEVEL = 6
GRID_RES = 2**MAX_LEVEL  # 64
VOXEL_SIZE = WORLD_SIZE / GRID_RES


def coord_to_idx_min(val):
    """Map [-1.0, 1.0] to grid indices (floor)"""
    idx = math.floor((val + 1.0) / WORLD_SIZE * GRID_RES)
    return np.clip(idx, 0, GRID_RES - 1)


def coord_to_idx_max(val):
    """Map [-1.0, 1.0] to grid indices (ceil)"""
    idx = math.ceil((val + 1.0) / WORLD_SIZE * GRID_RES) - 1
    return np.clip(idx, 0, GRID_RES - 1)


def get_occupied_voxels(obstacles):
    """
    Returns a list of AABBs for all occupied voxels at the finest resolution.
    Raw grid without dilation to keep it deterministic.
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

    voxels = []
    for ix in range(GRID_RES):
        for iy in range(GRID_RES):
            for iz in range(GRID_RES):
                if grid[ix, iy, iz]:
                    min_x = (ix / GRID_RES) * WORLD_SIZE - 1.0
                    min_y = (iy / GRID_RES) * WORLD_SIZE - 1.0
                    min_z = (iz / GRID_RES) * WORLD_SIZE - 1.0
                    voxels.append(
                        (
                            (min_x, min_y, min_z),
                            (
                                min_x + VOXEL_SIZE,
                                min_y + VOXEL_SIZE,
                                min_z + VOXEL_SIZE,
                            ),
                        )
                    )
    return voxels


def generate_octree(obstacles):
    """
    Builds the tree and returns the hex image.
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

    queue = [((0, GRID_RES), (0, GRID_RES), (0, GRID_RES), 0)]
    addr_ptr = 1
    mem_image = []
    idx = 0
    while idx < len(queue):
        xr, yr, zr, level = queue[idx]
        idx += 1
        child_status = 0
        children_to_add = []
        mid_x, mid_y, mid_z = (
            (xr[0] + xr[1]) // 2,
            (yr[0] + yr[1]) // 2,
            (zr[0] + zr[1]) // 2,
        )
        x_slices = [(xr[0], mid_x), (mid_x, xr[1])]
        y_slices = [(yr[0], mid_y), (mid_y, yr[1])]
        z_slices = [(zr[0], mid_z), (mid_z, zr[1])]

        for k in range(8):
            xi, yi, zi = k & 1, (k >> 1) & 1, (k >> 2) & 1
            sub_xr, sub_yr, sub_zr = x_slices[xi], y_slices[yi], z_slices[zi]
            block = grid[
                sub_xr[0] : sub_xr[1], sub_yr[0] : sub_yr[1], sub_zr[0] : sub_zr[1]
            ]
            status = 0
            if not np.any(block):
                status = 0
            elif np.all(block) or level + 1 == MAX_LEVEL:
                status = 2
            else:
                status = 1
                children_to_add.append((sub_xr, sub_yr, sub_zr, level + 1))
            child_status |= status << (k * 2)

        base_idx = addr_ptr if children_to_add else 0
        addr_ptr += len(children_to_add)
        queue.extend(children_to_add)
        # Updated to 32-bit alignment: [31:16] status, [15:10] pad, [9:0] idx
        mem_image.append(f"{(child_status << 16) | (base_idx & 0x3FF):08X}")
    return mem_image


def generate_random_obstacles(n, center_range=0.8, size_min=0.02, size_max=0.2):
    """Generate `n` random AABB obstacles as (center, half_ext) pairs.

    - `center_range` constrains centers to [-center_range, center_range]
    - `size_min`/`size_max` are the half-extent bounds
    """
    obs = []
    for _ in range(n):
        center = (
            random.uniform(-center_range, center_range),
            random.uniform(-center_range, center_range),
            random.uniform(-center_range, center_range),
        )
        half_ext = (
            random.uniform(size_min, size_max),
            random.uniform(size_min, size_max),
            random.uniform(size_min, size_max),
        )
        obs.append((center, half_ext))
    return obs


if __name__ == "__main__":
    # Configuration (replace argparse)
    MIN_OBSTACLES = 5
    MAX_OBSTACLES = 10
    SEED = None
    OUT_FILE = "octree_map.hex"

    if SEED is not None:
        random.seed(SEED)
        np.random.seed(SEED)

    n = random.randint(MIN_OBSTACLES, MAX_OBSTACLES)
    example_obstacles = generate_random_obstacles(n)

    octree_hex = generate_octree(example_obstacles)
    with open(OUT_FILE, "w") as f:
        for word in octree_hex:
            f.write(word + "\n")
    print(f"Generated Octree with {len(octree_hex)} nodes for {n} random obstacles. Wrote {OUT_FILE}")
