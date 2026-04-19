import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, Combine, Event
import numpy as np
import os
import sys
import logging
import random
from collections import deque

# 路径配置
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../"))
sys.path.append(PROJECT_ROOT)
sys.path.append(os.path.join(PROJECT_ROOT, "scripts"))
sys.path.append(os.path.join(PROJECT_ROOT, "dv/cocotb/model"))
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "common")))

from test_s_copu import GenericBusDriver, setup_system, float_to_q313
from scopu_ref_model import SCopuRefModel

# -------------------------------------------------------------------------
# 信号操作辅助函数
# -------------------------------------------------------------------------

async def drive_pose_to_rx(dut, channel_idx, q_fixed):
    """底层函数：向 rx_data 写入单个采样点"""
    val = 0
    for q in reversed(q_fixed):
        val = (val << 16) | (q & 0xFFFF)
    
    while not ((int(dut.rx_ready.value) >> channel_idx) & 1):
        await RisingEdge(dut.clk)
    
    current_data = int(dut.rx_data.value)
    offset = channel_idx * 112
    mask = ((1 << 112) - 1) << offset
    dut.rx_data.value = (current_data & ~mask) | (val << offset)
    
    current_valid = int(dut.rx_valid.value)
    dut.rx_valid.value = current_valid | (1 << channel_idx)
    await RisingEdge(dut.clk)
    dut.rx_valid.value = int(dut.rx_valid.value) & ~(1 << channel_idx)

async def drive_local_path(dut, channel_idx, path_poses):
    """
    模拟 SAS 行为：向通道灌入一条局部路径。
    实现及早退出逻辑：如果硬件中途报了碰撞，则停止后续发送并返回。
    """
    for i, q in enumerate(path_poses):
        # 只有在下发了至少一个点之后，才允许根据硬件反馈提前终止。
        # 这样保证了 hardware batch 已经真正启动，Monitor 一定能收到结果。
        if i > 0:
            if (int(dut.valid_o.value) >> channel_idx) & 1:
                if (int(dut.collision_o.value) >> channel_idx) & 1:
                    return "aborted"
        
        await drive_pose_to_rx(dut, channel_idx, q)
    return "completed"

# -------------------------------------------------------------------------
# 压力测试核心
# -------------------------------------------------------------------------

