import numpy as np
import math
from typing import List, Tuple, Dict, Any, Optional

# =============================================================================
# MPAccel Constants & Address Map (from scopu_pkg.sv)
# =============================================================================

# Address Base Prefixes
ADDR_CSR_BASE = 0x0000
ADDR_SGU_BASE = 0x1000
ADDR_CDU_BASE = 0x2000
ADDR_CHT_BASE = 0x3000
ADDR_SAS_BASE = 0x4000

# CSR Offsets (mpaccel_csr.sv)
OFF_CTRL            = 0x0000
OFF_STATUS          = 0x0004
OFF_COLLISION_MAP   = 0x0008
OFF_MOTION_STATUS   = 0x000C
OFF_CYCLE_COUNT     = 0x0010

# SGU Offsets
OFF_SGU_LLUT        = 0x000
OFF_SGU_URDF        = 0x100
OFF_SGU_GEOM        = 0x500

# Hardware Limits
MAX_SPHERES = 32
MAX_LINKS = 8
JOINT_DOF = 7

# Bit Widths
LLUT_COUNT_W = 5 # $clog2(MAX_SPHERES)
LLUT_ROW_W   = 3 # $clog2(MAX_LINKS)
LINK_IDX_W   = 3
JOINT_IDX_W  = 3

# Octree Constants
WORLD_SIZE = 2.0
MAX_OCTREE_LEVEL = 6
OCTREE_GRID_RES = 64 # 2^6
DEM_ADDR_W = 10 # For DEM_LARGE (1024 depth)

# =============================================================================
# Fixed Point Conversions
# =============================================================================

def float_to_q2_14(val: float) -> int:
    """Converts float to signed 16-bit Q2.14 format (fp16_q214_t)."""
    limit = 2.0
    val = max(-limit, min(val, limit - (2**-14)))
    int_val = int(val * (2**14))
    return int_val & 0xFFFF

def float_to_q3_13(val: float) -> int:
    """Converts float to signed 16-bit Q3.13 format (fp16_q313_t)."""
    limit = 4.0
    val = max(-limit, min(val, limit - (2**-13)))
    int_val = int(val * (2**13))
    return int_val & 0xFFFF

# =============================================================================
# Hardware Struct Packing (Strict alignment with RTL)
# =============================================================================

def pack_sphere_geom(x: float, y: float, z: float, r2: float) -> Tuple[int, int]:
    """
    Packs sgu_local_sphere_t: {r2, cz, cy, cx} (Each 16-bit)
    Returns: (w0, w1) where w0=[cy, cx], w1=[r2, cz]
    """
    qx = float_to_q2_14(x)
    qy = float_to_q2_14(y)
    qz = float_to_q2_14(z)
    qr2 = float_to_q2_14(r2)
    w0 = (qy << 16) | qx
    w1 = (qr2 << 16) | qz
    return w0, w1

def pack_link_params(rot_id: int, tx: float, ty: float, tz: float, 
                     active: bool, is_last: bool, axis_type: int, 
                     joint_idx: int, invert_axis: bool) -> Tuple[int, int]:
    """
    Packs link_param_t (64-bit struct):
    [63:61] _padding (3)
    [60:56] rot_id (5)
    [55:40] tx (16)
    [39:24] ty (16)
    [23:8]  tz (16)
    [7]     active (1)
    [6]     is_last (1)
    [5:4]   axis_type (2)
    [3:1]   joint_idx (3)
    [0]     invert_axis (1)
    """
    tx_f = float_to_q2_14(tx)
    ty_f = float_to_q2_14(ty)
    tz_f = float_to_q2_14(tz)
    
    raw_val = (
        ((rot_id & 0x1F) << 56) |
        ((tx_f & 0xFFFF) << 40) |
        ((ty_f & 0xFFFF) << 24) |
        ((tz_f & 0xFFFF) << 8) |
        (int(active) << 7) |
        (int(is_last) << 6) |
        ((axis_type & 0x3) << 4) |
        ((joint_idx & 0x7) << 1) |
        (int(invert_axis) << 0)
    )
    
    w0 = raw_val & 0xFFFFFFFF
    w1 = (raw_val >> 32) & 0xFFFFFFFF
    return w0, w1

def pack_llut_entry(count: int, start_row: int) -> int:
    """Packs llut_entry_t: {count, start_row}."""
    count_mask = (1 << LLUT_COUNT_W) - 1
    row_mask = (1 << LLUT_ROW_W) - 1
    return ((count & count_mask) << LLUT_ROW_W) | (start_row & row_mask)

