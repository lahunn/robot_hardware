import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, Combine
import numpy as np
import os
import sys
import logging
import random
import torch
import math

# 路径配置
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../"))
sys.path.append(PROJECT_ROOT)
sys.path.append(os.path.join(PROJECT_ROOT, "scripts"))
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "common")))

from test_s_copu import GenericBusDriver, setup_system, float_to_q313

# 寄存器地址
REG_CTRL = 0x0000
ADDR_OCTREE_BASE = 0x2000

async def drive_channel(dut, channel_idx, q_fixed):
    """向指定通道发送 Pose 数据"""
    val = 0
    # 组装 112-bit (7x16) 的关节角数据
    for q in reversed(q_fixed):
        val = (val << 16) | (q & 0xFFFF)
    
    # 1. 写入数据总线 (rx_data 为 joint_angles_t [1:0], 每通道 112 bits)
    current_data = int(dut.rx_data.value)
    offset = channel_idx * 112
    mask = ((1 << 112) - 1) << offset
    new_data = (current_data & ~mask) | (val << offset)
    dut.rx_data.value = new_data
    
    # 2. 拉高有效位 (rx_valid 为 logic [1:0])
    current_valid = int(dut.rx_valid.value)
    dut.rx_valid.value = current_valid | (1 << channel_idx)
    
    # 3. 等待 ready 手口 (rx_ready 为 logic [1:0])
    while True:
        await RisingEdge(dut.clk)
        if (int(dut.rx_ready.value) >> channel_idx) & 1:
            break
            
    # 4. 拉低有效位
    dut.rx_valid.value = int(dut.rx_valid.value) & ~(1 << channel_idx)

async def monitor_channel(dut, channel_idx, timeout=20000):
    """监控指定通道的结果输出 pulse"""
    for _ in range(timeout):
        await RisingEdge(dut.clk)
        # valid_o 为 logic [1:0]
        if (int(dut.valid_o.value) >> channel_idx) & 1:
            # collision_o 为 logic [1:0]
            res = (int(dut.collision_o.value) >> channel_idx) & 1
            dut._log.info(f"[MONITOR] 通道 {channel_idx} 输出有效结果: COLLISION={res}")
            return res
    return None

@cocotb.test()
async def test_dual_channel_collision_pollution(dut):
    """
    双通道隔离性专项测试：
    验证通道 0 的碰撞是否会“投毒”给通道 1。
    """
    # 1. 环境初始化
    bus, env, analyzer, gt_voxels = await setup_system(dut)
    if env is None: 
        dut._log.error("环境加载失败。")
        return

    dut._log.info("--- 开始双通道串扰测试 ---")

    # 2. 寻找一个必然碰撞的姿态作为测试输入 (Ground Truth Search)
    dut._log.info("正在通过采样寻找软件判定的碰撞点...")
    q_colliding = None
    for _ in range(200):
        q = [random.uniform(env.lower_bounds[j], env.upper_bounds[j]) for j in range(7)]
        # 软件判定逻辑
        q_t = torch.tensor(q, dtype=torch.float32, device="cuda:0")
        sw_spheres = analyzer.get_world_spheres(q_t)
        
        is_coll = False
        for s in sw_spheres:
            sr = s[3]
            for vmin, vmax in gt_voxels:
                d2 = 0
                for k in range(3):
                    if s[k] < vmin[k]: d2 += (s[k] - vmin[k])**2
                    elif s[k] > vmax[k]: d2 += (s[k] - vmax[k])**2
                if math.sqrt(d2) < sr:
                    is_coll = True; break
            if is_coll: break
        
        if is_coll:
            q_colliding = q
            break
            
    if q_colliding is None:
        assert False, "无法采样到碰撞点，请检查障碍物设置。"

    # 绝对安全的姿态 (Home)
    q_safe = [0.0] * 7

    qq_coll = [float_to_q313(x) for x in q_colliding]
    qq_safe = [float_to_q313(x) for x in q_safe]

    # 3. 并发下发任务
    dut._log.info("[STEP 1] 向通道 0 下发【确定碰撞】任务...")
    await drive_channel(dut, 0, qq_coll)
    
    # 紧接着下发通道 1
    dut._log.info("[STEP 2] 向通道 1 下发【确定安全】任务...")
    await drive_channel(dut, 1, qq_safe)

    # 4. 收集并异步等待结果
    dut._log.info("[STEP 3] 等待双通道反馈...")
    
    res0_task = cocotb.start_soon(monitor_channel(dut, 0))
    res1_task = cocotb.start_soon(monitor_channel(dut, 1))
    
    # 等待两个监控任务完成
    await Combine(res0_task, res1_task)
    
    # 在 cocotb 中，获取 Task 返回值的正确方式是 await 它
    res0 = await res0_task
    res1 = await res1_task

    # 5. 分析结论
    dut._log.info("=" * 40)
    dut._log.info(f"最终结果汇总:")
    dut._log.info(f"  通道 0 (预期碰撞): {'碰撞(1)' if res0==1 else f'(result={res0})'}")
    dut._log.info(f"  通道 1 (预期安全): {'碰撞(1)' if res1==1 else f'(result={res1})'}")
    dut._log.info("=" * 40)

    if res0 == 1 and res1 == 1:
        dut._log.error(">>> [FAILURE] BUG 确认：通道 1 遭到了通道 0 的碰撞污染。 <<<")
        assert False, "Hardware feedback logic error: Channel pollution detected."
    elif res0 == 1 and res1 == 0:
        dut._log.info(">>> [SUCCESS] 验证通过：双通道隔离正常。 <<<")
    elif res0 == 0:
        dut._log.error(">>> [ERROR] 实验失效：通道 0 居然判定为安全。可能是定点数误差。 <<<")
        assert False, "Experimental failure: Colliding pose marked safe by HW."
    else:
        dut._log.warning("结果不明确。")

    if env:
        env.close()
