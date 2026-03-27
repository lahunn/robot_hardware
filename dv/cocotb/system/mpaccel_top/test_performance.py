import cocotb
from cocotb.triggers import RisingEdge, Timer
from cocotb.clock import Clock
import sys
import os
import random
import numpy as np
import time

# AXI Master
from cocotbext.axi import AxiBus, AxiMaster

# Add path for models
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../"))
sys.path.append(os.path.join(PROJECT_ROOT, "dv/cocotb/model"))
sys.path.append(os.path.join(PROJECT_ROOT, "scripts"))
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'common')))

# Import Common Utils
from math_utils import get_matrix, matrix_to_rot_id
from dem_config import configure_dem, generate_octree_data
from llut_config import configure_llut_entry
from sgu_config import configure_sgu_geom, configure_link_params
from sas_config import configure_sas_motion

from trace_generation.core.scene.obstacle_manager import ObstacleManager

# Import Reference Model (used for configuration helpers)
try:
    from scopu_ref_model import SCopuRefModel
except ImportError:
    SCopuRefModel = None

# Addresses
ADDR_CSR_CTRL = 0x0000
ADDR_STATUS = 0x0004
ADDR_COLLISION_MAP = 0x0008
ADDR_SGU_CONFIG = 0x1000
ADDR_SGU_GEOM = 0x1500
ADDR_OCTREE_BASE = 0x2000
ADDR_SAS_RAM_BASE = 0x4000

# Constants
CLK_PERIOD_NS = 10

async def setup_dut(dut):
    """Setup Clock, Reset, AXI"""
    cocotb.start_soon(Clock(dut.clk, CLK_PERIOD_NS, units="ns").start())
    dut.rst_n.value = 0
    await Timer(100, units="ns")
    dut.rst_n.value = 1

    axi = AxiMaster(
        AxiBus.from_prefix(dut, "s_axi"),
        dut.clk,
        dut.rst_n,
        reset_active_level=False,
    )
    return axi

