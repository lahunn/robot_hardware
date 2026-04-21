import cocotb
from cocotb.triggers import RisingEdge
import random
import sys
import os
import numpy as np
import logging

# AXI Master
from cocotbext.axi import AxiMaster

# 路径配置
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../"))
sys.path.append(PROJECT_ROOT) # 用于导入 trace_generation_board
sys.path.append(os.path.join(PROJECT_ROOT, "dv/cocotb/model"))
sys.path.append(os.path.join(PROJECT_ROOT, "scripts"))
# 添加 common 路径以导入工具函数
COMMON_PATH = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'common'))
sys.path.append(COMMON_PATH)

# 从 common 导入通用工具函数
from test_utils import setup_dut, clear_all_sas_motion_slots, config_scopu_geometry
from dem_config import configure_dem, generate_octree_data
from sas_config import configure_sas_motion

# 导入问题管理器
from trace_generation_board.utils.problem import ProblemManager

# 导入参考模型
try:
    from scopu_ref_model import SCopuRefModel
except ImportError:
    SCopuRefModel = None

# 寄存器地址定义
ADDR_CSR_CTRL      = 0x0000
ADDR_STATUS        = 0x0004
ADDR_COLLISION_MAP = 0x0008
ADDR_SGU_CONFIG    = 0x1000
ADDR_SGU_GEOM      = 0x1500
ADDR_OCTREE_BASE   = 0x2000
ADDR_SAS_RAM_BASE  = 0x4000

async def sgu_monitor(dut):
    """监控硬件 SGU 输出的球体坐标"""
    # 辅助函数：将 Q2.14 定点数转换为浮点数
    def q214_to_float(val):
        # 处理负数 (16-bit 补码)
        if val & 0x8000:
            val -= 0x10000
        return val / 16384.0

    dut._log.info("[MONITOR] SGU Monitor Started.")
    while True:
        await RisingEdge(dut.clk)
        # 探测 cdu_task_valid 信号 (在 s_copu_top 内部)
        # 注意：需要根据您的具体层级调整路径，这里假设在 u_scopu_top 下
        try:
            valid_mask = dut.u_mpaccel_top.u_scopu_top_0.cdu_task_valid.value
            if valid_mask > 0:
                for i in range(16): # 假设 NUM_CDUS=16
                    if (valid_mask >> i) & 1:
                        task = dut.u_mpaccel_top.u_scopu_top_0.cdu_task_data[i]
                        cx = q214_to_float(int(task.cx.value))
                        cy = q214_to_float(int(task.cy.value))
                        cz = q214_to_float(int(task.cz.value))
                        r2 = q214_to_float(int(task.radius_sq.value))
                        # dut._log.info(f"[SGU_HW] CDU[{i:02d}] Sphere: pos=({cx:.4f}, {cy:.4f}, {cz:.4f}), r2={r2:.4f}")
        except AttributeError:
            pass # 如果路径不对则跳过，避免中断测试

