import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import math
import numpy as np


# -------------------------------------------------------------------------
# Helper Functions: Fixed Point Conversions
# -------------------------------------------------------------------------
def float_to_q214(val):
    """Convert float to Q2.14 signed fixed point"""
    if val >= 2.0:
        val = 1.9999
    if val < -2.0:
        val = -2.0
    int_val = int(round(val * (1 << 14)))
    return int_val & 0xFFFF


def q214_to_float(val):
    """Convert Q2.14 signed fixed point to float"""
    if val & 0x8000:
        val = val - 0x10000
    return val / (1 << 14)


def float_to_q313(val):
    """Convert float to Q3.13 signed fixed point"""
    int_val = int(round(val * (1 << 13)))
    return int_val & 0xFFFF


# -------------------------------------------------------------------------
# Golden Model: URDF Transformation
# -------------------------------------------------------------------------
def get_axis_rotation(axis_type, q):
    """Returns 3x3 rotation matrix for standard axis"""
    c, s = math.cos(q), math.sin(q)
    if axis_type == 0:  # X
        return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    elif axis_type == 1:  # Y
        return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    elif axis_type == 2:  # Z
        return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
    else:  # Fixed
        return np.eye(3)


def urdf_step(T_prev, R_fix, t_fix, axis_type, q):
    """
    T_curr = T_prev * T_fixed * T_joint(q)
    Actually, per our RTL optimization:
    R_curr = R_prev * (R_fix * R_axis(q))
    t_curr = R_prev * t_fix + t_prev
    """
    R_prev = T_prev[:3, :3]
    t_prev = T_prev[:3, 3]

    R_axis = get_axis_rotation(axis_type, q)
    R_local = R_fix @ R_axis

    R_new = R_prev @ R_local
    t_new = R_prev @ t_fix + t_prev

    T_new = np.eye(4)
    T_new[:3, :3] = R_new
    T_new[:3, 3] = t_new
    return T_new


# -------------------------------------------------------------------------
# Test Cases
# -------------------------------------------------------------------------


async def configure_urdf_link(
    dut, link_idx, R_fix, t_fix, axis_type, joint_idx, is_last
):
    """Write 8 words of config for one link"""
    base_addr = 0x100 + (link_idx * 32)

    # Flatten R_fix (row-major)
    r = [float_to_q214(x) for x in R_fix.flatten()]
    t = [float_to_q214(x) for x in t_fix]

    # Word 0: [r00, r01]
    # Word 1: [r02, r10]
    # Word 2: [r11, r12]
    # Word 3: [r20, r21]
    # Word 4: [r22, 0]
    # Word 5: [tx, ty]
    # Word 6: [tz, 0]
    # Word 7: Config

    words = [
        (r[0] << 16) | r[1],
        (r[2] << 16) | r[3],
        (r[4] << 16) | r[5],
        (r[6] << 16) | r[7],
        (r[8] << 16),
        (t[0] << 16) | t[1],
        (t[2] << 16),
        (1 << 31) | (int(is_last) << 30) | (axis_type << 28) | (joint_idx << 24),
    ]

    dut.cfg_we_i.value = 1
    for i, val in enumerate(words):
        dut.cfg_addr_i.value = base_addr + (i * 4)
        dut.cfg_wdata_i.value = val
        await RisingEdge(dut.clk)
    dut.cfg_we_i.value = 0