def pack_sas_motion_config(motion_id: int, pose_count: int, 
                           start_pose: List[float], step_delta: List[float]) -> List[int]:
    """
    Packs sas_motion_config_t (256-bit):
    [255:240] motion_id
    [239:224] pose_count
    [223:112] step_delta (7x16)
    [111:0]   start_pose (7x16)
    """
    def pack_angles(angles):
        val = 0
        # joint_angles_t: angles[0] is at lowest bits
        for angle in reversed(angles[:JOINT_DOF]):
            val = (val << 16) | (float_to_q3_13(angle) & 0xFFFF)
        return val

    p_start = pack_angles(start_pose)
    p_delta = pack_angles(step_delta)
    
    full_val = (motion_id & 0xFFFF) << 240
    full_val |= (pose_count & 0xFFFF) << 224
    full_val |= (p_delta & ((1 << 112) - 1)) << 112
    full_val |= (p_start & ((1 << 112) - 1))
    
    # Split into 8 32-bit words for AXI write
    return [(full_val >> (i * 32)) & 0xFFFFFFFF for i in range(8)]

# =============================================================================
# Octree Generation
# =============================================================================

def generate_octree_data(obstacles: List[Tuple[np.ndarray, np.ndarray]]) -> List[int]:
    """
    Generates a linear octree from obstacles.
    octree_node_t: [25:10] child_status (8 x 2-bit), [9:0] child_base_idx
    """
    res = OCTREE_GRID_RES
    grid = np.zeros((res, res, res), dtype=bool)
    
    def coord_to_idx_min(val):
        """Map [-1.0, 1.0] to grid indices (floor)"""
        idx = math.floor((val + 1.0) / WORLD_SIZE * res)
        return np.clip(idx, 0, res - 1)

    def coord_to_idx_max(val):
        """Map [-1.0, 1.0] to grid indices (ceil)"""
        idx = math.ceil((val + 1.0) / WORLD_SIZE * res) - 1
        return np.clip(idx, 0, res - 1)

    # 1. Rasterize obstacles into the occupancy grid
    for center, half_ext in obstacles:
        ix_min, ix_max = coord_to_idx_min(center[0]-half_ext[0]), coord_to_idx_max(center[0]+half_ext[0])
        iy_min, iy_max = coord_to_idx_min(center[1]-half_ext[1]), coord_to_idx_max(center[1]+half_ext[1])
        iz_min, iz_max = coord_to_idx_min(center[2]-half_ext[2]), coord_to_idx_max(center[2]+half_ext[2])
        grid[ix_min:ix_max+1, iy_min:iy_max+1, iz_min:iz_max+1] = True

    # 2. Build Linear Octree (Breadth-First Search)
    # Each node in queue: ((x_range), (y_range), (z_range), level)
    queue = [((0, res), (0, res), (0, res), 0)]
    mem_image = []
    idx = 0
    
    # Track the current address pointer in the DEM RAM
    # Root is at index 0, children start at index 1
    child_ptr = 1
    
    while idx < len(queue):
        xr, yr, zr, level = queue[idx]
        idx += 1
        
        child_status = 0
        children_to_add = []
        
        mid_x, mid_y, mid_z = (xr[0]+xr[1])//2, (yr[0]+yr[1])//2, (zr[0]+zr[1])//2
        
        # S-COPU hardware expected child order (k=0..7):
        # xi = k[0], yi = k[1], zi = k[2]
        for k in range(8):
            xi, yi, zi = k&1, (k>>1)&1, (k>>2)&1
            x_s = (xr[0], mid_x) if xi==0 else (mid_x, xr[1])
            y_s = (yr[0], mid_y) if yi==0 else (mid_y, yr[1])
            z_s = (zr[0], mid_z) if zi==0 else (mid_z, zr[1])
            
            block = grid[x_s[0]:x_s[1], y_s[0]:y_s[1], z_s[0]:z_s[1]]
            
            if not np.any(block): 
                status = 0 # Empty
            elif np.all(block) or (level + 1 >= MAX_OCTREE_LEVEL): 
                status = 2 # Full
            else:
                status = 1 # Mixed
                children_to_add.append((x_s, y_s, z_s, level + 1))
            
            # Pack status: 2 bits per child
            child_status |= (status << (k * 2))
            
        # If there are Mixed children, they will be stored sequentially starting at child_ptr
        base_idx = child_ptr if children_to_add else 0
        child_ptr += len(children_to_add)
        
        # Add mixed children to the processing queue
        queue.extend(children_to_add)
        
        # Pack into hardware word (octree_node_t)
        # [25:10] status, [9:0] base_idx (assuming DEM_ADDR_W=10)
        val = (child_status << DEM_ADDR_W) | (base_idx & ((1 << DEM_ADDR_W) - 1))
        mem_image.append(val)
        
    return mem_image
