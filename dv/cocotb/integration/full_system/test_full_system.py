import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import math
import numpy as np
import random
import sys
import os
import logging
import torch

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
except ImportError:
    pass

# -------------------------------------------------------------------------
# Register Map
# -------------------------------------------------------------------------
REG_CTRL = 0x0000
REG_STATUS = 0x0004
REG_SGU_CONFIG_BASE = 0x1000
REG_SGU_GEOM_BASE = 0x1500
REG_OCTREE_BASE = 0x2000

REG_SAS_META_BASE = 0x5000
REG_SAS_CMD = 0x5040
REG_SAS_RESET = 0x5044
REG_SAS_RPU = 0x5050


# -------------------------------------------------------------------------
# Utilities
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
# SAS & Robot Driver
# -------------------------------------------------------------------------
class SASFullSystemTester:
    def __init__(self, dut):
        self.dut = dut
        self.log = dut._log
        self.env = None
        self.analyzer = None
        self.gt_voxels = []

    async def reset_hardware(self):
        self.log.info("Driving hardware reset...")
        self.dut.rst_n.value = 0
        await Timer(100, units="ns")
        self.dut.rst_n.value = 1
        await RisingEdge(self.dut.clk)
        self.log.info("Reset sequence complete.")

    async def setup_robot(self, robot_name="iiwa"):
        self.log.info(f"Setting up Robot Environment: {robot_name}")
        await self.reset_hardware()
        self.env = RobotEnv(robot_name, OBB_GUI=False)
        self.analyzer = RobotSphereAnalyzer(robot_name, device="cuda:0")

        # 0. Enable Cores FIRST to release soft reset (Bit 0: Enable, Bit 2: IRQ_EN)
        # New Mapping: [0] SAS_EN, [1] SCOPU_EN, [2] SOFT_RST, [3] IRQ_EN
        await self.write_reg(REG_CTRL, 4) # Assert Soft Reset
        await Timer(100, units="ns")
        await self.write_reg(REG_CTRL, 11) # Release Reset, Enable SAS+SCOPU+IRQ
        await Timer(100, units="ns")

        # Define some obstacles (Must fit in 256 nodes for HW limitation!)
        # Found via scripts/find_compact_obstacles.py
        obstacles = [
            (
                [0.5293180758198419, 0.3150879315719369, 0.5598957278697789],
                [0.11885897807741158, 0.07028098115584125, 0.0899201212214176],
            ),
            (
                [0.6951441453860552, 0.07861993336339132, 0.4585509449489808],
                [0.14848211445151188, 0.12227985792907144, 0.1265515045252823],
            ),
        ]
        self.gt_voxels = get_occupied_voxels(obstacles)
        octree_data = generate_octree(obstacles)

        # 1. Load Octree to all instances
        for i, val_str in enumerate(octree_data):
            await self.write_reg(REG_OCTREE_BASE + i * 4, int(val_str, 16))

        # 2. Configure SGU (FK + Geometry)
        robot_id = self.env.robotId
        local_spheres = self.analyzer.get_link_spheres_info()
        joints = range(8)

        base = p.getBasePositionAndOrientation(
            robot_id, physicsClientId=self.env.physics_client
        )
        T_prev = get_matrix(base[0], base[1])
        sram_row = 0

        for i, j_idx in enumerate(joints):
            info = p.getJointInfo(
                robot_id, j_idx, physicsClientId=self.env.physics_client
            )
            link_name = info[12].decode("utf-8")
            ls = p.getLinkState(
                robot_id, j_idx, physicsClientId=self.env.physics_client
            )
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
            input_idx = (
                self.env.valid_joints.index(j_idx)
                if j_idx in self.env.valid_joints
                else 0
            )

            # Pack Link Params (7 words)
            words = [
                (rf[0] << 16) | rf[1],
                (rf[2] << 16) | rf[3],
                (rf[4] << 16) | rf[5],
                (rf[6] << 16) | rf[7],
                (rf[8] << 16) | (tf[0] & 0xFFFF),
                (tf[1] << 16) | (tf[2] & 0xFFFF),
                (1 << 31)
                | (int(is_last) << 30)
                | (axis_type << 28)
                | (input_idx << 24),
            ]

            # Write Link Params (Base 0x1100)
            for w, val in enumerate(words):
                await self.write_reg(REG_SGU_CONFIG_BASE + 0x100 + i * 32 + w * 4, val)

            # Configure Spheres for this link
            spheres = local_spheres.get(link_name, [])
            cnt = len(spheres)
            # LLUT: start_row[9:6], count[5:0]
            await self.write_reg(
                REG_SGU_CONFIG_BASE + i * 4, ((sram_row & 0xF) << 6) | (cnt & 0x3F)
            )

            # Commit 4 spheres at a time (8 words per SRAM row)
            for chunk_idx in range(0, cnt, 4):
                row = sram_row + (chunk_idx // 4)
                for si in range(4):
                    sphere_idx = chunk_idx + si
                    if sphere_idx < cnt:
                        s = spheres[sphere_idx]
                        d = [float_to_q214(x) for x in s]  # cx, cy, cz, r
                        r2 = float_to_q214(s[3] ** 2)

                        lane = si
                        base_addr = REG_SGU_GEOM_BASE + row * 32 + lane * 8
                        await self.write_reg(base_addr, (d[1] << 16) | d[0])
                        # Offset 7 detection: base_addr + 4 must hit row*32 + 28
                        await self.write_reg(base_addr + 4, (r2 << 16) | d[2])
                    else:
                        # Padding for incomplete rows to trigger offset 7
                        lane = si
                        base_addr = REG_SGU_GEOM_BASE + row * 32 + lane * 8
                        await self.write_reg(base_addr, 0)
                        await self.write_reg(base_addr + 4, 0)

            sram_row += (cnt + 3) // 4
            T_prev = T_curr

        self.log.info("Robot configuration loaded.")

    async def write_reg(self, addr, data):
        self.dut.cfg_addr.value = addr
        self.dut.cfg_wdata.value = data
        self.dut.cfg_we.value = 1
        await RisingEdge(self.dut.clk)
        self.dut.cfg_we.value = 0

    async def read_reg(self, addr):
        self.dut.cfg_addr.value = addr
        self.dut.cfg_we.value = 0
        await Timer(1, units="ns")
        return int(self.dut.cfg_rdata.value)

    def get_golden_result(self, joint_angles):
        """Python Golden Model for collision detection."""
        q_t = torch.tensor(joint_angles, dtype=torch.float32, device="cuda:0")
        sw = self.analyzer.get_world_spheres(q_t)
        for s in sw:
            sr = s[3]
            for vmin, vmax in self.gt_voxels:
                d2 = 0
                for k in range(3):
                    if s[k] < vmin[k]:
                        d2 += (s[k] - vmin[k]) ** 2
                    elif s[k] > vmax[k]:
                        d2 += (s[k] - vmax[k]) ** 2
                if math.sqrt(d2) < sr:
                    return True
        return False

    async def run_batch(self, motions):
        """
        motions: list of lists of joint angles.
        """
        await self.write_reg(REG_SAS_RESET, 1)

        all_flat_poses = []
        expected_results = []
        start_ptr = 0

        for i, path in enumerate(motions):
            count = len(path)
            # Convert to HW format (packed 112-bit)
            for q in path:
                qq = [float_to_q313(x) for x in q]
                val = 0
                for idx, angle in enumerate(qq):
                    val |= (angle & 0xFFFF) << (16 * idx)
                all_flat_poses.append(val)

            await self.write_reg(
                REG_SAS_META_BASE + i * 4, (i << 24) | (start_ptr << 14) | (count << 8)
            )

            is_coll = False
            for q in path:
                if self.get_golden_result(q):
                    is_coll = True
                    break
            expected_results.append(is_coll)
            start_ptr += count

        for p_val in all_flat_poses:
            self.dut.rx_data.value = p_val
            self.dut.rx_valid.value = 1
            await RisingEdge(self.dut.clk)
        self.dut.rx_valid.value = 0

        # Wait for all S-COPUs to be ready
        self.log.info("Waiting for S-COPU Ready...")
        for i in range(4):
            timeout = 100
            while timeout > 0:
                try:
                    if self.dut.gen_scopu_instances[i].u_scopu.rx_ready.value == 1:
                        break
                except:
                    pass
                await RisingEdge(self.dut.clk)
                timeout -= 1
            if timeout == 0:
                self.log.error(f"S-COPU instance {i} is NOT READY (rx_ready=0)")

        # Debug: Monitor Internal Signals
        async def internal_mon():
            for _ in range(1000):
                await RisingEdge(self.dut.clk)
                try:
                    qg_vld = int(self.dut.u_query_gen.sgu_valid_o.value)
                    qg_rdy = int(self.dut.u_query_gen.sgu_ready_i.value)
                    if qg_vld:
                        self.log.info(
                            f"[MON] QG Valid bits: {bin(qg_vld)}, Ready bits: {bin(qg_rdy)}"
                        )
                except:
                    pass

        cocotb.start_soon(internal_mon())

        # Start
        start_ns = cocotb.utils.get_sim_time(units="ns")
        await self.write_reg(REG_SAS_CMD, 1)

        # Wait for IRQ
        timeout = 5000
        while timeout > 0 and not self.dut.irq_o.value:
            await RisingEdge(self.dut.clk)
            timeout -= 1

        end_ns = cocotb.utils.get_sim_time(units="ns")
        cycles = (end_ns - start_ns) / 10

        # Read RPU
        rpu_res = await self.read_reg(REG_SAS_RPU)

        return rpu_res, expected_results, cycles


# -------------------------------------------------------------------------
# Test Cases
# -------------------------------------------------------------------------

@cocotb.test()
async def test_sas_robot_regression(dut):
    """验证机器人真实姿态下的 SAS 调度准确性"""
    tester = SASFullSystemTester(dut)
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await tester.setup_robot("iiwa")

    # 生成 4 个随机运动路径，每个路径 8 个姿态
    motions = []
    for _ in range(4):
        path = [[random.uniform(tester.env.lower_bounds[j], tester.env.upper_bounds[j]) for j in range(7)] for _ in range(8)]
        motions.append(path)

    rpu_val, expected, cycles = await tester.run_batch(motions)

    dut._log.info(f"Batch completed in {cycles} cycles.")
    for i in range(4):
        hw_coll = (rpu_val >> i) & 1
        gt_coll = int(expected[i])
        dut._log.info(f"Motion {i}: HW={hw_coll}, GT={gt_coll}")
        assert hw_coll == gt_coll, f"Mismatch in Motion {i}!"


@cocotb.test()
async def test_sas_early_exit_stress(dut):
    """压力测试：连续处理大量并发 Motion，并验证早期退出效率"""
    tester = SASFullSystemTester(dut)
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await tester.setup_robot("iiwa")

    total_motions_tested = 0
    total_cycles = 0

    # Find N guaranteed collision poses to ensure robustness against precision mismatches
    coll_poses = []
    required_poses = 10
    for _ in range(500):
        if len(coll_poses) >= required_poses:
            break
        q_cand = [
            random.uniform(tester.env.lower_bounds[j], tester.env.upper_bounds[j])
            for j in range(7)
        ]
        if tester.get_golden_result(q_cand):
            coll_poses.append(q_cand)

    if len(coll_poses) == 0:
        raise RuntimeError("Failed to find any collision poses for stress test")

    # Fill remaining if not enough found
    while len(coll_poses) < required_poses:
        coll_poses.append(coll_poses[-1])

    tester.dut._log.info(f"Prepared {len(coll_poses)} collision poses for Motion 0.")

    for b in range(5):  # 运行 5 个 Batch
        motions = []
        for i in range(4):
            if i == 0:  # Motion 0 连续碰撞 (Sequence of colliding poses)
                motions.append(coll_poses)
            else:  # 其他随机
                motions.append(
                    [
                        [
                            random.uniform(
                                tester.env.lower_bounds[j], tester.env.upper_bounds[j]
                            )
                            for j in range(7)
                        ]
                        for _ in range(10)
                    ]
                )

        res, exp, cycles = await tester.run_batch(motions)
        total_motions_tested += 4
        total_cycles += cycles
        assert res & 1, "Motion 0 should have early-exited with collision"
        dut._log.info(f"Batch {b} passed. Average cycles per motion: {cycles / 4:.1f}")

    avg_tput = total_motions_tested / (total_cycles * 10e-9)
    dut._log.info(
        f"Stress Test Metrics: {total_motions_tested} motions, Avg Throughput: {avg_tput:.2f} motions/sec"
    )