async def config_scopu_geometry(axi, env, analyzer):
    """Configure S-COPU SGU with robot geometry (Reused from test_mpaccel_system)"""
    import pybullet as p
    robot_id = env.robotId
    local_spheres_info = analyzer.get_link_spheres_info()
    all_chain_joints = list(range(8))
    current_sram_row = 0
    base_state = p.getBasePositionAndOrientation(robot_id, physicsClientId=env.physics_client)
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
        axis_type = 3
        invert_axis = 0
        if j_type == p.JOINT_REVOLUTE:
            axis_tuple = tuple(int(round(a)) for a in axis)
            if axis_tuple == (1, 0, 0): axis_type = 0
            elif axis_tuple == (-1, 0, 0): axis_type = 0; invert_axis = 1
            elif axis_tuple == (0, 1, 0): axis_type = 1
            elif axis_tuple == (0, -1, 0): axis_type = 1; invert_axis = 1
            elif axis_tuple == (0, 0, 1): axis_type = 2
            elif axis_tuple == (0, 0, -1): axis_type = 2; invert_axis = 1

        R, t = T_rel[:3, :3], T_rel[:3, 3]
        rot_id = matrix_to_rot_id(R)
        joint_input_idx = env.valid_joints.index(j_idx) if j_idx in env.valid_joints else 0
        is_last = i == (len(all_chain_joints) - 1)
        active = 1

        await configure_link_params(
            axi, ADDR_SGU_CONFIG, i, 
            rot_id, t[0], t[1], t[2], 
            active, is_last, axis_type, joint_input_idx, invert_axis
        )
        spheres = local_spheres_info.get(link_name, [])
        cnt = len(spheres)
        await configure_llut_entry(axi, ADDR_SGU_CONFIG, i, cnt, current_sram_row)
        for si, s in enumerate(spheres):
            row = current_sram_row + (si // 4)
            lane = si % 4
            await configure_sgu_geom(axi, ADDR_SGU_GEOM, row, lane, s[0], s[1], s[2], s[3]**2)
        current_sram_row += (cnt + 3) // 4
        T_prev_world = T_curr_world

async def step_config_environment(axi, dut):
    """Generate and load map to Octree"""
    # Detect DEM configuration
    try:
        # Hierarchy: mpaccel_top -> gen_scopu_cluster[0].u_core -> u_cdu_cluster
        dem_addr_w = len(dut.gen_scopu_cluster[0].u_core.u_cdu_cluster.cfg_addr_i)
    except AttributeError:
        # Fallback for mock or different hierarchy
        dem_addr_w = 10 
        dut._log.warning("Could not detect DEM ADDR_W, defaulting to 10")
    
    dem_large = (dem_addr_w == 10)
    dut._log.info(f"Detected dem_large = {dem_large} (ADDR_W={dem_addr_w})")

    # Determine number of obstacles
    num_obstacles = random.randint(5, 8)
    dut._log.info(f"Generating {num_obstacles} random obstacles...")

    # Generate random obstacles
    raw_obstacles = ObstacleManager.generate_random_obstacles(
        num_obstacles=num_obstacles,
        workspace_range=(-0.8, 0.8),
        voxel_size_range=(0.05, 0.2),
        safe_zone_center=(0.0, 0.0, 0.0),
        safe_zone_radius=0.3,
    )
    
    # ObstacleManager returns (halfExtents, position). 
    # generate_octree_data expects (center, half_ext).
    obstacles = [(pos, half) for half, pos in raw_obstacles]
    
    dut._log.info("Generating Octree data...")
    octree_data = generate_octree_data(obstacles, dem_large=dem_large)
    
    dut._log.info(f"Loading Octree: {len(octree_data)} words")
    await configure_dem(axi, ADDR_OCTREE_BASE, octree_data)

@cocotb.test()
async def test_cdu_performance(dut):
    """
    Performance Test: Measure average cycles per collision check.
    Configuration:
    - 16 Parallel Motions
    - 20 Steps per Motion
    - Dynamically counts tasks executed by CDU cores.
    """
    axi = await setup_dut(dut)

    if SCopuRefModel is None:
        dut._log.error("SCopuRefModel required for geometry config. Please install dependencies.")
        return

    # Initialize RefModel (Headless if possible, just for config data)
    try:
        ref_model = SCopuRefModel("iiwa", device="cuda:0")
    except Exception as e:
        dut._log.warning(f"Failed to init RefModel: {e}. Skipping test.")
        return

    # 1. Configure Environment & Geometry
    dut._log.info("Configuring S-COPU Environment and Geometry...")
    await step_config_environment(axi, dut)
    await config_scopu_geometry(axi, ref_model.env, ref_model.analyzer)

    # 2. Setup Workload（扩展任务数量）
    num_motions = 64   # 原16，提升到64
    steps_per_motion = 50  # 原20，提升到100

    dut._log.info(f"Setting up workload: {num_motions} motions x {steps_per_motion} steps.")

    for i in range(num_motions):
        q_start = [random.uniform(-1.0, 1.0) for _ in range(7)]
        q_delta = [0.01] * 7 # Small delta
        # Configure motion in SAS
        await configure_sas_motion(axi, ADDR_SAS_RAM_BASE, i, i, steps_per_motion, q_start, q_delta)

    # 3. Run and Measure
    dut._log.info("Starting Accelerator...")
    
    # Snapshot simulation time before start
    start_time_ns = cocotb.utils.get_sim_time(units='ns')
    
    # CDU多核任务周期统计监控器
    class CDUPerfMonitor:
        def __init__(self, dut, n_cores, clk_period_ns):
            self.dut = dut
            self.n_cores = n_cores
            self.clk_period_ns = clk_period_ns
            self.active = True
            # 每个core维护一个任务队列，key为任务序号，值为下发cycle
            self.active_tasks = [{} for _ in range(n_cores)]
            self.latencies = []  # (core, cycles)
            self.total_tasks = 0

        async def start(self):
            task_seq = [0 for _ in range(self.n_cores)]  # 每个core的任务序号
            while self.active:
                await RisingEdge(self.dut.clk)
                if self.dut.rst_n.value == 0:
                    continue
                for i in range(self.n_cores):
                    try:
                        u_cluster = self.dut.gen_scopu_cluster[i].u_core.u_cdu_cluster
                        v = u_cluster.cdu_valid_i.value.integer
                        r = u_cluster.cdu_ready_o.value.integer
                        handshake = v & r
                        # 假设每bit代表一个lane/子任务
                        for lane in range(4):
                            if (handshake >> lane) & 1:
                                # 记录下发cycle
                                cycle = cocotb.utils.get_sim_time('ns') // self.clk_period_ns
                                seq = task_seq[i]
                                self.active_tasks[i][seq] = cycle
                                task_seq[i] += 1
                                self.total_tasks += 1
                        # 检查结果输出
                        valid_mask = u_cluster.result_valid_o.value.integer
                        for lane in range(4):
                            if (valid_mask >> lane) & 1:
                                # 结果输出，配对最近的未完成任务
                                seq = min(self.active_tasks[i].keys()) if self.active_tasks[i] else None
                                if seq is not None:
                                    start_cycle = self.active_tasks[i].pop(seq)
                                    end_cycle = cocotb.utils.get_sim_time('ns') // self.clk_period_ns
                                    latency = end_cycle - start_cycle
                                    self.latencies.append((i, latency))
                    except Exception:
                        pass

    n_cores = 4
    monitor = CDUPerfMonitor(dut, n_cores, CLK_PERIOD_NS)
    cocotb.start_soon(monitor.start())

    # Start System
    await axi.write(ADDR_CSR_CTRL, (1).to_bytes(4, "little"))

    # Wait for IRQ
    await RisingEdge(dut.irq_o)

    # 停止监控，统计所有CDU任务的周期分布
    monitor.active = False
    end_time_ns = cocotb.utils.get_sim_time(units='ns')
    duration_ns = end_time_ns - start_time_ns
    total_cycles = duration_ns / CLK_PERIOD_NS
    total_checks = monitor.total_tasks
    latencies = [lat for _, lat in monitor.latencies]
    avg_cycles_per_check = np.mean(latencies) if latencies else 0
    dut._log.info("-" * 40)
    dut._log.info("PERFORMANCE RESULTS (Per CDU Task)")
    dut._log.info("-" * 40)
    dut._log.info(f"CDU Tasks Executed : {total_checks}")
    dut._log.info(f"Total Cycles       : {total_cycles:.2f}")
    dut._log.info(f"Duration (ns)      : {duration_ns}")
    dut._log.info(f"Avg Cycles/CDU Task: {avg_cycles_per_check:.2f}")
    if latencies:
        dut._log.info(f"Min/Max Cycles/CDU : {min(latencies)}/{max(latencies)}")
    dut._log.info("-" * 40)

    # 导出为Excel（.xls）文件，按Cycles和出现次数两列
    try:
        import xlwt
        from collections import Counter
        wb = xlwt.Workbook()
        ws = wb.add_sheet('CDU_Cycles')
        ws.write(0, 0, 'Cycles')
        ws.write(0, 1, 'Count')
        # 统计每种周期数出现次数
        cycles_list = [lat for _, lat in monitor.latencies]
        counter = Counter(cycles_list)
        for row, (cycles, count) in enumerate(sorted(counter.items()), 1):
            ws.write(row, 0, cycles)
            ws.write(row, 1, count)
        out_path = os.path.join(PROJECT_ROOT, 'cdu_cycles.xls')
        wb.save(out_path)
        dut._log.info(f"CDU周期统计已导出到: {out_path}")
    except ImportError:
        dut._log.warning("未安装xlwt库，无法导出Excel文件。请使用 pip install xlwt 安装。")
    except Exception as e:
        dut._log.warning(f"导出Excel失败: {e}")

    # Pass condition
    assert total_checks > 0, "No CDU tasks were executed! Check Predictor/CHT configuration."
