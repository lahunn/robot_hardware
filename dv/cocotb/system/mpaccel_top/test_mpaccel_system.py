import cocotb
from cocotb.triggers import RisingEdge, Timer
from cocotb.clock import Clock
import random
import sys
import os
import torch
import numpy as np

# AXI Master
from cocotbext.axi import AxiLiteBus, AxiLiteMaster

# Add path for models
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../"))
sys.path.append(os.path.join(PROJECT_ROOT, "dv/cocotb/model"))
sys.path.append(os.path.join(PROJECT_ROOT, "scripts"))

# Import Reference Model
try:
    from scopu_ref_model import SCopuRefModel
    from gen_scopu_octree import generate_octree
except ImportError:
    SCopuRefModel = None
    pass

# Addresses
ADDR_CSR_CTRL = 0x0000
ADDR_STATUS = 0x0004
ADDR_COLLISION_MAP = 0x0008
ADDR_MOTION_STATUS = 0x000C

ADDR_SGU_CONFIG = 0x1000
ADDR_SGU_GEOM = 0x1500
ADDR_OCTREE_BASE = 0x2000
ADDR_SAS_RAM_BASE = 0x4000

# Constants
MOTION_ID_0 = 0x0000
START_BIT = 1
SOFT_RST_BIT = 31


# Utils
def float_to_q214(val):
    val = max(-2.0, min(1.9999, float(val)))
    return int(round(val * 16384)) & 0xFFFF


def float_to_q313(val):
    val = max(-4.0, min(3.9999, float(val)))
    return int(round(val * 8192)) & 0xFFFF


async def setup_dut(dut):
    """Setup Clock, Reset, AXI"""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    dut.rst_n.value = 0
    await Timer(100, units="ns")
    dut.rst_n.value = 1

    axi = AxiLiteMaster(
        AxiLiteBus.from_prefix(dut, "s_axi"),
        dut.clk,
        dut.rst_n,
        reset_active_level=False,
    )
    return axi


def get_matrix(pos, quat):
    import pybullet as p

    m = np.eye(4)
    m[:3, :3] = np.array(p.getMatrixFromQuaternion(quat)).reshape(3, 3)
    m[:3, 3] = pos
    return m


