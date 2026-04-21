import cocotb
from cocotb.triggers import RisingEdge, Timer
import random
import sys
import os
import numpy as np
import logging
import asyncio
import time
import pickle

# 路径配置
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../"))
sys.path.append(PROJECT_ROOT)
# 为了满足 trace_generation 内部的相对导入 (如 from environment.timer import Timer)
sys.path.append(os.path.join(PROJECT_ROOT, "trace_generation/algorithm_evaluation"))
# 为了满足 trace_generation_board 内部导入
sys.path.append(os.path.join(PROJECT_ROOT, "trace_generation_board/algorithm_evaluation"))
sys.path.append(os.path.join(PROJECT_ROOT, "dv/cocotb/model"))
sys.path.append(os.path.join(PROJECT_ROOT, "scripts"))
# 添加 common 路径以导入工具函数
COMMON_PATH = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'common'))
sys.path.append(COMMON_PATH)

# 导入硬件驱动相关
from trace_generation_board.core.collision.mpaccel.driver import MPAccelDriver
from trace_generation_board.core.collision.mpaccel.hal_sim import CocotbHALAdapter
from trace_generation_board.algorithm_evaluation.environment.mpaccel_env import MPAccelEnv
from trace_generation_board.algorithm_evaluation.algorithm.bit_star import BITStar as BITStarHW

# 导入 CPU 版本相关
from trace_generation.algorithm_evaluation.algorithm.bit_star import BITStar as BITStarCPU
from trace_generation.core.robot.modular_env import ModularEnv

# 导入参考模型
try:
    from scopu_ref_model import SCopuRefModel
except ImportError:
    SCopuRefModel = None

# 导入通用工具
from test_utils import setup_dut, config_scopu_geometry
from trace_generation_board.utils.problem import ProblemManager

# 寄存器地址定义
ADDR_SGU_CONFIG    = 0x1000
ADDR_SGU_GEOM      = 0x1500

# 环境记录装饰器 (Async)
class AsyncRecordingEnv:
    def __init__(self, env):
        self.env = env
        self.history = []
    
    async def _state_fp_probe(self, state):
        res = self.env._state_fp_probe(state)
        if asyncio.iscoroutine(res):
            result, info, coll = await res
        else:
            result, info, coll = res
        self.history.append({'type': 'state', 'state': state.tolist(), 'result': result})
        return result, info, coll

    async def _edge_fp_probe(self, state1, state2):
        res = self.env._edge_fp_probe(state1, state2)
        if asyncio.iscoroutine(res):
            result, info, coll = await res
        else:
            result, info, coll = res
        self.history.append({'type': 'edge', 'state1': state1.tolist(), 'state2': state2.tolist(), 'result': result})
        return result, info, coll
    
    def __getattr__(self, name):
        return getattr(self.env, name)

# 环境记录装饰器 (Sync)
class SyncRecordingEnv:
    def __init__(self, env):
        self.env = env
        self.history = []
    
    def _state_fp_probe(self, state):
        result, info, coll = self.env._state_fp_probe(state)
        self.history.append({'type': 'state', 'state': state.tolist(), 'result': result})
        return result, info, coll

    def _edge_fp_probe(self, state1, state2):
        result, info, coll = self.env._edge_fp_probe(state1, state2)
        self.history.append({'type': 'edge', 'state1': state1.tolist(), 'state2': state2.tolist(), 'result': result})
        return result, info, coll
    
    def __getattr__(self, name):
        return getattr(self.env, name)

