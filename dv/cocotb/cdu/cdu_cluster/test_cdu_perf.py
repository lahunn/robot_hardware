import cocotb
import cocotb.utils
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge
import os
import sys
import random
import csv

sys.path.append(
    os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "common"))
)
from dem_config import configure_dem_via_port, generate_octree_data

PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", ".."))
sys.path.append(PROJECT_ROOT)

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


def validate_obstacles(obstacles, scenario_tag):
    if not isinstance(obstacles, list):
        raise ValueError(f"{scenario_tag}: obstacles is not a list")
    for i, item in enumerate(obstacles):
        if not isinstance(item, (tuple, list)) or len(item) != 2:
            raise ValueError(f"{scenario_tag}: obstacle[{i}] format error, expected (center, half_ext)")
        center, half_ext = item
        if len(center) != 3 or len(half_ext) != 3:
            raise ValueError(f"{scenario_tag}: obstacle[{i}] center/half_ext must be 3D")
        for axis, val in enumerate(center):
            if not isinstance(val, (int, float)):
                raise ValueError(f"{scenario_tag}: obstacle[{i}] center[{axis}] not numeric")
        for axis, val in enumerate(half_ext):
            if not isinstance(val, (int, float)) or val < 0:
                raise ValueError(f"{scenario_tag}: obstacle[{i}] half_ext[{axis}] invalid")


def load_problem_scenarios(problem_root, problem_sets, sample_count, rng):
    from trace_generation_board.utils.problem import ProblemManager

    scenario_pool = []
    for group in problem_sets:
        problems_path = os.path.join(problem_root, "problems", group, "problems.pkl")
        if not os.path.exists(problems_path):
            continue

        pm = ProblemManager(problems_path)
        if pm.problems is None:
            continue
        total = len(pm.problems)
        for idx in range(total):
            prob = pm.init_new_problem(idx)
            if "obstacles" not in prob or "start" not in prob or "goal" not in prob:
                raise ValueError(f"{group}-{idx}: missing required keys in problem")
            obstacles = []
            for he, pos in prob["obstacles"]:
                center = (float(pos[0]), float(pos[1]), float(pos[2]))
                half_ext = (float(he[0]), float(he[1]), float(he[2]))
                obstacles.append((center, half_ext))
            validate_obstacles(obstacles, f"{group}-{idx}")
            scenario_pool.append({"group": group, "index": idx, "obstacles": obstacles})

    if not scenario_pool:
        raise RuntimeError("No problem scenarios loaded from problems/*/problems.pkl")

    rng.shuffle(scenario_pool)
    if sample_count is None:
        return scenario_pool
    return scenario_pool[: min(sample_count, len(scenario_pool))]


def sample_iiwa_tasks(task_count, rng):
    from trace_generation_board.core.collision.mpaccel.driver import MPAccelDriver

    iiwa_cfg = MPAccelDriver.get_default_iiwa_config()
    radius_pool = []
    for link_id, link in enumerate(iiwa_cfg["links"]):
        for sphere_idx, sphere in enumerate(link.get("spheres", [])):
            _, _, _, r2 = sphere
            radius_pool.append(
                {
                    "link_id": link_id,
                    "sphere_idx": sphere_idx,
                    "r2": float(r2),
                }
            )

    if not radius_pool:
        raise RuntimeError("No spheres found in default IIWA config")

    if len(radius_pool) >= task_count:
        chosen = rng.sample(radius_pool, task_count)
    else:
        chosen = [rng.choice(radius_pool) for _ in range(task_count)]

    payloads = []
    for i, s in enumerate(chosen):
        cx = rng.uniform(-0.8, 0.8)
        cy = rng.uniform(-0.8, 0.8)
        cz = rng.uniform(0.0, 0.8)
        payloads.append(
            pack_cdu_task(
                1,
                s["link_id"],
                (s["sphere_idx"] + i) & 0x3F,
                cx,
                cy,
                cz,
                s["r2"],
            )
        )
        s["cx"] = cx
        s["cy"] = cy
        s["cz"] = cz
    return payloads, chosen

