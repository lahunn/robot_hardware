import cocotb
from cocotb.triggers import RisingEdge, Timer
from cocotb.clock import Clock
import random
import numpy as np
import os
import sys

# AXI Master
from cocotbext.axi import AxiBus, AxiMaster

# 确保能访问到同级目录的其他 config 工具
COMMON_DIR = os.path.dirname(__file__)
if COMMON_DIR not in sys.path:
    sys.path.append(COMMON_DIR)

from math_utils import matrix_to_rot_id, get_matrix
from llut_config import configure_llut_entry
from sgu_config import configure_sgu_geom, configure_link_params
from sas_config import configure_sas_motion

async def setup_dut(dut, seed=20260317):
    """设置时钟、复位并初始化 AXI Master"""
    random.seed(seed)
    np.random.seed(seed)
    
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    dut.rst_n.value = 0
    await Timer(100, units="ns")
    await RisingEdge(dut.clk)
    await Timer(1, units="ns")
    dut.rst_n.value = 1

    axi = AxiMaster(
        AxiBus.from_prefix(dut, "s_axi"),
        dut.clk,
        dut.rst_n,
        reset_active_level=False,
    )

    for _ in range(5):
        await RisingEdge(dut.clk)
    return axi

async def clear_all_sas_motion_slots(axi, addr_sas_ram_base, dut=None):
    """清空所有 16 个 SAS 运动插槽，防止测试间残留数据"""
    zero_pose = [0.0] * 7
    for idx in range(16):
        await configure_sas_motion(
            axi,
            addr_sas_ram_base,
            idx,
            idx,
            0,
            zero_pose,
            zero_pose,
        )
    if dut is not None:
        dut._log.info("Cleared all 16 SAS motion slots.")

async def config_scopu_geometry(axi, env, analyzer, addr_sgu_config, addr_sgu_geom):
    """根据 PyBullet 环境中的机器人模型配置 S-COPU 的几何参数 (SGU)"""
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

        # 轴信息处理
        axis = info[13]
        axis_type = 3  # 固定默认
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

        # 写入 Link 参数
        await configure_link_params(
            axi, addr_sgu_config, i, 
            rot_id, t[0], t[1], t[2], 
            active, is_last, axis_type, joint_input_idx, invert_axis
        )

        # 写入 LLUT Entry
        spheres = local_spheres_info.get(link_name, [])
        cnt = len(spheres)
        await configure_llut_entry(axi, addr_sgu_config, i, cnt, current_sram_row)

        # 写入球体几何参数 (SGU Geom)
        for si, s in enumerate(spheres):
            row = current_sram_row + (si // 4)
            lane = si % 4
            # SGU 期待半径的平方 r^2
            await configure_sgu_geom(axi, addr_sgu_geom, row, lane, s[0], s[1], s[2], s[3]**2)

        current_sram_row += (cnt + 3) // 4
        T_prev_world = T_curr_world
