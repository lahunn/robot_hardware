import numpy as np
import math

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


async def configure_dem(bus, base_addr, octree_data):
    """
    Configures the Distributed Environment Memory (DEM) via a bus driver.

    Args:
        bus: A bus driver object with a .write(addr, data) async method.
             Supports both AxiLiteMaster (needs bytes) and GenericBusDriver (needs int).
        base_addr (int): The base address of the DEM in the memory map.
        octree_data (list): List of data words to write. Can be int or hex strings.
    """
    is_axi = hasattr(bus, "write") and hasattr(bus, "read")  # Heuristic

    for i, val in enumerate(octree_data):
        int_val = val
        if isinstance(val, str):
            int_val = int(val, 16)

        addr = base_addr + i * 4

        # Check if bus expects bytes (cocotbext-axi) or int (GenericBusDriver)
        try:
            # Try passing bytes (standard AXI)
            await bus.write(addr, int_val.to_bytes(4, "little"))
        except TypeError:
            # Fallback to int (GenericBusDriver)
            await bus.write(addr, int_val)


def generate_octree_data(obstacles, dem_large=True):
    """
    Builds the tree and returns the hex image.
    Supports two layouts based on dem_large:
    - True (1024 depth): 32-bit word, [31:16] status, [15:10] pad, [9:0] idx
    - False (256 depth): 24-bit word, [23:8] status, [7:0] idx
    """
    dem_addr_w = 10 if dem_large else 8
    shift = 16 if dem_large else 8
    addr_mask = (1 << dem_addr_w) - 1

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
        
        # Consistent with scopu_pkg.sv octree_node_t
        val = (child_status << shift) | (base_idx & addr_mask)
        mem_image.append(f"{val:08X}")
    return mem_image


def load_hex_file(filepath):
    """
    Reads a hex file containing one hex string per line and returns a list of integers.
    """
    import os

    if not os.path.exists(filepath):
        raise FileNotFoundError(f"Hex file not found: {filepath}")

    data = []
    with open(filepath, "r") as f:
        for line in f:
            stripped = line.strip()
            if stripped:
                data.append(int(stripped, 16))
    return data


async def configure_dem_via_port(dut, clk, data_list):
    """
    Configures DEM by driving DUT configuration ports directly.
    Assumes dut has cfg_we_i, cfg_addr_i, and cfg_data_i ports.
    """
    from cocotb.triggers import RisingEdge

    dut.cfg_we_i.value = 0
    await RisingEdge(clk)

    for i, val in enumerate(data_list):
        dut.cfg_we_i.value = 1
        dut.cfg_addr_i.value = i
        dut.cfg_data_i.value = val
        await RisingEdge(clk)

    dut.cfg_we_i.value = 0
    await RisingEdge(clk)
