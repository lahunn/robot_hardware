#!/usr/bin/env python3
import argparse
import asyncio
import importlib
import sys
import time
import numpy as np
from pathlib import Path
from trace_generation_board.core.collision.mpaccel.driver import MPAccelDriver
from trace_generation_board.core.collision.mpaccel.hal import MPAccelHAL
from trace_generation_board.core.collision.mpaccel.config import (
    ADDR_CSR_BASE, OFF_CTRL, OFF_STATUS, OFF_COLLISION_MAP, ADDR_SAS_BASE,
    pack_sas_motion_config
)

# =============================================================================
# 自定义测试用的 HAL 适配器
# =============================================================================

class BenchmarkInterruptHAL(MPAccelHAL):
    """强制使用中断模式的适配器"""
    def __init__(self, ip):
        self.ip = ip
        self.intr = getattr(ip, 'irq_o', getattr(ip, 'interrupt', None))
        if not self.intr:
            raise RuntimeError("Hardware does not support interrupts!")

    async def write(self, addr, data): self.ip.write(int(addr), int(data))
    async def read(self, addr): return int(self.ip.read(int(addr)))

    async def wait_for_irq(self, timeout=1000000):
        await asyncio.wait_for(self.intr.wait(), timeout=timeout/1e6)
        # 清除中断
        ctrl = await self.read(OFF_CTRL)
        await self.write(OFF_CTRL, ctrl | (1 << 30))

class BenchmarkPollingHAL(MPAccelHAL):
    """强制使用纯空转轮询模式的适配器（不带 sleep，追求极限速度）"""
    def __init__(self, ip):
        self.ip = ip

    async def write(self, addr, data): self.ip.write(int(addr), int(data))
    async def read(self, addr): return int(self.ip.read(int(addr)))

    async def wait_for_irq(self, timeout=1000000):
        start = time.perf_counter()
        while True:
            status = await self.read(OFF_STATUS)
            if not (status & 0x1): # busy == 0
                if status & 0x2:   # done == 1
                    break
            if (time.perf_counter() - start) * 1e6 > timeout:
                raise TimeoutError("Polling timeout")

# =============================================================================
# 测试主流程
# =============================================================================

async def run_benchmark_sequence(args) -> None:
    from pynq import Overlay
    
    print(f"[INFO] Loading {args.bit}...")
    ol = Overlay(args.bit)
    ip = getattr(ol, 'mpaccel_top_0')

    try:
        iterations = args.n
        print(f"\n[BENCHMARK] Starting comparison with {iterations} iterations...")
        
        # 准备任务数据
        start_pose = np.zeros(7)
        end_pose = np.ones(7) * 0.1
        
        results = {}

        for mode, hal_class in [("INTERRUPT", BenchmarkInterruptHAL), ("POLLING", BenchmarkPollingHAL)]:
            print(f"[INFO] Testing {mode} mode...")
            hal = hal_class(ip)
            driver = MPAccelDriver(hal)
            
            # 初始化机器人
            robot_config = {
                "links": [{"t": [0.1, 0, 0], "spheres": [[0,0,0,0.01]]} for _ in range(8)]
            }
            await driver.init_robot(robot_config)

            # 开始计时
            t_start = time.perf_counter()
            
            for _ in range(iterations):
                driver.add_edge_task(start_pose, end_pose, eps=0.05)
                await driver.execute_batch()
                
            t_end = time.perf_counter()
            
            total_time = t_end - t_start
            avg_time = (total_time / iterations) * 1000 # ms
            results[mode] = {"total": total_time, "avg": avg_time}
            
            print(f"       Total: {total_time:.4f}s, Avg: {avg_time:.4f}ms per batch")

        # 打印对比结果
        diff = results["INTERRUPT"]["total"] / results["POLLING"]["total"]
        print("\n" + "="*40)
        print(f"RESULTS SUMMARY (N={iterations})")
        print(f"INTERRUPT : {results['INTERRUPT']['avg']:.3f} ms/batch")
        print(f"POLLING   : {results['POLLING']['avg']:.3f} ms/batch")
        print("-" * 40)
        if diff > 1.0:
            print(f"Polling is {diff:.2f}x FASTER than Interrupts")
        else:
            print(f"Interrupts are {1/diff:.2f}x FASTER than Polling")
        print("="*40)

    finally:
        # 显式清理
        del ip
        del ol
        import gc
        gc.collect()
        # 留出一点时间让 UIO 句柄关闭
        await asyncio.sleep(0.1)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bit", type=str, default="ready_to_test/ps_mpa.bit")
    parser.add_argument("--n", type=int, default=500, help="Number of iterations")
    args = parser.parse_args()

    # 加载模块路径
    sys.path.append(str(Path(__file__).resolve().parents[1]))

    # 手动创建并管理循环
    loop = asyncio.new_event_loop()
    asyncio.set_event_loop(loop)

    try:
        loop.run_until_complete(run_benchmark_sequence(args))
    except Exception as e:
        print(f"[ERROR] Benchmark failed: {e}")
        import traceback
        traceback.print_exc()
    finally:
        import gc
        gc.collect()
        loop.close()

if __name__ == "__main__":
    main()
