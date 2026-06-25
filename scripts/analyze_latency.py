import csv
import math
import os

def analyze_csv(file_path):
    if not os.path.exists(file_path):
        print(f"Error: {file_path} not found.")
        return

    data = []
    with open(file_path, 'r') as f:
        reader = csv.DictReader(f)
        for row in reader:
            if row['status'].strip().upper() == 'SUCCESS':
                # 转换数值
                row['sim_time'] = float(row['sim_time'])
                row['total_checks'] = int(row['total_checks'])
                data.append(row)

    if not data:
        print("No success data found.")
        return

    # 1. 按照 sim_time 从小到大排序
    sorted_data = sorted(data, key=lambda x: x['sim_time'])
    
    total_count = len(sorted_data)
    group_size = math.ceil(total_count / 5)

    print(f"--- 规划性能分组统计 (总成功数: {total_count}, 每组约 {group_size} 个) ---")
    print("注：估算硬件耗时已按 (4-core Sim / 4) 计算，对应 16-core 实际硬件。")
    
    # 2. 分为 5 组
    for i in range(5):
        start_idx = i * group_size
        end_idx = min((i + 1) * group_size, total_count)
        
        if start_idx >= total_count:
            break
            
        group = sorted_data[start_idx:end_idx]
        
        # 计算组内统计
        avg_time_raw = sum(item['sim_time'] for item in group) / len(group)
        avg_time_scaled = avg_time_raw / 4.0
        max_time = group[-1]['sim_time']
        min_time = group[0]['sim_time']
        avg_checks = sum(item['total_checks'] for item in group) / len(group)
        
        print(f"\n[Group {i+1}] 延时区间: {min_time*1000:.3f}ms - {max_time*1000:.3f}ms")
        print(f"  - 仿真平均耗时 (Sim): {avg_time_raw*1000:.4f} ms")
        print(f"  - 估算硬件耗时 (HW):  {avg_time_scaled*1000:.4f} ms")
        print(f"  - 平均检测次数: {avg_checks:.1f} checks")

    # 3. 计算所有样本的总平均耗时
    raw_avg_time = sum(item['sim_time'] for item in sorted_data) / total_count
    scaled_avg_time = raw_avg_time / 4.0

    print("\n" + "="*55)
    print(f"所有成功样本的总平均规划延时 (4-core Sim):  {raw_avg_time*1000:.4f} ms")
    print(f"估算的实际硬件总平均规划延时 (16-core HW): {scaled_avg_time*1000:.4f} ms")
    print("="*55)

if __name__ == "__main__":
    analyze_csv('dv/cocotb/system/mpaccel_top/record.csv')
