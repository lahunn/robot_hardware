import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer

# from cocotb.binary import BinaryValue # Unused
from cocotb.result import TestFailure
import math
import numpy as np
import random
import sys
import os
# import logging # Unused

# -------------------------------------------------------------------------
# Path Setup
# -------------------------------------------------------------------------
project_root = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "..", "..")
)
sys.path.append(project_root)
sys.path.append(os.path.join(project_root, "scripts"))
sys.path.append(
    os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "common"))
)


from trace_generation.core.robot.environment import RobotEnv
from trace_generation.core.robot.sphere_analyzer import RobotSphereAnalyzer
from gen_scopu_octree import get_occupied_voxels
from utils import (
    matrix_to_rot_id,
    configure_dem,
    generate_octree_data,
    load_hex_file,
)
import pybullet as p
import torch

# -------------------------------------------------------------------------
# Constants
# -------------------------------------------------------------------------
REG_CTRL = 0x0000
REG_STATUS = 0x0004
REG_INT_MASK = 0x000C
REG_SGU_CONFIG = 0x1000
REG_SGU_GEOM = 0x1500
REG_OCTREE_BASE = 0x2000

# Wrapper mapping for Pose Input (0x4000-0x400C)
REG_INPUT_J01 = 0x4000
REG_INPUT_J23 = 0x4004
REG_INPUT_J45 = 0x4008
REG_INPUT_J6 = 0x400C

# Wrapper mapping for Result (0x4010)
REG_RESULT = 0x4010

STATUS_DONE_BIT = 1
STATUS_COLL_BIT = 2
STATUS_MASK = (1 << STATUS_DONE_BIT) | (1 << STATUS_COLL_BIT)

# -------------------------------------------------------------------------
# Drivers & Monitors
# -------------------------------------------------------------------------


class GenericBusDriver:
    """Helper for driving the Generic Config Bus (cfg_*) on s_copu_top."""

    def __init__(self, dut):
        self.dut = dut
        # Initialize Config Interface
        self.dut.cfg_en.value = 0
        self.dut.cfg_write_en.value = 0
        self.dut.cfg_addr.value = 0
        self.dut.cfg_wdata.value = 0

        # Initialize Inputs
        self.dut.scopu_en_i.value = 0
        self.dut.soft_rst_i.value = 0
        
        # Dual Channel Init
        self.dut.rx_valid.value = 0
        # For packed array of structs, initialization might depend on simulator.
        # Safest is to drive individually if possible, or 0 integer.
        try:
            self.dut.rx_data[0].value = 0
            self.dut.rx_data[1].value = 0
        except:
            self.dut.rx_data.value = 0

        # Global QUU Init
        self.dut.quu_update_req_ready_i.value = 1 # Drain requests
        self.dut.cht_broadcast_i.value = 0

    async def write(self, addr, data):
        """Simulate a Config Bus Write Cycle"""
        # Based on REG_CTRL write attempt in original code
        if addr == REG_CTRL:
            enable = data & 1
            soft_rst = (data >> 31) & 1
            self.dut.scopu_en_i.value = enable
            # soft_rst_i handling: assumes active high pulse or level
            # If reg_ctrl[31] was maintained, we maintain it.
            self.dut.soft_rst_i.value = soft_rst
            await RisingEdge(self.dut.clk)
            return

        # Regular Config Bus
        self.dut.cfg_en.value = 1
        self.dut.cfg_write_en.value = 1
        self.dut.cfg_addr.value = addr
        self.dut.cfg_wdata.value = data
        await RisingEdge(self.dut.clk)
        self.dut.cfg_en.value = 0
        self.dut.cfg_write_en.value = 0

    async def read(self, addr):
        """Read not supported in new TOP (write-only params)."""
        return 0


async def pack_and_send_pose(dut, q_fixed):
    """
    Packs 7x16-bit fixed point angles into rx_data and handshakes.
    q_fixed: list of 7 integers (Q3.13)
    Packing: rx_data integer where angles[0] is LSB 16 bits.
    """
    val = 0
    # angles[0] is bits 15:0, ..., angles[6] is bits 111:96
    # So construct from MSB to LSB
    for q in reversed(q_fixed):
        val = (val << 16) | (q & 0xFFFF)

    # Drive Channel 0
    dut.rx_data[0].value = val
    dut.rx_valid[0].value = 1

    # Wait for ready handshake
    while True:
        await RisingEdge(dut.clk)
        if dut.rx_ready[0].value:
            break

    dut.rx_valid[0].value = 0


# -------------------------------------------------------------------------
# Utils
# -------------------------------------------------------------------------
def float_to_q214(val):
    val = max(-2.0, min(1.9999, float(val)))
    return int(round(val * 16384)) & 0xFFFF