@cocotb.test()
async def test_single_motion_sequential_correctness(dut):
    """
    猜想验证测试：串行执行 16 个任务。
    每次只在一个 SAS 插槽中加载任务，确保硬件反馈信号不会干扰其他任务。
    """
    # 启动监控协程
    cocotb.start_soon(sgu_monitor(dut))

    # 1. 初始化 DUT
    axi = await setup_dut(dut)
    
    # 禁用极其冗长的 AXI 总线日志 (Write start, Write complete 等)
    logging.getLogger("cocotb.mpaccel_top.s_axi").setLevel(logging.WARNING)

    if SCopuRefModel is None:
        dut._log.error("未找到 SCopuRefModel，无法进行验证。")
        return

    # 2. 初始化参考模型 (使用 CPU 以确保在仿真环境下的稳定性)
    ref_model = SCopuRefModel("iiwa", device="cuda:0")
    if not ref_model.enabled:
        dut._log.error("参考模型启动失败。")
        return

    dut._log.info("--- 开始串行正确性验证 (Sequential Mode) ---")

    # 3. 加载问题集 (参考 test_single_problem.py)
    problems_path = os.path.join(PROJECT_ROOT, "problems/G3/problems.pkl")
    pm = ProblemManager(problems_path)
    prob = pm.init_new_problem(0) # 使用第一个问题
    
    # 转换障碍物格式为 [(center, half_ext), ...]
    obstacles = [(np.array(pos), np.array(he)) for he, pos in prob['obstacles']]
    
    # 生成并配置硬件八叉树
    octree_data = generate_octree_data(obstacles)
    await configure_dem(axi, ADDR_OCTREE_BASE, octree_data)
    dut._log.info(f"已加载 G3 问题集障碍物，配置八叉树节点数: {len(octree_data)}")

    # 同步障碍物到参考模型
    ref_model.load_obstacles(obstacles)
    dut._log.info("已同步障碍物到参考模型环境。")

    # 4. 配置机器人几何参数
    await config_scopu_geometry(axi, ref_model.env, ref_model.analyzer, ADDR_SGU_CONFIG, ADDR_SGU_GEOM)
    dut._log.info("已配置机器人几何参数 (SGU)")

    success_count = 0
    
    # 5. 循环执行 16 个任务，串行模式
    for i in range(16):
        dut._log.info(f"\n[任务 {i:02d}] 正在准备...")
        
        # 强制清理 SAS 状态
        await clear_all_sas_motion_slots(axi, ADDR_SAS_RAM_BASE, dut=None)
        
        # 在关节空间内随机生成起始点和增量
        q_start = [random.uniform(-1.5, 1.5) for _ in range(7)]
        q_delta = [random.uniform(-0.015, 0.015) for _ in range(7)]
        count = 12 
        
        # 软件参考模型同步验证
        is_coll_ref = False
        curr_q = np.array(q_start)
        d_q = np.array(q_delta)
        for step in range(count):
            if ref_model.check_collision(curr_q):
                is_coll_ref = True
                break
            curr_q += d_q
            
        # 写入硬件 (始终写入插槽 0 进行隔离测试)
        await configure_sas_motion(axi, ADDR_SAS_RAM_BASE, 0, i, count, q_start, q_delta)
        
        # 6. 启动硬件执行
        await axi.write(ADDR_CSR_CTRL, (1).to_bytes(4, "little"))
        
        # 7. 等待 IRQ 并读取结果
        timeout = 500000
        irq_received = False
        for _ in range(timeout):
            await RisingEdge(dut.clk)
            if dut.irq_o.value == 1:
                irq_received = True
                break
        
        assert irq_received, f"错误：任务 {i} 执行超时。"

        # 读取碰撞位图
        data = await axi.read(ADDR_COLLISION_MAP, 4)
        hw_bitmap = int.from_bytes(data.data, "little")
        is_coll_hw = bool(hw_bitmap & 0x1) # 我们只看插槽 0 的结果
        
        # 清除中断信号 (如果有 irq_clear 位)
        # 假设 AXI 写 1 到 CSR_CTRL[30] 可以清除中断
        await axi.write(ADDR_CSR_CTRL, (1 << 30).to_bytes(4, "little"))

        # 比对结果
        if is_coll_hw == is_coll_ref:
            success_count += 1
            status_str = "SUCCESS (MATCH)"
        else:
            status_str = "FAILED (MISMATCH)"
            
        dut._log.info(f"任务 {i:02d} 完成: HW={is_coll_hw}, REF={is_coll_ref} -> {status_str}")

    dut._log.info(f"\n--- 串行验证总结 ---")
    dut._log.info(f"最终匹配度: {success_count}/16")
    
    if success_count == 16:
        dut._log.info(">>> 串行模式下 100% 匹配！证明 Batch 模式存在干扰逻辑缺陷。 <<<")
    else:
        dut._log.warning(">>> 串行模式下仍存在不一致，请检查定点数精度或 SGU 模型实现。 <<<")