@cocotb.test()
async def test_scopu_local_path_stress(dut):
    """
    S-COPU 路径级压力测试 (严格遵守通道串行协议)：
    并发运行两个通道执行器，每个执行器内部 任务->等待结果->下一个任务。
    """
    # 1. 环境初始化
    bus, env, analyzer, gt_voxels = await setup_system(dut)
    if env is None: return
  
    ref_model = SCopuRefModel("iiwa", device="cuda:0")
    if not ref_model.enabled:
        dut._log.error("SCopuRefModel 初始化失败")
        return
    
    # 显式定义与硬件配置完全一致的障碍物
    test_obstacles = [
        ([0.4, 0.4, 0.4], [0.1, 0.1, 0.1]), 
        ([0.5, 0.0, 0.4], [0.1, 0.1, 0.1])
    ]
    ref_model.load_obstacles(test_obstacles)

    logging.getLogger("cocotb.s_copu_top.s_axi").setLevel(logging.WARNING)

    dut._log.info("="*60)
    dut._log.info("开始 S-COPU 并发路径压力测试 (严格协议模型)")
    dut._log.info("="*60)

    # 2. 状态维护
    NUM_TOTAL_PATHS = 20 # 增加压力
    paths_per_channel = [deque(), deque()]
    expected_results = [deque(), deque()]
    channel_done_events = [Event() for _ in range(2)]
    
    results_matched = 0
    results_received = 0
    task_start_times = {} # 记录每个任务 ID 的启动时间

    # 3. 生成 100 条随机路径并预分配到两个通道队列
    random.seed(42)
    for i in range(NUM_TOTAL_PATHS):
        ch = random.randint(0, 1)
        
        path_len = random.randint(8, 20)
        q_start = [random.uniform(env.lower_bounds[j], env.upper_bounds[j]) for j in range(7)]
        q_delta = [random.uniform(-0.01, 0.01) for _ in range(7)]
        
        poses_fixed = []
        any_coll = 0
        curr_q = np.array(q_start)
        for _ in range(path_len):
            poses_fixed.append([float_to_q313(x) for x in curr_q])
            if any_coll == 0 and ref_model.check_collision(curr_q):
                any_coll = 1
            curr_q += q_delta
        
        # 封装任务包
        path_data = {
            'id': i,
            'poses': poses_fixed,
            'expected': any_coll
        }
        paths_per_channel[ch].append(path_data)
        expected_results[ch].append(path_data)

    # 4. 结果监控协程 (监听 valid_o 并触发事件)
    async def monitor_results(ch):
        nonlocal results_matched, results_received
        while results_received < NUM_TOTAL_PATHS:
            await RisingEdge(dut.clk)
            if (int(dut.valid_o.value) >> ch) & 1:
                hw_res = (int(dut.collision_o.value) >> ch) & 1
                
                if expected_results[ch]:
                    task_info = expected_results[ch].popleft()
                    exp_res = task_info['expected']
                    task_id = task_info['id']
                    
                    results_received += 1
                    
                    # 计算时延
                    end_time = cocotb.utils.get_sim_time('ns')
                    latency = end_time - task_start_times.get(task_id, end_time)
                    
                    status_str = "PASS" if hw_res == exp_res else "FAIL"
                    dut._log.info(f"[RESULT] Ch{ch} Task#{task_id:03d}: HW={hw_res}, REF={exp_res} -> {status_str} (Latency: {latency:.0f}ns, Progress: {results_received}/{NUM_TOTAL_PATHS})")
                    
                    if hw_res == exp_res:
                        results_matched += 1
                    else:
                        dut._log.error(f"[MISMATCH ERROR] Task#{task_id} failed on Channel {ch}")
                    
                    # 关键：通知该通道执行器任务已结束
                    channel_done_events[ch].set()

    # 5. 通道执行器协程 (Worker)
    async def channel_worker(ch):
        while paths_per_channel[ch]:
            task_data = paths_per_channel[ch].popleft()
            task_id = task_data['id']
            poses = task_data['poses']
            
            # 关键：确保上一任务的残留 valid_o 脉冲已经彻底消失
            while (int(dut.valid_o.value) >> ch) & 1:
                await RisingEdge(dut.clk)
            
            task_start_times[task_id] = cocotb.utils.get_sim_time('ns')
            
            # 确保事件清除
            channel_done_events[ch].clear()
            
            # 下发路径 (内部处理及早退出)
            status = await drive_local_path(dut, ch, poses)
            
            if status == "aborted":
                dut._log.info(f"[DEBUG] Ch{ch} Task#{task_id:03d} aborted early by hardware due to collision.")
            
            # 等待有效结果返回 (如果已经 aborted，monitor 也会触发 Event)
            await channel_done_events[ch].wait()
            channel_done_events[ch].clear()
            
    # 6. 并发启动所有协程
    workers = [
        cocotb.start_soon(channel_worker(0)),
        cocotb.start_soon(channel_worker(1)),
        cocotb.start_soon(monitor_results(0)),
        cocotb.start_soon(monitor_results(1))
    ]

    # 7. 等待所有任务处理完成
    # 我们可以通过监控 results_received 来决定何时结束
    timeout_ns = 1500000 # 2ms
    end_time = cocotb.utils.get_sim_time('ns') + timeout_ns
    
    while results_received < NUM_TOTAL_PATHS and cocotb.utils.get_sim_time('ns') < end_time:
        await RisingEdge(dut.clk)
    
    if results_received < NUM_TOTAL_PATHS:
        dut._log.error(f"测试超时: 仅收到 {results_received}/{NUM_TOTAL_PATHS} 个结果")
    
    # 8. 统计
    dut._log.info("="*60)
    dut._log.info(f"最终统计: {results_matched}/{NUM_TOTAL_PATHS} 匹配成功")
    dut._log.info("="*60)

    assert results_matched == NUM_TOTAL_PATHS, "匹配率不足 100%"
    dut._log.info(">>> [PASSED] 硬件成功通过并发通道压力测试。 <<<")
    
    if env: env.close()