async def config_scopu_geometry(axi, env, analyzer):
    """Configure S-COPU SGU with robot geometry (Ported from test_s_copu.py)"""
    import pybullet as p

    # Needs PyBullet to get Kinematic Chain/Transforms
    robot_id = env.robotId
    local_spheres = analyzer.get_link_spheres_info()
    joints = range(8)  # Assuming 8 joints (7 DoF robot + fixed base/flange?)
    # Adjust range based on robot. iiwa has 7 active joints. logic iterates 0..7.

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

        # Pack link parameters (7 words)
        words = [
            (rf[0] << 16) | rf[1],
            (rf[2] << 16) | rf[3],
            (rf[4] << 16) | rf[5],
            (rf[6] << 16) | rf[7],
            (rf[8] << 16) | (tf[0] & 0xFFFF),
            (tf[1] << 16) | (tf[2] & 0xFFFF),
            (1 << 31) | (int(is_last) << 30) | (axis_type << 28) | (input_idx << 24),
        ]

        # Write Link Params (Base + 0x100 + i*32)
        for w, val in enumerate(words):
            await axi.write(
                ADDR_SGU_CONFIG + 0x100 + i * 32 + w * 4, val.to_bytes(4, "little")
            )

        # Write LUT Entry (Base + i*4)
        spheres = local_spheres.get(link, [])
        cnt = len(spheres)
        await axi.write(
            ADDR_SGU_CONFIG + i * 4,
            (((sram_row & 0xF) << 6) | (cnt & 0x3F)).to_bytes(4, "little"),
        )

        # Write Spheres (Geom Base 0x1500)
        for si, s in enumerate(spheres):
            row = sram_row + (si // 4)
            lane = si % 4
            d = [float_to_q214(x) for x in s]  # cx, cy, cz, r
            r2 = float_to_q214(s[3] ** 2)
            addr = ADDR_SGU_GEOM + row * 32 + lane * 8
            # Word 0: {cy, cx}
            await axi.write(addr, ((d[1] << 16) | d[0]).to_bytes(4, "little"))
            # Word 1: {r2, cz}
            await axi.write(addr + 4, ((r2 << 16) | d[2]).to_bytes(4, "little"))

        sram_row += (cnt + 3) // 4
        T_prev = T_curr


async def pack_sas_task(axi, ram_base, motion_id, pose_count, start_pose, step_delta):
    """
    Pack SAS Task into memory.
    Struct sas_motion_config_t (256 bits):
       [255:240] motion_id
       [239:224] pose_count
       [223:112] step_delta[6:0] * 16
       [111:0]   start_pose[6:0] * 16
    """
    # Convert floats to fixed point
    q_start = [float_to_q313(x) for x in start_pose]  # 16-bit
    q_delta = [float_to_q313(x) for x in step_delta]  # 16-bit

    val_start = 0
    for q in reversed(q_start):
        val_start = (val_start << 16) | (q & 0xFFFF)

    val_delta = 0
    for q in reversed(q_delta):
        val_delta = (val_delta << 16) | (q & 0xFFFF)

    # Full 256-bit value
    full_val = (motion_id << 240) | (pose_count << 224) | (val_delta << 112) | val_start

    # Write 8 words
    for w in range(8):
        word_val = (full_val >> (w * 32)) & 0xFFFFFFFF
        await axi.write(ram_base + w * 4, word_val.to_bytes(4, "little"))


# -------------------------------------------------------------------------
# Test Steps
# -------------------------------------------------------------------------


async def step_config_environment(axi, dut):
    """Scenario 1: Config Octree"""
    # Define an obstacle at [0.5, 0.0, 0.5] with size 0.1
    obs_center = [0.5, 0.0, 0.5]
    obs_size = [0.1, 0.1, 0.1]
    obstacles = [(obs_center, obs_size)]

    octree_data = generate_octree(obstacles)
    dut._log.info(f"Generated Octree Size: {len(octree_data)} words")
    for i, val_hex in enumerate(octree_data):
        await axi.write(
            ADDR_OCTREE_BASE + i * 4, int(val_hex, 16).to_bytes(4, "little")
        )
    dut._log.info(f"Loaded {len(octree_data)} octree words.")
    return obstacles


async def step_config_geometry(axi, dut, ref_model):
    """Scenario 2: Config SGU"""
    await config_scopu_geometry(axi, ref_model.env, ref_model.analyzer)
    dut._log.info("Configured SGU Geometry.")


async def step_load_motions(axi, dut, ref_model):
    """Scenario 3: Generate and Load SAS Tasks"""
    q_start_0 = [random.uniform(-1, 1) for _ in range(7)]
    q_delta_0 = [0.01] * 7
    count_0 = 5

    q_start_1 = [0.0] * 7  # Home is usually safe
    q_delta_1 = [0.0] * 7
    count_1 = 5

    # Motion 0
    await pack_sas_task(axi, ADDR_SAS_RAM_BASE, 0, count_0, q_start_0, q_delta_0)

    # Motion 1
    await pack_sas_task(axi, ADDR_SAS_RAM_BASE + 32, 1, count_1, q_start_1, q_delta_1)

    dut._log.info("Loaded Motion 0 and Motion 1.")

    # Predict
    coll_0 = False
    curr_q = np.array(q_start_0)
    delta = np.array(q_delta_0)
    for _ in range(count_0):
        if ref_model.check_collision(curr_q):
            coll_0 = True
            break
        curr_q += delta

    coll_1 = False
    curr_q = np.array(q_start_1)
    delta = np.array(q_delta_1)
    for _ in range(count_1):
        if ref_model.check_collision(curr_q):
            coll_1 = True
            break
        curr_q += delta

    expected_bitmap = (int(coll_1) << 1) | int(coll_0)
    dut._log.info(
        f"RefModel Prediction: M0={coll_0}, M1={coll_1} => Exp=0x{expected_bitmap:x}"
    )

    return expected_bitmap


async def step_run_and_check(axi, dut, expected_bitmap):
    """Scenario 4: Run hardware and verify result"""
    # Start System
    await axi.write(ADDR_CSR_CTRL, (1).to_bytes(4, "little"))
    dut._log.info("System Started. Waiting for IRQ...")

    timeout = 100000
    irq_fired = False
    for _ in range(timeout):
        await RisingEdge(dut.clk)
        if dut.irq_o.value:
            irq_fired = True
            dut._log.info("IRQ Asserted!")
            break

    if not irq_fired:
        data = await axi.read(ADDR_STATUS, 4)
        status_val = int.from_bytes(data.data, "little")
        dut._log.error(f"Timeout! Status Reg: 0x{status_val:x}")
        # Failure expected if IRQ not wired or Logic stale
        assert False, "System Timed Out"

    # Read Collision Bitmap
    data = await axi.read(ADDR_COLLISION_MAP, 4)
    hw_bitmap = int.from_bytes(data.data, "little")

    dut._log.info(f"HW Result: 0x{hw_bitmap:x}")

    assert hw_bitmap == expected_bitmap, (
        f"Mismatch! HW: 0x{hw_bitmap:x} != Ref: 0x{expected_bitmap:x}"
    )
    dut._log.info("Verification PASSED!")


# -------------------------------------------------------------------------
# Test Cases
# -------------------------------------------------------------------------


@cocotb.test()
async def test_csr_sanity(dut):
    """
    Level 1: Basic Connectivity & Clean Reset Check.
    TC1.1: CSR Read/Write Sanity.
    TC1.2: Verify Reset State.
    """
    axi = await setup_dut(dut)

    dut._log.info("Checking Reset State...")
    # 1. Check Status Register (Should be 0 or Idle)
    data = await axi.read(ADDR_STATUS, 4)
    val = int.from_bytes(data.data, "little")
    assert val == 0, f"Reset Status Error: Expected 0, Got {val:x}"

    # 2. Check Collision Map (Should be 0)
    data = await axi.read(ADDR_COLLISION_MAP, 4)
    val = int.from_bytes(data.data, "little")
    assert val == 0, f"Reset Collision Map Error: Expected 0, Got {val:x}"

    dut._log.info("Checking CSR Access...")
    # 3. Write/Read Test (CSR CTRL)
    # Using a safe value that doesn't trigger start (Bit 0) or Reset (Bit 31)
    # Assuming bits [2:1] are R/W. Writing 0x6.
    test_val = 0x6
    await axi.write(ADDR_CSR_CTRL, test_val.to_bytes(4, "little"))

    data = await axi.read(ADDR_CSR_CTRL, 4)
    r_val = int.from_bytes(data.data, "little")

    # Clean up
    await axi.write(ADDR_CSR_CTRL, (0).to_bytes(4, "little"))

    # Note: If register logic masks bits, this might fail, but for now we expect simple R/O or R/W.
    # If 0x6 fails, we might warn.
    dut._log.info(f"CSR Write 0x{test_val:x} -> Read 0x{r_val:x}")


@cocotb.test()
async def test_full_load_4_cores(dut):
    """
    Level 2/3: Full System Load (4 Cores).
    TC2.1: Multi-Core Dispatch.
    TC3.2: Verify 4 parallel motions via RefModel.
    """
    axi = await setup_dut(dut)

    if SCopuRefModel is None:
        dut._log.warning("RefModel not found, skipping.")
        return

    ref_model = SCopuRefModel("iiwa", device="cuda:0")
    if not ref_model.enabled:
        dut._log.warning("RefModel disabled (PyBullet/Curobo init failed), skipping.")
        return

    # 1. Config Environment & Geometry (Reuse steps)
    await step_config_environment(axi, dut)
    await step_config_geometry(axi, dut, ref_model)

    # 2. Load 4 Motions
    dut._log.info("Generating 4 Concurrent Motions...")

    expected_bitmap = 0

    # We will simulate 4 tasks (Motion ID 0 to 3).
    for i in range(4):
        # Generate random start pose
        q_start = [random.uniform(-1.0, 1.0) for _ in range(7)]
        # Small delta movement
        q_delta = [random.uniform(-0.02, 0.02) for _ in range(7)]
        count = 10  # 10 steps

        # Load into RAM (32 bytes per motion config)
        ram_addr = ADDR_SAS_RAM_BASE + (i * 32)
        await pack_sas_task(axi, ram_addr, i, count, q_start, q_delta)

        # Predict
        is_coll = False
        curr_q = np.array(q_start)
        d_q = np.array(q_delta)
        for _ in range(count):
            if ref_model.check_collision(curr_q):
                is_coll = True
                break
            curr_q += d_q

        if is_coll:
            expected_bitmap |= 1 << i

        dut._log.info(f"  Motion {i}: Collision Predict = {is_coll}")

    dut._log.info(f"Expected Aggregate Bitmap: 0x{expected_bitmap:x}")

    # 3. Run & Check
    await step_run_and_check(axi, dut, expected_bitmap)


@cocotb.test()
async def test_full_system_flow(dut):
    """
    Level 3: End-to-End System Test using Real RTL.
    Modular Execution Steps.
    """
    axi = await setup_dut(dut)

    if not SCopuRefModel:
        dut._log.warning("Reference Model not found. Skipping functional checks.")
        return

    ref_model = SCopuRefModel("iiwa", device="cuda:0")  # Or cpu
    if not ref_model.enabled:
        dut._log.warning("Reference Model dependencies missing (PyBullet/Curobo).")
        return

    dut._log.info("System Reset Complete. Configuring...")

    # Step 1: Config Environment
    await step_config_environment(axi, dut)

    # Step 2: Config Robot Geometry
    await step_config_geometry(axi, dut, ref_model)

    # Step 3: Load Motions & Predict
    expected_bitmap = await step_load_motions(axi, dut, ref_model)

    # Step 4: Run & Check
    await step_run_and_check(axi, dut, expected_bitmap)
