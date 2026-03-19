import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, ReadOnly
from cocotb.queue import Queue
import numpy as np
import random
import sys
import os
import torch

# Path setup
# dv/cocotb/sgu/sgu_top -> root
sys.path.append(
    os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", ".."))
)

try:
    from trace_generation.core.robot.environment import RobotEnv
    from trace_generation.core.robot.sphere_analyzer import RobotSphereAnalyzer
    import pybullet as p

    HAS_DEPS = True
except ImportError:
    HAS_DEPS = False

# Common utils
sys.path.append(
    os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "common"))
)
from math_utils import (
    float_to_q2_14,
    q2_14_to_float,
    float_to_q3_13,
    get_matrix,
    matrix_to_rot_id,
)
from llut_config import configure_llut_entry_via_port, _MAX_SPHERES
from sgu_config import configure_link_params_via_port, configure_sgu_geom_via_port, _LINK_IDX_W


# -----------------------------------------------------------------------------
# Configuration Helpers
# -----------------------------------------------------------------------------
async def configure_sgu_iiwa(dut, env, analyzer):
    """
    Configures SGU Parameter RAMs (FK + Local Geom).
    Matches test_sgu_verify.py configuration logic.
    """
    robot_id = env.robotId
    local_spheres_info = analyzer.get_link_spheres_info()
    all_chain_joints = list(range(8))  # Base + 7 Joints

    current_sram_row = 0
    total_hw_spheres = 0

    base_state = p.getBasePositionAndOrientation(
        robot_id, physicsClientId=env.physics_client
    )
    T_prev_world = get_matrix(base_state[0], base_state[1])

    dut._log.info("Configuring SGU RAMs...")

    for i, j_idx in enumerate(all_chain_joints):
        info = p.getJointInfo(robot_id, j_idx, physicsClientId=env.physics_client)
        j_type = info[2]
        link_name = info[12].decode("utf-8")

        # 1. FK Params
        ls = p.getLinkState(robot_id, j_idx, physicsClientId=env.physics_client)
        T_curr_world = get_matrix(ls[4], ls[5])

        # Relative transform T_fixed = inv(T_prev) * T_curr
        T_prev_inv = np.linalg.inv(T_prev_world)
        T_fixed = T_prev_inv @ T_curr_world

        # Axis Info
        axis = info[13]  # e.g. [0, 0, 1]

        axis_type = 3  # Fixed Default
        invert_axis = 0

        if j_type == p.JOINT_REVOLUTE:
            axis_type = 2  # Z Default for Revolute
            if abs(axis[0] - 1.0) < 0.01:
                axis_type = 0  # X
            elif abs(axis[0] + 1.0) < 0.01:
                axis_type = 0  # X
                invert_axis = 1
            elif abs(axis[1] - 1.0) < 0.01:
                axis_type = 1  # Y
            elif abs(axis[1] + 1.0) < 0.01:
                axis_type = 1  # Y
                invert_axis = 1
            elif abs(axis[2] - 1.0) < 0.01:
                axis_type = 2  # Z
            elif abs(axis[2] + 1.0) < 0.01:
                axis_type = 2  # Z
                invert_axis = 1

        R, t = T_fixed[:3, :3], T_fixed[:3, 3]
        rot_id = matrix_to_rot_id(R)

        joint_input_idx = (
            (env.valid_joints.index(j_idx)) if j_idx in env.valid_joints else 0
        )
        is_last = i == len(all_chain_joints) - 1
        active = 1

        # Configure Link Params
        await configure_link_params_via_port(
            dut, dut.clk, 0, i, 
            rot_id, t[0], t[1], t[2], 
            active, is_last, axis_type, joint_input_idx, invert_axis
        )

        # 2. Local Spheres
        spheres = local_spheres_info.get(link_name, np.array([]))
        count = len(spheres)

        # LLUT Entry
        await configure_llut_entry_via_port(dut, dut.clk, i, count, current_sram_row)

        # Geometry Data
        num_rows = (count + 3) // 4
        for r_idx in range(num_rows):
            for lane in range(4):
                s_idx = r_idx * 4 + lane
                if s_idx < count:
                    s = spheres[s_idx]
                    # configure_sgu_geom_via_port takes floats and converts them
                    await configure_sgu_geom_via_port(
                        dut, dut.clk, 0x500, (current_sram_row + r_idx), lane,
                        s[0], s[1], s[2], s[3]**2
                    )
                else:
                    # Write zeros for padding
                    await configure_sgu_geom_via_port(
                        dut, dut.clk, 0x500, (current_sram_row + r_idx), lane,
                        0.0, 0.0, 0.0, 0.0
                    )

        current_sram_row += num_rows
        total_hw_spheres += count
        T_prev_world = T_curr_world

    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)
    dut._log.info(f"SGU Configured: {total_hw_spheres} spheres total.")
    return total_hw_spheres