@cocotb.test()
async def test_fk_engine_urdf(dut):
    """Verify URDF-based Serial FK Calculation"""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    # Reset
    dut.rst_n.value = 0
    dut.valid_i.value = 0
    dut.pose_ready_i.value = 1
    await Timer(20, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

    # 1. Setup a simple 3-link robot
    # Link 0: Identity, Z-axis, joint 0
    # Link 1: Trans X=0.5, X-axis, joint 1
    # Link 2: Trans Y=0.3, Fixed

    robot_cfg = [
        {
            "R": np.eye(3),
            "t": [0, 0, 0],
            "axis": 2,
            "joint": 0,
            "last": False,
        },  # Link 0
        {
            "R": np.eye(3),
            "t": [0.5, 0, 0],
            "axis": 0,
            "joint": 1,
            "last": False,
        },  # Link 1
        {
            "R": np.eye(3),
            "t": [0, 0.3, 0],
            "axis": 3,
            "joint": 0,
            "last": True,
        },  # Link 2 (Fixed)
    ]

    for i, cfg in enumerate(robot_cfg):
        await configure_urdf_link(
            dut, i, cfg["R"], cfg["t"], cfg["axis"], cfg["joint"], cfg["last"]
        )

    # 2. Test Pose
    q_vals = [math.pi / 4, math.pi / 6, 0, 0, 0, 0, 0]  # q0, q1...

    packed_q = 0
    for i, val in enumerate(q_vals):
        packed_q |= float_to_q313(val) << (i * 16)

    dut._log.info(f"Injecting Angles: {q_vals[:3]}")
    dut.angles_i.value = packed_q
    dut.valid_i.value = 1
    await RisingEdge(dut.clk)
    dut.valid_i.value = 0

    # 3. Monitor and Compare
    T_accum = np.eye(4)

    for i in range(len(robot_cfg)):
        # Wait for valid output
        while not dut.pose_valid_o.value:
            await RisingEdge(dut.clk)

        # Get RTL results
        raw = int(dut.pose_data_o.value)

        def get_val(bits_val):
            if bits_val & 0x8000:
                bits_val -= 0x10000
            return bits_val / 16384.0

        # pose_t layout (MSB first): r00..r22 (9), tx,ty,tz (3), link_id (4), padding (4)
        # 12 words * 16 bits = 192 bits + 8 bits meta = 200 bits.
        # link_id is at [7:4]
        # tz at [23:8], ty at [39:24], tx at [55:40]
        rtl_link_id = (raw >> 4) & 0xF
        rtl_tz = get_val((raw >> 8) & 0xFFFF)
        rtl_ty = get_val((raw >> 24) & 0xFFFF)
        rtl_tx = get_val((raw >> 40) & 0xFFFF)

        # Golden
        cfg = robot_cfg[i]
        q = q_vals[cfg["joint"]] if cfg["axis"] < 3 else 0
        T_accum = urdf_step(T_accum, cfg["R"], np.array(cfg["t"]), cfg["axis"], q)

        golden_pos = T_accum[:3, 3]

        dut._log.info(
            f"Link {rtl_link_id}: RTL({rtl_tx:.3f}, {rtl_ty:.3f}, {rtl_tz:.3f}) | Golden({golden_pos[0]:.3f}, {golden_pos[1]:.3f}, {golden_pos[2]:.3f})"
        )

        # Assertions
        assert rtl_link_id == i, f"Link ID mismatch! Got {rtl_link_id}, expected {i}"
        assert abs(rtl_tx - golden_pos[0]) < 0.01, "X error too high"
        assert abs(rtl_ty - golden_pos[1]) < 0.01, "Y error too high"
        assert abs(rtl_tz - golden_pos[2]) < 0.01, "Z error too high"

        await RisingEdge(dut.clk)

    dut._log.info("URDF Serial FK Engine Verification Passed!")


@cocotb.test()
async def test_fk_engine_streaming_angles(dut):
    """Verify back-to-back angle injections keep pose stream correct."""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    dut.rst_n.value = 0
    dut.valid_i.value = 0
    dut.pose_ready_i.value = 1
    await Timer(20, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

    robot_cfg = [
        {"R": np.eye(3), "t": [0, 0, 0], "axis": 2, "joint": 0, "last": False},
        {"R": np.eye(3), "t": [0.5, 0, 0], "axis": 0, "joint": 1, "last": False},
        {"R": np.eye(3), "t": [0, 0.3, 0], "axis": 3, "joint": 0, "last": True},
    ]

    for i, cfg in enumerate(robot_cfg):
        await configure_urdf_link(
            dut, i, cfg["R"], cfg["t"], cfg["axis"], cfg["joint"], cfg["last"]
        )

    angle_sequences = [
        [math.pi / 8, -math.pi / 10, 0, 0, 0, 0, 0],
        [-0.35, 0.45, 0, 0, 0, 0, 0],
        [0.2, -0.25, 0, 0, 0, 0, 0],
        [0.0, 0.0, 0, 0, 0, 0, 0],
    ]

    expected = []
    for q_vals in angle_sequences:
        T_accum = np.eye(4)
        for link_id, cfg in enumerate(robot_cfg):
            q = q_vals[cfg["joint"]] if cfg["axis"] < 3 else 0
            T_accum = urdf_step(T_accum, cfg["R"], np.array(cfg["t"]), cfg["axis"], q)
            pos = T_accum[:3, 3]
            expected.append((link_id, pos[0], pos[1], pos[2], cfg["last"]))

    outputs = []

    async def collect_outputs(total):
        while len(outputs) < total:
            await RisingEdge(dut.clk)
            if dut.pose_valid_o.value:
                raw = int(dut.pose_data_o.value)
                rtl_link_id = (raw >> 4) & 0xF
                rtl_tz = q214_to_float((raw >> 8) & 0xFFFF)
                rtl_ty = q214_to_float((raw >> 24) & 0xFFFF)
                rtl_tx = q214_to_float((raw >> 40) & 0xFFFF)
                outputs.append(
                    (rtl_link_id, rtl_tx, rtl_ty, rtl_tz, bool(dut.last_link_o.value))
                )

    collector = cocotb.start_soon(collect_outputs(len(expected)))

    for q_vals in angle_sequences:
        packed_q = 0
        for i, val in enumerate(q_vals):
            packed_q |= float_to_q313(val) << (i * 16)

        while not bool(dut.ready_o.value):
            await RisingEdge(dut.clk)

        dut.angles_i.value = packed_q
        dut.valid_i.value = 1
        await RisingEdge(dut.clk)
        dut.valid_i.value = 0

    await collector

    assert len(outputs) == len(expected), (
        f"Expected {len(expected)} poses, got {len(outputs)}"
    )

    # Q2.14 fixed-point tolerance: Allow 0.02m (~327 LSBs) for accumulated rounding errors
    TOLERANCE = 0.02

    for idx, (rtl_link_id, rtl_tx, rtl_ty, rtl_tz, rtl_last) in enumerate(outputs):
        exp_link_id, exp_tx, exp_ty, exp_tz, exp_last = expected[idx]

        err_tx = abs(rtl_tx - exp_tx)
        err_ty = abs(rtl_ty - exp_ty)
        err_tz = abs(rtl_tz - exp_tz)

        dut._log.info(
            f"Output {idx} (Link {rtl_link_id}): "
            f"RTL({rtl_tx:.4f}, {rtl_ty:.4f}, {rtl_tz:.4f}) | "
            f"Golden({exp_tx:.4f}, {exp_ty:.4f}, {exp_tz:.4f}) | "
            f"Err({err_tx:.5f}, {err_ty:.5f}, {err_tz:.5f})"
        )

        assert rtl_link_id == exp_link_id, (
            f"Link ID mismatch at output {idx}: got {rtl_link_id}, expected {exp_link_id}"
        )
        assert err_tx < TOLERANCE, (
            f"Tx mismatch at output {idx}: {rtl_tx} vs {exp_tx} (err={err_tx:.5f})"
        )
        assert err_ty < TOLERANCE, (
            f"Ty mismatch at output {idx}: {rtl_ty} vs {exp_ty} (err={err_ty:.5f})"
        )
        assert err_tz < TOLERANCE, (
            f"Tz mismatch at output {idx}: {rtl_tz} vs {exp_tz} (err={err_tz:.5f})"
        )
        assert rtl_last == exp_last, (
            f"Last flag mismatch at output {idx}: got {rtl_last}, expected {exp_last}"
        )
