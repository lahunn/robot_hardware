#!/usr/bin/env python3
import argparse
import csv
import math
import os
from collections import defaultdict

import matplotlib.pyplot as plt


def configure_chinese_font():
    # Provide a robust font fallback chain for Chinese labels on Linux.
    plt.rcParams["font.sans-serif"] = [
        "Noto Sans CJK SC",
        "Source Han Sans CN",
        "WenQuanYi Zen Hei",
        "SimHei",
        "Microsoft YaHei",
        "Arial Unicode MS",
        "DejaVu Sans",
    ]
    plt.rcParams["axes.unicode_minus"] = False


def load_rows(csv_path):
    rows = []
    with open(csv_path, "r", newline="") as f:
        reader = csv.DictReader(f)
        required = {"task_cycles", "scenario_seq"}
        missing = required - set(reader.fieldnames or [])
        if missing:
            raise ValueError(f"CSV missing required columns: {sorted(missing)}")

        for row in reader:
            try:
                row["task_cycles"] = int(float(row["task_cycles"]))
                row["scenario_seq"] = int(float(row["scenario_seq"]))
            except (TypeError, ValueError) as e:
                raise ValueError(f"Invalid numeric field in row: {row}") from e
            rows.append(row)
    if not rows:
        raise ValueError("CSV has no data rows")
    return rows


def percentile(sorted_vals, p):
    if not sorted_vals:
        return float("nan")
    if len(sorted_vals) == 1:
        return float(sorted_vals[0])
    rank = (len(sorted_vals) - 1) * p
    lo = math.floor(rank)
    hi = math.ceil(rank)
    if lo == hi:
        return float(sorted_vals[lo])
    frac = rank - lo
    return sorted_vals[lo] * (1.0 - frac) + sorted_vals[hi] * frac


def write_summary(cycles, out_path):
    vals = sorted(cycles)
    n = len(vals)
    mean = sum(vals) / n
    p50 = percentile(vals, 0.50)
    p90 = percentile(vals, 0.90)
    p95 = percentile(vals, 0.95)
    p99 = percentile(vals, 0.99)

    with open(out_path, "w", encoding="utf-8") as f:
        f.write(f"count={n}\n")
        f.write(f"min={vals[0]}\n")
        f.write(f"max={vals[-1]}\n")
        f.write(f"mean={mean:.4f}\n")
        f.write(f"p50={p50:.4f}\n")
        f.write(f"p90={p90:.4f}\n")
        f.write(f"p95={p95:.4f}\n")
        f.write(f"p99={p99:.4f}\n")


def plot_hist(cycles, out_path, bins):
    plt.figure(figsize=(10, 4))
    plt.hist(cycles, bins=bins, edgecolor="black", alpha=0.85)
    plt.xlabel("任务周期数")
    plt.ylabel("频次")
    plt.title("CDU任务周期分布")
    plt.grid(alpha=0.25)
    plt.tight_layout()
    plt.savefig(out_path, dpi=180)
    plt.close()


def plot_cdf(cycles, out_path):
    vals = sorted(cycles)
    n = len(vals)
    y = [(i + 1) / n for i in range(n)]

    plt.figure(figsize=(10, 6))
    plt.plot(vals, y, linewidth=2.0)
    plt.xlabel("任务周期数")
    plt.ylabel("CDF")
    plt.title("CDU任务周期累积分布")
    plt.grid(alpha=0.25)
    plt.tight_layout()
    plt.savefig(out_path, dpi=180)
    plt.close()


def plot_box_by_scenario(rows, out_path, max_scenarios):
    by_scenario = defaultdict(list)
    for r in rows:
        by_scenario[r["scenario_seq"]].append(r["task_cycles"])

    scenario_ids = sorted(by_scenario.keys())
    if max_scenarios > 0:
        scenario_ids = scenario_ids[:max_scenarios]

    data = [by_scenario[sid] for sid in scenario_ids]
    labels = [str(sid) for sid in scenario_ids]

    plt.figure(figsize=(12, 6))
    plt.boxplot(data, tick_labels=labels, showfliers=False)
    plt.xlabel("场景序号")
    plt.ylabel("任务周期数")
    plt.title("各场景任务周期分布")
    plt.grid(axis="y", alpha=0.25)
    plt.tight_layout()
    plt.savefig(out_path, dpi=180)
    plt.close()


def main():
    parser = argparse.ArgumentParser(description="从CSV绘制CDU任务周期分布")
    parser.add_argument(
        "--csv",
        default="sim_build/cdu_task_cycles.csv",
        help="输入CSV路径 (默认: sim_build/cdu_task_cycles.csv)",
    )
    parser.add_argument(
        "--outdir",
        default="sim_build/plots",
        help="图像输出目录 (默认: sim_build/plots)",
    )
    parser.add_argument(
        "--bins",
        type=int,
        default=20,
        help="直方图分箱数 (默认: 20)",
    )
    parser.add_argument(
        "--max-scenarios",
        type=int,
        default=40,
        help="箱线图最多显示的场景数，<=0表示全部 (默认: 40)",
    )
    args = parser.parse_args()

    configure_chinese_font()

    rows = load_rows(args.csv)
    cycles = [r["task_cycles"] for r in rows]

    os.makedirs(args.outdir, exist_ok=True)

    hist_path = os.path.join(args.outdir, "task_cycles_hist.pdf")
    cdf_path = os.path.join(args.outdir, "task_cycles_cdf.pdf")
    box_path = os.path.join(args.outdir, "task_cycles_box_by_scenario.pdf")
    summary_path = os.path.join(args.outdir, "task_cycles_summary.txt")

    plot_hist(cycles, hist_path, args.bins)
    plot_cdf(cycles, cdf_path)
    plot_box_by_scenario(rows, box_path, args.max_scenarios)
    write_summary(cycles, summary_path)

    print(f"[完成] 数据行数={len(rows)}")
    print(f"[完成] 直方图: {hist_path}")
    print(f"[完成] CDF图 : {cdf_path}")
    print(f"[完成] 箱线图: {box_path}")
    print(f"[完成] 统计文件: {summary_path}")


if __name__ == "__main__":
    main()