@cocotb.test()
async def test_bit_star_cpu_vs_hw(dut):
    """
    BIT* 算法 CPU 版本与硬件加速版本对比测试。
    针对同一个问题，使用相同的随机种子和配置，对比两者行为。
    """
    # 1. 初始化硬件
    axi = await setup_dut(dut)
    hal = CocotbHALAdapter(axi, dut)
    driver = MPAccelDriver(hal)
    
    # 禁用冗长的 AXI 日志
    logging.getLogger("cocotb.mpaccel_top.s_axi").setLevel(logging.WARNING)

    # 2. 加载问题
    prob_group = "G4"
    prob_idx = 0
    pathLengthLimit = 1.2
    problems_path = os.path.join(PROJECT_ROOT, f"problems/{prob_group}/problems.pkl")
    pm = ProblemManager(problems_path)
    prob = pm.init_new_problem(prob_idx)
    
    # 为不同环境准备不同的障碍物格式
    # CPU ModularEnv 预期: [(halfExtents, position), ...]
    cpu_obstacles = prob['obstacles']
    # HW MPAccelEnv 预期: [(position, halfExtents), ...]
    hw_obstacles = [(np.array(pos), np.array(he)) for he, pos in prob['obstacles']]
    
    start = prob['start']
    goal = prob['goal']
    
    dut._log.info(f"--- 正在对比 BIT* CPU vs HW (Group: {prob_group}, Index: {prob_idx}) ---")

    # 3. 设置公共参数
    SEED = 42
    RRT_EPS = 0.1
    BATCH_SIZE = 48
    MAX_SAMPLES = 500
    
    # 4. 准备 CPU 环境和 Planner
    # 使用 SCopuRefModel 替代直接实例化的 ModularEnv，因为它包含了 SGU 参数提取所需的 analyzer
    ref_model = SCopuRefModel("iiwa", device="cuda:0")
    if not ref_model.enabled:
        dut._log.error("参考模型启动失败。")
        return

    cpu_modular_env = ref_model.modular_env
    cpu_modular_env.load_obstacles(cpu_obstacles)
    # 必须同时更新 ModularEnv 顶层属性，否则 BITStar 读取到的将是默认的全零向量
    cpu_modular_env.robot_env.init_state = start
    cpu_modular_env.robot_env.goal_state = goal
    cpu_modular_env.init_state = tuple(start)
    cpu_modular_env.goal_state = tuple(goal)
    cpu_modular_env.collision_env.RRT_EPS = RRT_EPS

    cpu_rec_env = SyncRecordingEnv(cpu_modular_env)

    # 5. 准备 HW 环境和 Planner
    # 注意：我们不再使用硬编码的 get_default_iiwa_config()，而是从 ref_model 动态提取
    # 但是 MPAccelEnv.init_hardware 内部仍会调用 driver.init_robot
    # 我们先让 hw_env 初始化基本的 driver 状态
    hw_env = MPAccelEnv(driver, {}, hw_obstacles, eps=RRT_EPS, verifier=cpu_rec_env)
    await hw_env.init_hardware() # 这会清理 SAS 并初始化 Octree

    # 然后我们使用与 test_batch_correctness 一致的 config_scopu_geometry 来强制同步 SGU
    # 这会覆盖 driver.init_robot 写入的（如果有的话）参数
    await config_scopu_geometry(axi, ref_model.env, ref_model.analyzer, ADDR_SGU_CONFIG, ADDR_SGU_GEOM)
    dut._log.info("已通过 config_scopu_geometry 同步硬件 SGU 参数。")

    hw_env.set_problem(start, goal)

    
    hw_rec_env = AsyncRecordingEnv(hw_env)

    # 6. 运行 CPU Planner
    dut._log.info("正在运行 CPU 版 BIT*...")
    np.random.seed(SEED)
    random.seed(SEED)
    
    cpu_planner = BITStarCPU(cpu_rec_env, batch_size=BATCH_SIZE, T=MAX_SAMPLES)
    cpu_start_time = time.time()
    # 增加 30 秒超时限制
    cpu_result = cpu_planner.plan(pathLengthLimit=pathLengthLimit, dump_log=False, time_budget=30)
    cpu_end_time = time.time()
    
    dut._log.info(f"CPU 版完成: Success={cpu_result['success']}, Cost={cpu_result['cost']:.4f}, Checks={cpu_result['collision_checks']}")

    # 7. 运行 HW Planner
    dut._log.info("正在运行 HW 加速版 BIT*...")
    np.random.seed(SEED)
    random.seed(SEED)
    
    hw_planner = BITStarHW(hw_rec_env, batch_size=BATCH_SIZE, T=MAX_SAMPLES)
    hw_start_time = time.time()
    # 硬件版也增加超时限制
    hw_result = await hw_planner.plan(pathLengthLimit=pathLengthLimit, refine_time_budget=300, time_budget=3000)
    hw_end_time = time.time()
    
    dut._log.info(f"HW 版完成: Success={hw_result['success']}, Cost={hw_result['cost']:.4f}, Checks={hw_result['collision_checks']}")

    # 8. 对比结果
    dut._log.info("\n--- 对比总结 ---")
    dut._log.info(f"CPU 耗时: {cpu_end_time - cpu_start_time:.4f}s")
    dut._log.info(f"HW 耗时: {hw_end_time - hw_start_time:.4f}s (含仿真开销)")
    dut._log.info(f"CPU 历史检查数: {len(cpu_rec_env.history)}")
    dut._log.info(f"HW 历史检查数: {len(hw_rec_env.history)}")
    
    # 保存轨迹历史
    log_file = "bit_star_comparison_log.pkl"
    with open(log_file, "wb") as f:
        pickle.dump({
            'cpu_history': cpu_rec_env.history,
            'hw_history': hw_rec_env.history,
            'cpu_result': cpu_result,
            'hw_result': hw_result
        }, f)
    dut._log.info(f"详细路径检查历史已保存至 {log_file}")

    # 验证一致性 (由于随机种子相同，理想情况下两者行为应非常接近)
    # 注意：浮点数精度和离散化实现的小差异可能会导致长期路径分歧
    if cpu_result['success'] == hw_result['success']:
        dut._log.info(">>> 成功标志一致！")
        if cpu_result['success']:
            cost_diff = abs(cpu_result['cost'] - hw_result['cost'])
            dut._log.info(f">>> 代价差异: {cost_diff:.6f}")
    else:
        dut._log.error(">>> 警告：成功标志不一致！")

    # 检查前 10 个碰撞检查是否完全一致
    match_count = 0
    compare_len = min(len(cpu_rec_env.history), len(hw_rec_env.history), 50)
    for i in range(compare_len):
        h_cpu = cpu_rec_env.history[i]
        h_hw = hw_rec_env.history[i]
        if h_cpu['type'] == h_hw['type'] and h_cpu['result'] == h_hw['result']:
            match_count += 1
        else:
            dut._log.warning(f"历史记录在索引 {i} 处开始分歧: CPU={h_cpu['result']}, HW={h_hw['result']}")
            break
    
    dut._log.info(f"前 {compare_len} 个检查匹配数: {match_count}")