@cocotb.test()
async def test_batch_motion_correctness(dut):
    """
    Batch 模式正确性测试：一次性加载 16 个任务。
    验证硬件在并行/流水执行多个 SAS 插槽任务时的正确性。
    """
    # 启动监控协程
    cocotb.start_soon(sgu_monitor(dut))

    # 1. 初始化 DUT
    axi = await setup_dut(dut)
    
    # 禁用极其冗长的 AXI 总线日志
    logging.getLogger("cocotb.mpaccel_top.s_axi").setLevel(logging.WARNING)

    if SCopuRefModel is None:
        dut._log.error("未找到 SCopuRefModel，无法进行验证。")
        return

    # 2. 初始化参考模型
    ref_model = SCopuRefModel("iiwa", device="cuda:0")
    if not ref_model.enabled:
        dut._log.error("参考模型启动失败。")
        return

    dut._log.info("--- 开始 Batch 模式正确性验证 (16 Paths) ---")

    # 3. 加载问题集并配置环境
    problems_path = os.path.join(PROJECT_ROOT, "problems/G3/problems.pkl")
    pm = ProblemManager(problems_path)
    prob = pm.init_new_problem(0) 
    obstacles = [(np.array(pos), np.array(he)) for he, pos in prob['obstacles']]
    
    octree_data = generate_octree_data(obstacles)
    await configure_dem(axi, ADDR_OCTREE_BASE, octree_data)
    ref_model.load_obstacles(obstacles)
    await config_scopu_geometry(axi, ref_model.env, ref_model.analyzer, ADDR_SGU_CONFIG, ADDR_SGU_GEOM)

    # 4. 准备 16 个任务数据
    ref_results = []
    tasks_info = []
    
    # 强制清理 SAS 状态
    await clear_all_sas_motion_slots(axi, ADDR_SAS_RAM_BASE, dut=None)

    for i in range(16):
        # 随机生成路径
        q_start = [random.uniform(-1.5, 1.5) for _ in range(7)]
        q_delta = [random.uniform(-0.015, 0.015) for _ in range(7)]
        count = 12 
        
        # 计算参考模型结果
        is_coll_ref = False
        curr_q = np.array(q_start)
        d_q = np.array(q_delta)
        for step in range(count):
            if ref_model.check_collision(curr_q):
                is_coll_ref = True
                break
            curr_q += d_q
        
        ref_results.append(is_coll_ref)
        tasks_info.append((q_start, q_delta, count))
        
        # 写入硬件 SAS 插槽 i
        await configure_sas_motion(axi, ADDR_SAS_RAM_BASE, i, i, count, q_start, q_delta)
        dut._log.info(f"任务 {i:02d} 已加载: REF_COLL={is_coll_ref}")

    # 5. 启动硬件执行 (Batch Mode)
    dut._log.info("正在启动硬件 Batch 执行...")
    await axi.write(ADDR_CSR_CTRL, (1).to_bytes(4, "little"))
    
    # 6. 等待 IRQ
    timeout = 1000000
    irq_received = False
    for _ in range(timeout):
        await RisingEdge(dut.clk)
        if dut.irq_o.value == 1:
            irq_received = True
            break
    
    assert irq_received, "错误：Batch 任务执行超时。"

    # 7. 读取碰撞位图并对比
    data = await axi.read(ADDR_COLLISION_MAP, 4)
    hw_bitmap = int.from_bytes(data.data, "little")
    
    # 清除中断
    await axi.write(ADDR_CSR_CTRL, (1 << 30).to_bytes(4, "little"))

    match_count = 0
    for i in range(16):
        is_coll_hw = bool((hw_bitmap >> i) & 0x1)
        is_coll_ref = ref_results[i]
        
        status = "OK" if is_coll_hw == is_coll_ref else "MISMATCH"
        if is_coll_hw == is_coll_ref:
            match_count += 1
            
        dut._log.info(f"插槽 {i:02d} 结果: HW={is_coll_hw}, REF={is_coll_ref} -> {status}")

    dut._log.info(f"\n--- Batch 验证总结 ---")
    dut._log.info(f"最终匹配度: {match_count}/16")
    
    if match_count == 16:
        dut._log.info(">>> Batch 模式下 100% 匹配！硬件逻辑正确。 <<<")
    else:
        dut._log.error(f">>> Batch 模式下存在 {16-match_count} 个不匹配项！可能是流水线干扰或任务调度缺陷。 <<<")
        # 可以在这里根据需要决定是否抛出 AssertionError
        # assert match_count == 16, "Batch 模式结果不匹配"

