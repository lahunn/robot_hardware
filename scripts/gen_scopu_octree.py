import numpy as np
import sys
import os

# S-COPU Parameters (matching scopu_pkg.sv)
WORLD_SIZE = 1.8
MAX_LEVEL = 6  # Restored to 6
GRID_RES = 2**MAX_LEVEL # 64
VOXEL_SIZE = WORLD_SIZE / GRID_RES

def coord_to_idx(val):
    """Map [-0.9, 0.9] to grid indices"""
    idx = int((val + 0.9) / WORLD_SIZE * GRID_RES)
    return np.clip(idx, 0, GRID_RES - 1)

def generate_octree(obstacles):
    """
    obstacles: list of (center_xyz, half_extents_xyz)
    """
    # 1. Create Occupancy Grid
    grid = np.zeros((GRID_RES, GRID_RES, GRID_RES), dtype=bool)
    
    for center, half_ext in obstacles:
        x_min, x_max = center[0] - half_ext[0], center[0] + half_ext[0]
        y_min, y_max = center[1] - half_ext[1], center[1] + half_ext[1]
        z_min, z_max = center[2] - half_ext[2], center[2] + half_ext[2]
        
        ix_min, ix_max = coord_to_idx(x_min), coord_to_idx(x_max)
        iy_min, iy_max = coord_to_idx(y_min), coord_to_idx(y_max)
        iz_min, iz_max = coord_to_idx(z_min), coord_to_idx(z_max)
        
        grid[ix_min:ix_max+1, iy_min:iy_max+1, iz_min:iz_max+1] = True

    # 2. Build Tree Structure
    queue = [] # BFS queue of (x_range, y_range, z_range, level) 
    
    # Root
    queue.append(((0, GRID_RES), (0, GRID_RES), (0, GRID_RES), 0))
    
    addr_ptr = 1 
    mem_image = []

    idx = 0
    while idx < len(queue):
        xr, yr, zr, level = queue[idx]
        idx += 1
        
        child_status = 0
        children_to_add = []
        
        mid_x = (xr[0] + xr[1]) // 2
        mid_y = (yr[0] + yr[1]) // 2
        mid_z = (zr[0] + zr[1]) // 2
        
        x_slices = [(xr[0], mid_x), (mid_x, xr[1])]
        y_slices = [(yr[0], mid_y), (mid_y, yr[1])]
        z_slices = [(zr[0], mid_z), (mid_z, zr[1])]
        
        for k in range(8):
            xi = k & 1
            yi = (k >> 1) & 1
            zi = (k >> 2) & 1
            
            sub_xr = x_slices[xi]
            sub_yr = y_slices[yi]
            sub_zr = z_slices[zi]
            
            block = grid[sub_xr[0]:sub_xr[1], sub_yr[0]:sub_yr[1], sub_zr[0]:sub_zr[1]]
            
            status = 0
            if not np.any(block):
                status = 0 # Empty (00)
            elif np.all(block) or level + 1 == MAX_LEVEL:
                status = 2 # Leaf (10)
            else:
                status = 1 # Inner (01)
                children_to_add.append((sub_xr, sub_yr, sub_zr, level + 1))
            
            child_status |= (status << (k * 2))
            
        if len(children_to_add) > 0:
            base_idx = addr_ptr
            addr_ptr += len(children_to_add)
            queue.extend(children_to_add)
        else:
            base_idx = 0
            
        word = (child_status << 8) | (base_idx & 0xFF)
        mem_image.append(f"{word:06X}")
    
    if len(mem_image) > 256:
        print(f"WARNING: Node count {len(mem_image)} exceeds DEM limit of 256!")
        
    return mem_image

if __name__ == "__main__":
    # Use 2 simple obstacles as suggested
    example_obstacles = [
        ((0.4, 0.4, -0.4), (0.1, 0.1, 0.1)),
        ((-0.4, -0.4, 0.4), (0.1, 0.1, 0.1))
    ]
    
    octree_hex = generate_octree(example_obstacles)
    
    print(f"Generated Octree with {len(octree_hex)} nodes.")
    with open("octree_map.hex", "w") as f:
        for word in octree_hex:
            f.write(word + "\n")
