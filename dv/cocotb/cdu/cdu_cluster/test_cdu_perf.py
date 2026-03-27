import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import os
import sys
import time

sys.path.append(
    os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "common"))
)
from dem_config import configure_dem_via_port, generate_octree_data

def float_to_q214(val):
    scaled = int(round(val * (1 << 14)))
    if scaled > 32767:
        scaled = 32767
    if scaled < -32768:
        scaled = -32768
    return scaled & 0xFFFF

def pack_cdu_task(valid, link_id, sphere_idx, cx, cy, cz, r2):
    res = 0
    res |= (valid & 0x1) << 79
    res |= (link_id & 0xF) << 75
    res |= (sphere_idx & 0x3F) << 69
    res |= (float_to_q214(cx)) << 53
    res |= (float_to_q214(cy)) << 37
    res |= (float_to_q214(cz)) << 21
    res |= (float_to_q214(r2)) << 5
    res |= 0 & 0x1F
    return res

def unpack_cdu_result(val):
    collision = (val >> 54) & 1
    idx = (val >> 48) & 0x3F
    return collision, idx

@cocotb.test()
async def test_cdu_cluster_performance(dut):
    """多场景下统计CDU单次碰撞检测平均耗时"""

    clock = Clock(dut.clk, 1, units="ns")
    cocotb.start_soon(clock.start())

    # 1. Reset
    dut.rst_n.value = 0
    dut.soft_rst_n_i.value = 0
    dut.cdu_valid_i.value = 0
    dut.cdu_task_i.value = 0
    dut.result_ready_i.value = 0
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1
    await RisingEdge(dut.clk)

    # 多组障碍物场景，覆盖不同数量、密度、分布和极端情况
    scenarios = [
        # 1. 单一大障碍物，中心
        [((0.0, 0.0, 0.0), (0.2, 0.2, 0.2))],
        # 2. 两个大障碍物，分布在对角
        [((0.4, 0.4, -0.4), (0.15, 0.15, 0.15)), ((-0.45, -0.45, 0.45), (0.15, 0.15, 0.15))],
        # 3. 多个小障碍物，均匀分布
        [((0.2, 0.2, 0.2), (0.05, 0.05, 0.05)), ((-0.2, -0.2, -0.2), (0.05, 0.05, 0.05)), ((0.5, 0.5, 0.5), (0.05, 0.05, 0.05)), ((-0.5, 0.5, -0.5), (0.05, 0.05, 0.05))],
        # 4. 密集障碍物，靠近原点
        [((0.05, 0.05, 0.05), (0.04, 0.04, 0.04)), ((-0.05, -0.05, -0.05), (0.04, 0.04, 0.04)), ((0.1, -0.1, 0.1), (0.04, 0.04, 0.04)), ((-0.1, 0.1, -0.1), (0.04, 0.04, 0.04))],
        # 5. 极端大障碍物，覆盖全空间
        [((0.0, 0.0, 0.0), (1.0, 1.0, 1.0))],
        # 6. 极端小障碍物，分散
        [((0.7, 0.7, 0.7), (0.01, 0.01, 0.01)), ((-0.7, -0.7, -0.7), (0.01, 0.01, 0.01)), ((0.7, -0.7, 0.7), (0.01, 0.01, 0.01)), ((-0.7, 0.7, -0.7), (0.01, 0.01, 0.01))],
        # 7. 沿X轴排列的障碍物
        [((x, 0.0, 0.0), (0.03, 0.03, 0.03)) for x in [-0.3, -0.1, 0.1, 0.3]],
        # 8. 沿Y轴排列的障碍物
        [((0.0, y, 0.0), (0.03, 0.03, 0.03)) for y in [-0.3, -0.1, 0.1, 0.3]],
        # 9. 沿Z轴排列的障碍物
        [((0.0, 0.0, z), (0.03, 0.03, 0.03)) for z in [-0.3, -0.1, 0.1, 0.3]],
        # 10. 空场景（无障碍物）
        []
    ]

    for idx, obstacles in enumerate(scenarios):
        # 配置障碍物
        dem_large = (len(dut.cfg_addr_i) == 10)
        octree_hex_strings = generate_octree_data(obstacles, dem_large=dem_large)
        octree_data = [int(x, 16) for x in octree_hex_strings]
        await configure_dem_via_port(dut, dut.clk, octree_data)

        # 生成任务（每个core一个）
        tasks = [
            (0.0, 0.0, 0.0, 0.0025),
            (0.4, 0.4, -0.4, 0.0025),
            (-0.45, -0.45, 0.45, 0.0025),
            (0.8, 0.8, 0.8, 0.0025),
        ]
        payloads = []
        for i, t in enumerate(tasks):
            payloads.append(pack_cdu_task(1, 0, i + 10, t[0], t[1], t[2], t[3]))
        full_payload = 0
        for i in range(4):
            full_payload |= payloads[i] << (i * 80)

        # 记录仿真起始时间
        start_time_ns = cocotb.utils.get_sim_time(units='ns')

        # 发送任务
        dut.cdu_task_i.value = full_payload
        dut.cdu_valid_i.value = 0xF
        await RisingEdge(dut.clk)
        dut.cdu_valid_i.value = 0

        # 等待结果
        results_received = [False] * 4
        timeout = 2000
        for _ in range(timeout):
            await RisingEdge(dut.clk)
            valid_mask = dut.result_valid_o.value.integer
            if valid_mask == 0:
                continue
            res_data = dut.result_data_o.value
            for i in range(4):
                if (valid_mask >> i) & 1 and not results_received[i]:
                    core_val = (res_data >> (i * 55)) & ((1 << 55) - 1)
                    results_received[i] = True
            if all(results_received):
                break

        # 记录仿真结束时间
        end_time_ns = cocotb.utils.get_sim_time(units='ns')
        duration_ns = end_time_ns - start_time_ns
        total_cycles = duration_ns // 1  # 时钟周期为1ns
        total_checks = 4
        avg_cycles_per_check = total_cycles / total_checks

        dut._log.info(f"[场景{idx+1}] 总周期: {total_cycles}, 单次平均: {avg_cycles_per_check:.2f} cycles")

        
    dut._log.info("多场景CDU平均耗时测试完成。")