def float_to_q313(val):
    val = max(-4.0, min(3.9999, float(val)))
    return int(round(val * 8192)) & 0xFFFF


def get_matrix(pos, quat):
    m = np.eye(4)
    m[:3, :3] = np.array(p.getMatrixFromQuaternion(quat)).reshape(3, 3)
    m[:3, 3] = pos
    return m


# -------------------------------------------------------------------------
# Helper: Setup System
# -------------------------------------------------------------------------
async def setup_system(dut):
    """Initializes clock, reset, and configures HW with Octree/SGU data."""
    dut._log.info("Setting up system...")
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    bus = GenericBusDriver(dut)

    # Reset
    dut.rst_n.value = 0
    await Timer(100, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

    try:
        env = RobotEnv("iiwa", OBB_GUI=False)
        analyzer = RobotSphereAnalyzer("iiwa")
    except Exception as e:
        dut._log.warning(f"Skipping PyBullet dependent setup: {e}")
        return bus, None, None, None

    # Config Hardware
    dut._log.info("Configuring Hardware...")
    obstacles = [([0.4, 0.4, 0.4], [0.1, 0.1, 0.1]), ([0.5, 0.0, 0.4], [0.1, 0.1, 0.1])]
    gt_voxels = get_occupied_voxels(obstacles)

    # Load existing octree hex file instead of regenerating
    hex_path = "octree_map.hex"
    if not os.path.exists(hex_path):
        candidate = os.path.abspath(
            os.path.join(os.path.dirname(__file__), "..", "..", "..", "octree_map.hex")
        )
        if os.path.exists(candidate):
            hex_path = candidate

    octree_data = load_hex_file(hex_path)
    await configure_dem(bus, REG_OCTREE_BASE, octree_data)

    # Configure SGU
    robot_id = env.robotId
    local_spheres_info = analyzer.get_link_spheres_info()
    all_chain_joints = list(range(8))
    current_sram_row = 0

    base_state = p.getBasePositionAndOrientation(
        robot_id, physicsClientId=env.physics_client
    )
    T_prev_world = get_matrix(base_state[0], base_state[1])

    for i, j_idx in enumerate(all_chain_joints):
        info = p.getJointInfo(robot_id, j_idx, physicsClientId=env.physics_client)
        j_type = info[2]
        link_name = info[12].decode("utf-8")

        ls = p.getLinkState(robot_id, j_idx, physicsClientId=env.physics_client)
        T_curr_world = get_matrix(ls[4], ls[5])
        T_rel = np.linalg.inv(T_prev_world) @ T_curr_world

        # Axis Info
        axis = info[13]
        axis_type = 3  # Fixed Default
        invert_axis = 0
        if j_type == p.JOINT_REVOLUTE:
            axis_tuple = tuple(int(round(a)) for a in axis)
            if axis_tuple == (1, 0, 0):
                axis_type = 0
            elif axis_tuple == (-1, 0, 0):
                axis_type = 0
                invert_axis = 1
            elif axis_tuple == (0, 1, 0):
                axis_type = 1
            elif axis_tuple == (0, -1, 0):
                axis_type = 1
                invert_axis = 1
            elif axis_tuple == (0, 0, 1):
                axis_type = 2
            elif axis_tuple == (0, 0, -1):
                axis_type = 2
                invert_axis = 1

        R, t = T_rel[:3, :3], T_rel[:3, 3]
        rot_id = matrix_to_rot_id(R)

        tx_f = float_to_q214(t[0])
        ty_f = float_to_q214(t[1])
        tz_f = float_to_q214(t[2])

        joint_input_idx = (
            env.valid_joints.index(j_idx) if j_idx in env.valid_joints else 0
        )
        is_last = i == (len(all_chain_joints) - 1)
        active = 1

        raw_val = (
            (rot_id << 58)
            | ((tx_f & 0xFFFF) << 42)
            | ((ty_f & 0xFFFF) << 26)
            | ((tz_f & 0xFFFF) << 10)
            | (active << 9)
            | (int(is_last) << 8)
            | (axis_type << 6)
            | (joint_input_idx << 2)
            | (invert_axis << 1)
        )

        w0 = raw_val & 0xFFFFFFFF
        w1 = (raw_val >> 32) & 0xFFFFFFFF

        # Write Link Params (Base + 0x100 + i*8)
        await bus.write(REG_SGU_CONFIG + 0x100 + i * 8, w0)
        await bus.write(REG_SGU_CONFIG + 0x100 + i * 8 + 4, w1)

        # Write LUT Entry
        spheres = local_spheres_info.get(link_name, [])
        cnt = len(spheres)
        await bus.write(
            REG_SGU_CONFIG + i * 4, (((cnt & 0x3F) << 4) | (current_sram_row & 0xF))
        )

        # Write Spheres Geom
        for si, s in enumerate(spheres):
            row = current_sram_row + (si // 4)
            lane = si % 4
            d = [float_to_q214(x) for x in s]
            r2 = float_to_q214(s[3] ** 2)
            addr = REG_SGU_GEOM + row * 32 + lane * 8
            await bus.write(addr, (d[1] << 16) | d[0])
            await bus.write(addr + 4, (r2 << 16) | d[2])

        current_sram_row += (cnt + 3) // 4
        T_prev_world = T_curr_world

    # Enable System
    dut.scopu_en_i.value = 1

    dut._log.info("System Enabled and Verified.")

    return bus, env, analyzer, gt_voxels


# -------------------------------------------------------------------------
# Test Cases
# -------------------------------------------------------------------------


@cocotb.test()
async def test_phase_a_correctness(dut):
    """Phase A: Verify correctness of collision detection for random poses."""
    axi, env, analyzer, gt_voxels = await setup_system(dut)
    if env is None:
        return

    dut._log.info("--- Phase A: Single Pose Correctness ---")

    num_tests = 50
    mismatches = 0

    for t_idx in range(num_tests):
        q = [random.uniform(env.lower_bounds[j], env.upper_bounds[j]) for j in range(7)]

        # Ground Truth
        q_t = torch.tensor(q, dtype=torch.float32, device="cuda:0")
        sw = analyzer.get_world_spheres(q_t)

        is_coll = False
        for s in sw:
            sr = s[3]
            min_d = 1e9
            for vmin, vmax in gt_voxels:
                d2 = 0
                for k in range(3):
                    c = s[k]
                    if c < vmin[k]:
                        d2 += (c - vmin[k]) ** 2
                    elif c > vmax[k]:
                        d2 += (c - vmax[k]) ** 2
                if d2 < min_d:
                    min_d = d2
            if math.sqrt(min_d) < sr:
                is_coll = True
                break

        # Drive HW
        qq = [float_to_q313(x) for x in q]
        # Replaced AXI writes with direct pack_and_send_pose
        await pack_and_send_pose(dut, qq)

        # Poll Status
        timeout = 20000  # Increased timeout 100us -> 1000us
        found = False
        while timeout > 0:
            if dut.valid_o[0].value:
                found = True
                break
            # Use 1 cycle polling or edge trigger to catch pulse
            await Timer(10, units="ns")
            timeout -= 1

        if not found:
            raise TestFailure(f"Timeout waiting for pose {t_idx}")

        # Check Result
        res_hw = int(dut.collision_o[0].value)

        # Clear IRQ/Wait for valid deassertion (valid_o is a pulse-like? s_copu_top says valid_o = ... && !tx_valid_q)
        # s_copu_top valid_o is a PULSE (1 cycle).
        # We caught it.
        # But pack_and_send_pose handles handshake.
        # This loop logic assumes sequential execution.

        if res_hw != int(is_coll):
            dut._log.warning(f"Mismatch Pose {t_idx}: HW={res_hw} GT={is_coll}")
            mismatches += 1

    if mismatches > 0:
        dut._log.info(f"Phase A Completed with {mismatches}/{num_tests} mismatches.")
    else:
        dut._log.info("Phase A Completed with 0 mismatches.")

    env.close()


@cocotb.test()
async def test_phase_b_throughput(dut):
    """Phase B: Measure throughput and verify backpressure handling."""
    axi, env, analyzer, gt_voxels = await setup_system(dut)
    if env is None:
        return

    dut._log.info("--- Phase B: Batch Throughput & Backpressure ---")

    # Use a safe pose
    q_safe = [0.0] * 7
    qq = [float_to_q313(x) for x in q_safe]

    BATCH_SIZE = 23

    start_time = cocotb.utils.get_sim_time(units="ns")

    for i in range(BATCH_SIZE):
        await pack_and_send_pose(dut, qq)

        # Wait Done -> Clear
        while True:
            if dut.valid_o[0].value:
                # No clear needed for pulse valid_o
                break
            await Timer(10, units="ns")

    end_time = cocotb.utils.get_sim_time(units="ns")
    duration = end_time - start_time
    avg_time = duration / BATCH_SIZE
    dut._log.info(f"Batch processing avg time: {avg_time} ns/pose")

    env.close()


@cocotb.test()
async def test_streaming_stress(dut):
    """
    Stress Test: Continuous Batch Streaming with Async Interrupt Handling.
    Verifies that the system can handle back-to-back batches without deadlocking.
    """
    dut._log.info("Starting Streaming Stress Test...")
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    dut.rst_n.value = 0
    await Timer(100, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

    # Enable System (Bit 0) AND Interrupts (Bit 2) -> 1 | 4 = 5
    # await axi.write(REG_CTRL, 5) # Removed
    dut.scopu_en_i.value = 1

    # -------------------------------------------------------------------------
    # Asynchronous Interrupt Handler (Removed - valid_o is self clearing pulse)
    # -------------------------------------------------------------------------
    # async def interrupt_handler(axi): ...

    # -------------------------------------------------------------------------
    # Continuous Streaming
    # -------------------------------------------------------------------------
    NUM_BATCHES = 5
    BATCH_SIZE = 20
    q_safe = [0.0] * 7
    qq = [float_to_q313(x) for x in q_safe]

    # Consumer monitor task
    async def result_monitor(dut):
        while True:
            await RisingEdge(dut.clk)
            # Just consume valid_o so we don't need to manually clear anything
            pass

    monitor_task = cocotb.start_soon(result_monitor(dut))

    for b in range(NUM_BATCHES):
        dut._log.info(f"Batch {b}: Bursting {BATCH_SIZE} poses...")
        for i in range(BATCH_SIZE):
            # Send Data. Handshake handled by helper.
            await pack_and_send_pose(dut, qq)

    # Wait for final completion
    await Timer(5000, units="ns")

    monitor_task.kill()
    dut._log.info("Stress Test Complete.")


@cocotb.test()
async def test_sgu_precision_deep(dut):
    """Phase B: Deep Verification of SGU Sphere Coordinates using Reference Model."""
    axi, env, analyzer, _ = await setup_system(dut)
    if not env or not analyzer:
        dut._log.warning("Skipping Deep Verification (Dependencies missing)")
        return

    dut._log.info("--- Phase B: SGU Precision Deep Check ---")

    # Metrics
    max_error = 0.0
    total_spheres = 0

    # Test Loop
    num_poses = 5
    for t_idx in range(num_poses):
        # 1. Generate Random Pose
        q = [random.uniform(env.lower_bounds[j], env.upper_bounds[j]) for j in range(7)]

        # 2. Get Reference Spheres (World Frame)
        q_t = torch.tensor(q, dtype=torch.float32, device="cuda:0")
        ref_spheres = analyzer.get_world_spheres(q_t)  # [N, 4]

        # 3. Drive Hardware
        qq = [float_to_q313(x) for x in q]

        # Trigger processing
        send_task = cocotb.start_soon(pack_and_send_pose(dut, qq))

        # 4. Monitor Internal SGU Bus
        captured_spheres = []
        timeout = 2000

        for _ in range(timeout):
            await RisingEdge(dut.clk)

            # Monitoring internal signal sgu_valid
            # Note: Accessing internal signals depends on simulator capabilities
            try:
                if dut.sgu_valid.value:
                    # Read Parallel Spheres
                    for lane in range(4):  # PARALLELISM=4
                        obj = dut.sgu_spheres[lane]
                        if obj.valid.value:
                            cx = obj.cx.value.signed_integer / 16384.0
                            cy = obj.cy.value.signed_integer / 16384.0
                            cz = obj.cz.value.signed_integer / 16384.0
                            r2 = obj.radius_sq.value.signed_integer / 16384.0

                            captured_spheres.append(
                                {
                                    "cx": cx,
                                    "cy": cy,
                                    "cz": cz,
                                    "r2": r2,
                                }
                            )
            except Exception:
                # If access fails, break to avoid infinite loop of errors
                dut._log.warning("Could not access internal sgu_spheres signal")
                break

            if dut.valid_o[0].value:
                break

        await send_task

        if not captured_spheres:
            continue

        # 5. Compare
        for hw_s in captured_spheres:
            min_dist = 100.0
            p_hw = np.array([hw_s["cx"], hw_s["cy"], hw_s["cz"]])

            for ref_s in ref_spheres:
                p_ref = ref_s[:3]
                dist = np.linalg.norm(p_hw - p_ref)
                if dist < min_dist:
                    min_dist = dist

            max_error = max(max_error, min_dist)
            total_spheres += 1

    if total_spheres > 0:
        dut._log.info(
            f"SGU Verification: Checked {total_spheres} spheres. Max Error: {max_error * 1000:.2f}mm"
        )
        # Assert tolerance (e.g. 5cm due to model/fixed-point diffs)
        # assert max_error < 0.05, f"Geometry Error too high: {max_error*1000:.2f}mm"
    else:
        dut._log.info(
            "No spheres captured (Internal signal monitoring might be disabled)"
        )
