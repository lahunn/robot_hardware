import sys
import os

# Ensure we can import from the same directory
try:
    from math_utils import float_to_q2_14
except ImportError:
    # If running from a test directory, we might need relative import
    # But usually sys.path is set up by the test runner or the test script
    # Fallback/Hack for now if sibling import fails
    sys.path.append(os.path.dirname(__file__))
    from math_utils import float_to_q2_14

def pack_sphere_geom(x, y, z, r2):
    """
    Packs sphere geometry into two 32-bit words.
    Word 0: {y[15:0], x[15:0]} (Q2.14)
    Word 1: {r2[15:0], z[15:0]} (Q2.14)
    Args:
        x, y, z: Position (floats)
        r2: Squared radius (float)
    Returns:
        (word0, word1)
    """
    qx = float_to_q2_14(x)
    qy = float_to_q2_14(y)
    qz = float_to_q2_14(z)
    qr2 = float_to_q2_14(r2)
    
    w0 = (qy << 16) | qx
    w1 = (qr2 << 16) | qz
    
    return w0, w1

def pack_link_params(rot_id, tx, ty, tz, active, is_last, axis_type, joint_idx, invert_axis):
    """
    Packs Link Parameters into two 32-bit words (64-bit total).
    Matches SV struct link_param_t:
    [63:62] _padding
    [61:57] rot_id
    [56:41] tx (Q2.14)
    [40:25] ty (Q2.14)
    [24:9]  tz (Q2.14)
    [8]     active
    [7]     is_last
    [6:5]   axis_type
    [4:1]   joint_input_idx
    [0]     invert_axis
    """
    tx_f = float_to_q2_14(tx)
    ty_f = float_to_q2_14(ty)
    tz_f = float_to_q2_14(tz)
    
    raw_val = (
        ((rot_id & 0x1F) << 57) |
        ((tx_f & 0xFFFF) << 41) |
        ((ty_f & 0xFFFF) << 25) |
        ((tz_f & 0xFFFF) << 9) |
        (int(active) << 8) |
        (int(is_last) << 7) |
        ((axis_type & 0x3) << 5) |
        ((joint_idx & 0xF) << 1) |
        (int(invert_axis) << 0)
    )
    
    w0 = raw_val & 0xFFFFFFFF
    w1 = (raw_val >> 32) & 0xFFFFFFFF
    return w0, w1

async def configure_link_params(bus, base_addr, link_idx, rot_id, tx, ty, tz, active, is_last, axis_type, joint_idx, invert_axis):
    """
    Configures Link Parameters via AXI.
    Address: base_addr + 0x100 + link_idx * 8
    """
    addr = base_addr + 0x100 + link_idx * 8
    w0, w1 = pack_link_params(rot_id, tx, ty, tz, active, is_last, axis_type, joint_idx, invert_axis)
    
    try:
        await bus.write(addr, w0.to_bytes(4, "little"))
        await bus.write(addr + 4, w1.to_bytes(4, "little"))
    except TypeError:
        await bus.write(addr, w0)
        await bus.write(addr + 4, w1)

async def configure_link_params_via_port(dut, clk, base_addr, link_idx, rot_id, tx, ty, tz, active, is_last, axis_type, joint_idx, invert_axis):
    """
    Configures Link Parameters via DUT ports.
    Address: base_addr + 0x100 + link_idx * 8
    """
    from cocotb.triggers import RisingEdge
    
    addr = base_addr + 0x100 + link_idx * 8
    w0, w1 = pack_link_params(rot_id, tx, ty, tz, active, is_last, axis_type, joint_idx, invert_axis)
    
    # Write Word 0
    dut.cfg_we_i.value = 1
    dut.cfg_addr_i.value = addr
    dut.cfg_wdata_i.value = w0
    await RisingEdge(clk)
    
    # Write Word 1
    dut.cfg_addr_i.value = addr + 4
    dut.cfg_wdata_i.value = w1
    await RisingEdge(clk)
    
    dut.cfg_we_i.value = 0

async def configure_sgu_geom(bus, base_addr, row_idx, lane_idx, x, y, z, r2):
    """
    Configures a sphere in SGU Geometry SRAM via AXI.
    Address calculation: base_addr + row_idx * 32 + lane_idx * 8
    (Each row has 4 spheres, each sphere takes 8 bytes)
    """
    addr = base_addr + row_idx * 32 + lane_idx * 8
    w0, w1 = pack_sphere_geom(x, y, z, r2)
    
    try:
        await bus.write(addr, w0.to_bytes(4, "little"))
        await bus.write(addr + 4, w1.to_bytes(4, "little"))
    except TypeError:
        await bus.write(addr, w0)
        await bus.write(addr + 4, w1)

async def configure_sgu_geom_via_port(dut, clk, base_addr, row_idx, lane_idx, x, y, z, r2):
    """
    Configures a sphere in SGU Geometry SRAM via DUT ports.
    Address: base_addr + row_idx * 32 + lane_idx * 8
    NOTE: Some unit tests (like local_geom_sram) might use a different base offset 
    or just offset 0 relative to the module. 
    The base_addr here should be relative to the DUT's address space.
    """
    from cocotb.triggers import RisingEdge
    
    # Calculate byte address
    addr = base_addr + row_idx * 32 + lane_idx * 8
    w0, w1 = pack_sphere_geom(x, y, z, r2)
    
    # Write Word 0
    dut.cfg_we_i.value = 1
    dut.cfg_addr_i.value = addr
    dut.cfg_wdata_i.value = w0
    await RisingEdge(clk)
    
    # Write Word 1
    dut.cfg_addr_i.value = addr + 4
    dut.cfg_wdata_i.value = w1
    await RisingEdge(clk)
    
    dut.cfg_we_i.value = 0