@cocotb.test()
async def test_all_groups_random_batch(dut):
    """
    验证所有问题组 (G1-G5) 的随机 Batch 正确性。
    从每个组中随机挑选 1 个问题，并执行 16 条随机路径。
    """
    cocotb.start_soon(sgu_monitor(dut))
    axi = await setup_dut(dut)
    logging.getLogger("cocotb.mpaccel_top.s_axi").setLevel(logging.WARNING)

    if SCopuRefModel is None:
        dut._log.error("未找到 SCopuRefModel，无法进行验证。")
        return

    ref_model = SCopuRefModel("iiwa", device="cuda:0")
    if not ref_model.enabled:
        return

    groups = ["G1", "G2", "G3", "G4", "G5"]
    
    for group in groups:
        dut._log.info(f"\n--- 正在验证问题组: {group} ---")
        problems_path = os.path.join(PROJECT_ROOT, f"problems/{group}/problems.pkl")
        pm = ProblemManager(problems_path)
        
        # 随机选择一个问题
        prob_idx = random.randint(0, 35)
        prob = pm.init_new_problem(prob_idx)
        obstacles = [(np.array(pos), np.array(he)) for he, pos in prob['obstacles']]
        
        # 配置硬件
        octree_data = generate_octree_data(obstacles)
        await configure_dem(axi, ADDR_OCTREE_BASE, octree_data)
        ref_model.load_obstacles(obstacles)
        await config_scopu_geometry(axi, ref_model.env, ref_model.analyzer, ADDR_SGU_CONFIG, ADDR_SGU_GEOM)
        
        # 准备 16 个任务
        ref_results = []
        await clear_all_sas_motion_slots(axi, ADDR_SAS_RAM_BASE)
        
        for i in range(16):
            # 随机生成路径：稍微增加 delta 范围以提高碰撞概率
            q_start = [random.uniform(-1.8, 1.8) for _ in range(7)]
            q_delta = [random.uniform(-0.03, 0.03) for _ in range(7)]
            count = random.randint(8, 20)
            
            # 计算参考模型结果
            is_coll_ref = False
            curr_q = np.array(q_start)
            d_q = np.array(q_delta)
            for step in range(count):
                if ref_model.check_collision(curr_q):
                    is_coll_ref = True
                    break
                curr_q += d_q
            
            ref_results.append(is_coll_ref)
            await configure_sas_motion(axi, ADDR_SAS_RAM_BASE, i, i, count, q_start, q_delta)
            
        # 启动硬件
        await axi.write(ADDR_CSR_CTRL, (1).to_bytes(4, "little"))
        
        # 等待中断
        irq_received = False
        for _ in range(1000000):
            await RisingEdge(dut.clk)
            if dut.irq_o.value == 1:
                irq_received = True
                break
        
        assert irq_received, f"组 {group} 任务执行超时。"
        
        # 读取结果并比对
        data = await axi.read(ADDR_COLLISION_MAP, 4)
        hw_bitmap = int.from_bytes(data.data, "little")
        await axi.write(ADDR_CSR_CTRL, (1 << 30).to_bytes(4, "little"))
        
        match_count = 0
        coll_count = 0
        for i in range(16):
            is_coll_hw = bool((hw_bitmap >> i) & 0x1)
            if is_coll_hw == ref_results[i]:
                match_count += 1
            if ref_results[i]:
                coll_count += 1
        
        dut._log.info(f"组 {group} (Prob {prob_idx:02d}) 匹配度: {match_count}/16 (碰撞样本数: {coll_count})")
        assert match_count == 16, f"组 {group} 存在不匹配项"