# -----------------------------------------------------------------------------
# Core Test Logic
# -----------------------------------------------------------------------------
async def run_sgu_test(dut, mode="single", num_poses=10, min_delay=0, max_delay=0):
    if not HAS_DEPS:
        dut._log.error("Missing RobotEnv/PyBullet/Torch. Skipping test.")
        return

    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    device = "cuda:0" if torch.cuda.is_available() else "cpu"
    env = RobotEnv("iiwa", OBB_GUI=False)
    analyzer = RobotSphereAnalyzer("iiwa", device=device)

    # Reset
    dut.rst_n.value = 0
    dut.soft_rst_n_i.value = 0
    dut.angles_valid_i.value = 0
    dut.ready_i.value = 1
    await Timer(50, units="ns")
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1
    await RisingEdge(dut.clk)

    # Configure
    total_expected = await configure_sgu_iiwa(dut, env, analyzer)

    # Derive per-lane layout from packed output bus width to avoid relying on
    # simulator-specific packed-struct field handles.
    sphere_bus_w = len(dut.sphere_data_o)
    lane_w = sphere_bus_w // 4
    sphere_idx_w = _MAX_SPHERES.bit_length() - 1 if _MAX_SPHERES > 1 else 1
    low_ctrl_w = 1 + _LINK_IDX_W + sphere_idx_w

    golden_queue = Queue()

    # --- Producer ---
    async def producer():
        dut._log.info(f"Producer Start: {num_poses} poses, mode={mode}")
        for i in range(num_poses):
            q_vals = [
                random.uniform(env.lower_bounds[j], env.upper_bounds[j])
                for j in range(7)
            ]

            q_tensor = torch.tensor([q_vals], dtype=torch.float32, device=device)
            # get_world_spheres returns [N, 4] for this single pose batch item
            golden_spheres = analyzer.get_world_spheres(q_tensor)

            if isinstance(golden_spheres, torch.Tensor):
                golden_spheres = golden_spheres.cpu().numpy()

            await golden_queue.put(golden_spheres)

            packed_q = 0
            for j, q in enumerate(q_vals):
                packed_q |= float_to_q3_13(q) << (j * 16)

            dut.angles_data_i.value = packed_q
            dut.angles_valid_i.value = 1

            while True:
                await RisingEdge(dut.clk)
                await Timer(0.1, units="ns")
                if dut.angles_ready_o.value == 1:
                    break
            dut.angles_valid_i.value = 0

            if mode == "single":
                await Timer(2000, units="ns")

        dut._log.info("Producer Finished.")

    # --- Consumer ---
    async def consumer():
        dut._log.info("Consumer Start.")
        for i in range(num_poses):
            collected_spheres = []

            golden = await golden_queue.get()
            dut._log.info("Consumer Start. 01")
            last_collected = 0
            max_cycles = 10000
            cycles = 0
            while len(collected_spheres) < total_expected and cycles < max_cycles:
                await ReadOnly()
                if len(collected_spheres) != last_collected:
                    last_collected = len(collected_spheres)
                    dut._log.info(
                        f"Collected {len(collected_spheres)}/{total_expected} spheres."
                    )
                if dut.sphere_valid_o.value == 1:
                    data = int(dut.sphere_data_o.value)
                    for lane in range(4):
                        lane_val = (data >> (lane * lane_w)) & ((1 << lane_w) - 1)
                        is_valid = lane_val & 1

                        if is_valid:
                            # Matches scopu_pkg pack order
                            cz_lsb = low_ctrl_w + 16
                            cy_lsb = low_ctrl_w + 32
                            cx_lsb = low_ctrl_w + 48
                            cx = q2_14_to_float((lane_val >> cx_lsb) & 0xFFFF)
                            cy = q2_14_to_float((lane_val >> cy_lsb) & 0xFFFF)
                            cz = q2_14_to_float((lane_val >> cz_lsb) & 0xFFFF)
                            collected_spheres.append(np.array([cx, cy, cz]))
                            # dut._log.info(f"  > Got Sphere {len(collected_spheres)}: ({cx:.2f}, {cy:.2f}, {cz:.2f})")

                await RisingEdge(dut.clk)
                cycles += 1
            if cycles >= max_cycles:
                dut._log.error(
                    f"Timeout: Did not collect all spheres after {max_cycles} cycles."
                )
                raise Exception("Sphere collection timeout")

            # Verify Frame
            hw_points = np.array(collected_spheres)
            gd_points = golden[:, :3]  # x,y,z

            if len(hw_points) != total_expected:
                dut._log.error(
                    f"Pose {i}: Count mismatch! Got {len(hw_points)}, Exp {total_expected}"
                )
                raise Exception("Count Mismatch")

            # Distance check
            max_err = 0.0
            for hp in hw_points:
                dists = np.linalg.norm(gd_points - hp, axis=1)
                max_err = max(max_err, np.min(dists))

            if max_err > 0.05:
                dut._log.error(f"Pose {i} Accuracy Fail: Max Error {max_err:.5f}")
                raise Exception("Accuracy Failure")

            if (i + 1) % 10 == 0:
                dut._log.info(
                    f"Verified {i + 1}/{num_poses} poses. Max Err: {max_err:.5f}"
                )

        dut._log.info("Consumer Finished.")

    # Launch
    prod = cocotb.start_soon(producer())
    cons = cocotb.start_soon(consumer())
    await cons
    env.close()


# -----------------------------------------------------------------------------
# Scenarios
# -----------------------------------------------------------------------------
@cocotb.test()
async def test_sgu_single(dut):
    """Basic Functional Check"""
    await run_sgu_test(dut, mode="single", num_poses=5)


@cocotb.test()
async def test_sgu_burst(dut):
    """High Throughput Check"""
    await run_sgu_test(dut, mode="burst", num_poses=50)