@cocotb.test()
async def test_cdu_cluster_performance(dut):
    """基于真实问题障碍物和IIWA随机球体，统计CDU单次碰撞检测平均耗时"""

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
    dut.result_ready_i.value = (1 << len(dut.result_ready_i)) - 1
    await RisingEdge(dut.clk)

    seed = int(os.getenv("CDU_PERF_SEED", "20260405"))
    num_scenarios = int(os.getenv("CDU_PERF_SCENARIOS", "40"))
    num_tasks_per_scenario = int(os.getenv("CDU_PERF_TASKS", "400"))
    csv_output_path = os.getenv("CDU_PERF_CSV", "sim_build/cdu_task_cycles.csv")
    rng = random.Random(seed)
    scenarios = load_problem_scenarios(PROJECT_ROOT, [f"G{i}" for i in range(1, 6)], None, rng)
    dut._log.info(f"Loaded {len(scenarios)} real scenarios from problems/* (seed={seed})")

    dem_addr_w = len(dut.cfg_addr_i)
    dem_depth = 1 << dem_addr_w

    total_cycles_sum = 0
    total_checks_sum = 0
    executed_scenarios = 0
    skipped_scenarios = 0
    cycle_rows = []

    for scenario in scenarios:
        if executed_scenarios >= num_scenarios:
            break

        obstacles = scenario["obstacles"]
        # 配置障碍物
        dem_large = (dem_addr_w == 10)
        octree_hex_strings = generate_octree_data(obstacles, dem_large=dem_large)
        octree_data = [int(x, 16) for x in octree_hex_strings]
        if not octree_data:
            skipped_scenarios += 1
            dut._log.warning(f"[SKIP] {scenario['group']}-{scenario['index']} empty octree data")
            continue

        root_word = octree_data[0]
        root_status = (root_word >> (16 if dem_large else 8)) & 0xFFFF
        if len(obstacles) > 0 and root_status == 0:
            dut._log.warning(
                f"[WARN] {scenario['group']}-{scenario['index']} non-empty obstacles but root child_status=0"
            )

        if len(octree_data) > dem_depth:
            skipped_scenarios += 1
            dut._log.warning(
                f"[SKIP] {scenario['group']}-{scenario['index']} octree_size={len(octree_data)} exceeds dem_depth={dem_depth}"
            )
            continue
        await configure_dem_via_port(dut, dut.clk, octree_data)

        # 生成任务：从IIWA球体池随机采样，逐项在单个CDU上执行
        payloads, selected_spheres = sample_iiwa_tasks(num_tasks_per_scenario, rng)
        scenario_cycles_sum = 0
        scenario_checks = 0

        for task_idx, payload in enumerate(payloads):
            # Ensure core is idle and previous valid has been consumed.
            ready_timeout = 2000
            ready_ok = False
            for _ in range(ready_timeout):
                ready_mask = dut.cdu_ready_o.value.integer
                valid_mask = dut.result_valid_o.value.integer
                if (ready_mask & 0x1) and not (valid_mask & 0x1):
                    ready_ok = True
                    break
                await RisingEdge(dut.clk)

            if not ready_ok:
                dut._log.warning(
                    f"[TIMEOUT] {scenario['group']}-{scenario['index']} task={task_idx + 1}/{len(payloads)} core not ready"
                )
                continue

            # 记录单任务仿真起始时间
            start_time_ns = cocotb.utils.get_sim_time(units="ns")

            # 发送单任务到CDU0（低80位）
            dut.cdu_task_i.value = payload
            dut.cdu_valid_i.value = 0x1
            await RisingEdge(dut.clk)
            dut.cdu_valid_i.value = 0

            # 等待CDU0返回结果
            timeout = 2000
            task_done = False
            prev_valid = dut.result_valid_o.value.integer & 0x1
            for _ in range(timeout):
                await RisingEdge(dut.clk)
                valid_mask = dut.result_valid_o.value.integer
                curr_valid = valid_mask & 0x1
                if curr_valid and not prev_valid:
                    task_done = True
                    break
                prev_valid = curr_valid

            if not task_done:
                dut._log.warning(
                    f"[TIMEOUT] {scenario['group']}-{scenario['index']} task={task_idx + 1}/{len(payloads)}"
                )
                continue

            # 记录单任务仿真结束时间
            end_time_ns = cocotb.utils.get_sim_time(units="ns")
            duration_ns = end_time_ns - start_time_ns
            task_cycles = duration_ns // 1  # 时钟周期为1ns

            raw_res = dut.result_data_o.value.integer
            core0_res = raw_res & ((1 << 55) - 1)
            collision, hit_idx = unpack_cdu_result(core0_res)
            sphere = selected_spheres[task_idx]

            cycle_rows.append(
                {
                    "scenario_seq": executed_scenarios + 1,
                    "problem_group": scenario["group"],
                    "problem_index": scenario["index"],
                    "obstacle_count": len(obstacles),
                    "task_index": task_idx,
                    "task_cycles": int(task_cycles),
                    "start_time_ns": int(start_time_ns),
                    "end_time_ns": int(end_time_ns),
                    "duration_ns": int(duration_ns),
                    "link_id": sphere["link_id"],
                    "sphere_idx": sphere["sphere_idx"],
                    "cx": f"{sphere['cx']:.6f}",
                    "cy": f"{sphere['cy']:.6f}",
                    "cz": f"{sphere['cz']:.6f}",
                    "r2": f"{sphere['r2']:.6f}",
                    "collision": int(collision),
                    "hit_sphere_idx": int(hit_idx),
                }
            )

            scenario_cycles_sum += task_cycles
            scenario_checks += 1
            total_cycles_sum += task_cycles
            total_checks_sum += 1

        if scenario_checks == 0:
            dut._log.warning(
                f"[SKIP] {scenario['group']}-{scenario['index']} no finished tasks in single-CDU mode"
            )
            continue

        total_cycles = scenario_cycles_sum
        total_checks = scenario_checks
        avg_cycles_per_check = total_cycles / total_checks
        executed_scenarios += 1

        sphere_info = ", ".join(
            [f"(link={s['link_id']},sphere={s['sphere_idx']})" for s in selected_spheres[:8]]
        )
        dut._log.info(
            f"[场景{executed_scenarios}] {scenario['group']}-{scenario['index']} "
            f"obs={len(obstacles)} tasks={total_checks} 总周期: {total_cycles}, 单次平均: {avg_cycles_per_check:.2f} cycles, "
            f"球体样例: {sphere_info}"
        )

    dut._log.info(
        f"Scenario summary: requested={num_scenarios}, executed={executed_scenarios}, skipped={skipped_scenarios}, dem_depth={dem_depth}"
    )
    assert executed_scenarios > 0, "No scenario executed within DEM depth limits"

    if total_checks_sum > 0:
        overall_avg = total_cycles_sum / total_checks_sum
        dut._log.info(f"真实场景CDU平均耗时: {overall_avg:.2f} cycles/check")

    csv_dir = os.path.dirname(csv_output_path)
    if csv_dir:
        os.makedirs(csv_dir, exist_ok=True)

    csv_fields = [
        "scenario_seq",
        "problem_group",
        "problem_index",
        "obstacle_count",
        "task_index",
        "task_cycles",
        "start_time_ns",
        "end_time_ns",
        "duration_ns",
        "link_id",
        "sphere_idx",
        "cx",
        "cy",
        "cz",
        "r2",
        "collision",
        "hit_sphere_idx",
    ]
    with open(csv_output_path, "w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=csv_fields)
        writer.writeheader()
        writer.writerows(cycle_rows)
    dut._log.info(f"Cycle table exported: {csv_output_path} (rows={len(cycle_rows)})")

    dut._log.info("多场景CDU平均耗时测试完成。")