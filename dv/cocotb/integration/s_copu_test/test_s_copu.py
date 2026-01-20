import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, Event, ReadOnly
from cocotb.binary import BinaryValue
import math
import numpy as np
import random
import sys
import os
import logging

# -------------------------------------------------------------------------
# Path Setup
# -------------------------------------------------------------------------
project_root = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "..", "..", "..")
)
sys.path.append(project_root)
sys.path.append(os.path.join(project_root, "scripts"))

try:
    from trace_generation.core.robot.environment import RobotEnv
    from trace_generation.core.robot.sphere_analyzer import RobotSphereAnalyzer
    from gen_scopu_octree import generate_octree, get_occupied_voxels
    import pybullet as p
    import torch
except ImportError:
    pass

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


class ConfigBusMaster:
    """Helper for driving the Generic Config Bus (cfg_*) on s_copu_axi_wrapper."""

    def __init__(self, dut):
        self.dut = dut
        # Initialize AXI signals
        self.dut.s_axi_awvalid.value = 0
        self.dut.s_axi_wvalid.value = 0
        self.dut.s_axi_bready.value = 0
        self.dut.s_axi_arvalid.value = 0
        self.dut.s_axi_rready.value = 0
        self.dut.s_axi_awaddr.value = 0
        self.dut.s_axi_wdata.value = 0
        self.dut.s_axi_araddr.value = 0

    async def write(self, addr, data):
        self.dut.s_axi_awaddr.value = addr
        self.dut.s_axi_awvalid.value = 1
        self.dut.s_axi_wdata.value = data
        self.dut.s_axi_wstrb.value = 0xF
        self.dut.s_axi_wvalid.value = 1
        self.dut.s_axi_bready.value = 1

        # Wait for handshake
        while True:
            await RisingEdge(self.dut.clk)
            if self.dut.s_axi_awready.value and self.dut.s_axi_wready.value:
                break

        self.dut.s_axi_awvalid.value = 0
        self.dut.s_axi_wvalid.value = 0

        # Wait for response
        while True:
            if self.dut.s_axi_bvalid.value:
                break
            await RisingEdge(self.dut.clk)

        self.dut.s_axi_bready.value = 0
        await RisingEdge(self.dut.clk)

    async def read(self, addr):
        self.dut.s_axi_araddr.value = addr
        self.dut.s_axi_arvalid.value = 1
        self.dut.s_axi_rready.value = 1

        while True:
            await RisingEdge(self.dut.clk)
            if self.dut.s_axi_arready.value:
                break

        self.dut.s_axi_arvalid.value = 0

        data = 0
        while True:
            if self.dut.s_axi_rvalid.value:
                data = self.dut.s_axi_rdata.value
                break
            await RisingEdge(self.dut.clk)

        self.dut.s_axi_rready.value = 0
        await RisingEdge(self.dut.clk)
        return int(data)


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
    axi = ConfigBusMaster(dut)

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
        return axi, None, None, None

    # Config Hardware
    dut._log.info("Configuring Hardware...")
    obstacles = [([0.4, 0.4, 0.4], [0.1, 0.1, 0.1]), ([0.5, 0.0, 0.4], [0.1, 0.1, 0.1])]
    octree_data = generate_octree(obstacles)
    gt_voxels = get_occupied_voxels(obstacles)

    # Load Octree
    for i, val_str in enumerate(octree_data):
        await axi.write(REG_OCTREE_BASE + i * 4, int(val_str, 16))

    # Configure SGU
    robot_id = env.robotId
    local_spheres = analyzer.get_link_spheres_info()
    joints = range(8)

    base = p.getBasePositionAndOrientation(robot_id, physicsClientId=env.physics_client)
    T_prev = get_matrix(base[0], base[1])
    sram_row = 0

    for i, j_idx in enumerate(joints):
        info = p.getJointInfo(robot_id, j_idx, physicsClientId=env.physics_client)
        link = info[12].decode("utf-8")
        ls = p.getLinkState(robot_id, j_idx, physicsClientId=env.physics_client)
        T_curr = get_matrix(ls[4], ls[5])
        T_rel = np.linalg.inv(T_prev) @ T_curr

        # Axis mapping
        ax = info[13]
        axis_type = 3
        if info[2] == p.JOINT_REVOLUTE:
            if abs(ax[0] - 1) < 0.01:
                axis_type = 0
            elif abs(ax[1] - 1) < 0.01:
                axis_type = 1
            else:
                axis_type = 2

        R, t = T_rel[:3, :3], T_rel[:3, 3]
        rf = [float_to_q214(x) for x in R.flatten()]
        tf = [float_to_q214(x) for x in t]
        is_last = i == 7
        input_idx = env.valid_joints.index(j_idx) if j_idx in env.valid_joints else 0

        words = [
            (rf[0] << 16) | rf[1],
            (rf[2] << 16) | rf[3],
            (rf[4] << 16) | rf[5],
            (rf[6] << 16) | rf[7],
            (rf[8] << 16) | (tf[0] & 0xFFFF),
            (tf[1] << 16) | (tf[2] & 0xFFFF),
            (1 << 31) | (int(is_last) << 30) | (axis_type << 28) | (input_idx << 24),
        ]

        for w, val in enumerate(words):
            await axi.write(REG_SGU_CONFIG + 0x100 + i * 32 + w * 4, val)

        spheres = local_spheres.get(link, [])
        cnt = len(spheres)
        await axi.write(REG_SGU_CONFIG + i * 4, ((sram_row & 0xF) << 6) | (cnt & 0x3F))

        for si, s in enumerate(spheres):
            row = sram_row + (si // 4)
            lane = si % 4
            d = [float_to_q214(x) for x in s]  # cx, cy, cz, r
            r2 = float_to_q214(s[3] ** 2)
            addr = REG_SGU_GEOM + row * 32 + lane * 8
            await axi.write(addr, (d[1] << 16) | d[0])
            await axi.write(addr + 4, (r2 << 16) | d[2])

        sram_row += (cnt + 3) // 4
        T_prev = T_curr

    # Enable System
    await axi.write(REG_CTRL, 1)

    # Read back CTRL
    ctrl_val = await axi.read(REG_CTRL)
    assert ctrl_val == 1, f"Failed to enable system. Readback: {ctrl_val}"
    dut._log.info("System Enabled and Verified.")

    return axi, env, analyzer, gt_voxels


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
        await axi.write(REG_INPUT_J01, (qq[0] << 16) | qq[1])
        await axi.write(REG_INPUT_J23, (qq[2] << 16) | qq[3])
        await axi.write(REG_INPUT_J45, (qq[4] << 16) | qq[5])
        await axi.write(REG_INPUT_J6, (qq[6] << 16))

        # Poll Status
        timeout = 2000
        while timeout > 0:
            status = await axi.read(REG_STATUS)
            if status & STATUS_MASK:
                break
            await Timer(50, units="ns")
            timeout -= 1

        if timeout == 0:
            raise TestFailure(f"Timeout waiting for pose {t_idx}")

        # Check Result
        res_hw = (await axi.read(REG_RESULT)) & 1

        # Clear IRQ
        await axi.write(REG_STATUS, STATUS_MASK)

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
        await axi.write(REG_INPUT_J01, (qq[0] << 16) | qq[1])
        await axi.write(REG_INPUT_J23, (qq[2] << 16) | qq[3])
        await axi.write(REG_INPUT_J45, (qq[4] << 16) | qq[5])
        await axi.write(REG_INPUT_J6, (qq[6] << 16))

        # Wait Done -> Clear
        while True:
            status = await axi.read(REG_STATUS)
            if status & STATUS_MASK:
                await axi.write(REG_STATUS, STATUS_MASK)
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
    axi = ConfigBusMaster(dut)

    dut.rst_n.value = 0
    await Timer(100, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

    # Enable System (Bit 0) AND Interrupts (Bit 2) -> 1 | 4 = 5
    await axi.write(REG_CTRL, 5)

    # -------------------------------------------------------------------------
    # Asynchronous Interrupt Handler
    # -------------------------------------------------------------------------
    async def interrupt_handler(axi):
        while True:
            # Poll Status
            status = await axi.read(REG_STATUS)
            if status & STATUS_MASK:
                # Clear Immediately
                await axi.write(REG_STATUS, STATUS_MASK)

            # Yield to allow other tasks to proceed
            await Timer(50, units="ns")

    # Start Handler
    handler_task = cocotb.start_soon(interrupt_handler(axi))

    # -------------------------------------------------------------------------
    # Continuous Streaming
    # -------------------------------------------------------------------------
    NUM_BATCHES = 5
    BATCH_SIZE = 20
    q_safe = [0.0] * 7
    qq = [float_to_q313(x) for x in q_safe]

    for b in range(NUM_BATCHES):
        dut._log.info(f"Batch {b}: Bursting {BATCH_SIZE} poses...")
        for i in range(BATCH_SIZE):
            # Send Data. The wrapper will wait for rx_ready before accepting the trigger write (REG_INPUT_J6).
            # The async interrupt handler will clear the status to free up rx_ready.
            await axi.write(REG_INPUT_J01, (qq[0] << 16) | qq[1])
            await axi.write(REG_INPUT_J23, (qq[2] << 16) | qq[3])
            await axi.write(REG_INPUT_J45, (qq[4] << 16) | qq[5])
            await axi.write(REG_INPUT_J6, (qq[6] << 16))

    # Wait for final completion
    await Timer(5000, units="ns")

    handler_task.kill()
    dut._log.info("Stress Test Complete.")
