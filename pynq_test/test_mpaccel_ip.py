#!/usr/bin/env python3
"""Simple PYNQ-side MPACCEL IP availability test.

Default checks:
1) Load bitstream (optional)
2) Find MPACCEL IP in overlay
3) Read core status registers
4) Do a safe CSR write/read sanity check
5) Pulse soft reset and re-read status

Optional:
- --driver-smoke: run a tiny MPAccelDriver flow for end-to-end smoke testing.
- --simple-cd: run several simple collision-detection edge cases and print results.
"""

from __future__ import annotations

import argparse
import asyncio
import importlib
import sys
import gc
import time
from pathlib import Path
from typing import Optional


def _repo_root() -> Path:
    return Path(__file__).resolve().parents[1]


def _default_bit_path() -> Path:
    return _repo_root() / "ready_to_test" / "ps_mpa.bit"


def _import_project_modules() -> None:
    root = _repo_root()
    if str(root) not in sys.path:
        sys.path.insert(0, str(root))


def _find_ip_name(overlay, preferred: Optional[str]) -> str:
    ip_dict = getattr(overlay, "ip_dict", {})
    if preferred:
        if preferred not in ip_dict:
            known = ", ".join(sorted(ip_dict.keys())) if ip_dict else "<none>"
            raise RuntimeError(
                f"IP '{preferred}' not found in overlay. Available IPs: {known}"
            )
        return preferred

    candidates = [name for name in ip_dict.keys() if "mpa" in name.lower()]
    if not candidates:
        known = ", ".join(sorted(ip_dict.keys())) if ip_dict else "<none>"
        raise RuntimeError(
            "Cannot auto-detect MPACCEL IP. "
            f"Please set --ip-name. Available IPs: {known}"
        )
    return candidates[0]


def _csr_sanity(ip) -> None:
    from trace_generation_board.core.collision.mpaccel.config import (
        ADDR_CSR_BASE, OFF_CTRL, OFF_STATUS, OFF_COLLISION_MAP, OFF_MOTION_STATUS
    )
    
    print("[INFO] Reading initial CSR registers...")
    status0 = ip.read(ADDR_CSR_BASE + OFF_STATUS)
    coll0 = ip.read(ADDR_CSR_BASE + OFF_COLLISION_MAP)
    motion0 = ip.read(ADDR_CSR_BASE + OFF_MOTION_STATUS)
    print(f"[INFO] STATUS=0x{status0:08X}, COLLISION_MAP=0x{coll0:08X}, MOTION_STATUS=0x{motion0:08X}")

    print("[INFO] CSR write/read sanity (write 0x6 to CTRL)...")
    ip.write(ADDR_CSR_BASE + OFF_CTRL, 0x0000_0006)
    ctrl_rd = ip.read(ADDR_CSR_BASE + OFF_CTRL)
    print(f"[INFO] CTRL readback = 0x{ctrl_rd:08X}")

    print("[INFO] Soft reset pulse...")
    ip.write(ADDR_CSR_BASE + OFF_CTRL, 0x8000_0000)
    ip.write(ADDR_CSR_BASE + OFF_CTRL, 0x0000_0000)

    status1 = ip.read(ADDR_CSR_BASE + OFF_STATUS)
    coll1 = ip.read(ADDR_CSR_BASE + OFF_COLLISION_MAP)
    motion1 = ip.read(ADDR_CSR_BASE + OFF_MOTION_STATUS)
    print(f"[INFO] After soft reset: STATUS=0x{status1:08X}, COLLISION_MAP=0x{coll1:08X}, MOTION_STATUS=0x{motion1:08X}")


async def _run_driver_smoke(ip) -> None:
    from trace_generation_board.core.collision.mpaccel.driver import MPAccelDriver
    from trace_generation_board.core.collision.mpaccel.hal_pynq import PynqHALAdapter
    from trace_generation_board.core.collision.mpaccel.config import (
        pack_sas_motion_config, ADDR_SAS_BASE
    )
    import numpy as np

    print("[INFO] Running driver smoke flow...")
    hal = PynqHALAdapter(ip)
    driver = MPAccelDriver(hal=hal)

    robot_config = {
        "links": [
            {"rot_id": 0, "t": [0.1, 0.0, 0.0], "active": True, "joint_idx": 0, "spheres": [[0.0, 0.0, 0.0, 0.05**2]]},
            {"rot_id": 0, "t": [0.1, 0.0, 0.0], "active": True, "joint_idx": 1, "spheres": [[0.0, 0.0, 0.0, 0.05**2]]},
        ]
    }
    obstacles = [([0.5, 0.0, 0.5], [0.05, 0.05, 0.05])]

    await driver.init_robot(robot_config)
    await driver.update_environment(obstacles)

    zero_pose = [0.0] * 7
    for slot in range(16):
        words = pack_sas_motion_config(slot, 0, zero_pose, zero_pose)
        base_addr = ADDR_SAS_BASE + slot * 32
        for word_idx, word_val in enumerate(words):
            await hal.write(base_addr + word_idx * 4, word_val)

    driver.add_edge_task(np.array([0.0]*7), np.array([0.1]*7), eps=0.02)
    results = await driver.execute_batch()
    print(f"[INFO] Driver smoke result: {results}")


async def _run_simple_collision_cases(ip) -> None:
    from trace_generation_board.core.collision.mpaccel.driver import MPAccelDriver
    from trace_generation_board.core.collision.mpaccel.hal_pynq import PynqHALAdapter
    from trace_generation_board.core.collision.mpaccel.config import (
        pack_sas_motion_config, ADDR_SAS_BASE, ADDR_CSR_BASE, OFF_COLLISION_MAP
    )
    import numpy as np

    print("[INFO] Running simple collision-detection cases...")
    hal = PynqHALAdapter(ip)
    driver = MPAccelDriver(hal=hal)

    robot_config = {
        "links": [
            {"rot_id": 0, "t": [0.1, 0.0, 0.0], "active": True, "joint_idx": 0, "spheres": [[0.0, 0.0, 0.0, 0.05**2]]},
            {"rot_id": 0, "t": [0.1, 0.0, 0.0], "active": True, "joint_idx": 1, "spheres": [[0.0, 0.0, 0.0, 0.05**2]]},
        ]
    }
    obstacles = [([0.5, 0.0, 0.5], [0.05, 0.05, 0.05])]

    await driver.init_robot(robot_config)
    await driver.update_environment(obstacles)

    zero_pose = [0.0] * 7
    for slot in range(16):
        words = pack_sas_motion_config(slot, 0, zero_pose, zero_pose)
        base_addr = ADDR_SAS_BASE + slot * 32
        for word_idx, word_val in enumerate(words):
            await hal.write(base_addr + word_idx * 4, word_val)

    cases = [
        (np.array([0.0] * 7), np.array([0.0] * 7), 0.05),
        (np.array([0.0] * 7), np.array([0.1] * 7), 0.02),
        (np.array([0.0] * 7), np.array([0.5] * 7), 0.02),
    ]

    for start, end, eps in cases:
        driver.add_edge_task(start, end, eps=eps)

    results = await driver.execute_batch()
    collision_map = await hal.read(ADDR_CSR_BASE + OFF_COLLISION_MAP)

    print("[INFO] Simple CD results (True=collision-free, False=collision):")
    for idx, ok in enumerate(results):
        print(f"[INFO]   case[{idx}] -> {'FREE' if ok else 'COLLISION'}")
    print(f"[INFO] Collision bitmap = 0x{collision_map:08X}")


async def run_test_sequence(args) -> None:
    _import_project_modules()
    Overlay = importlib.import_module("pynq").Overlay
    
    ol = None
    ip = None
    
    try:
        bit_path = Path(args.bit).expanduser().resolve()
        if not bit_path.exists():
            print(f"[ERROR] Bitstream not found: {bit_path}")
            return
            
        print(f"[INFO] Loading overlay from: {bit_path}")
        ol = Overlay(str(bit_path), download=not args.no_download)
        
        ip_name = _find_ip_name(ol, args.ip_name)
        ip = getattr(ol, ip_name)
        print(f"[INFO] Target IP: {ip_name}")

        _csr_sanity(ip)

        if args.driver_smoke:
            await _run_driver_smoke(ip)

        if args.simple_cd:
            await _run_simple_collision_cases(ip)

        print("[PASS] MPACCEL IP test sequence completed successfully.")

    finally:
        # Step 1: Explicitly clear references
        if ip is not None: del ip
        if ol is not None: del ol
        
        # Step 2: Force GC while loop is still Active
        gc.collect()
        
        # Step 3: Tiny pause to allow UIO handles to close
        await asyncio.sleep(0.1)


def main() -> int:
    parser = argparse.ArgumentParser(description="Simple MPACCEL availability test on PYNQ")
    parser.add_argument("--bit", type=str, default=str(_default_bit_path()))
    parser.add_argument("--ip-name", type=str, default=None)
    parser.add_argument("--no-download", action="store_true")
    parser.add_argument("--driver-smoke", action="store_true")
    parser.add_argument("--simple-cd", action="store_true")

    args = parser.parse_args()

    # Create loop manually
    loop = asyncio.new_event_loop()
    asyncio.set_event_loop(loop)
    
    try:
        loop.run_until_complete(run_test_sequence(args))
        return 0
    except Exception as exc:
        print(f"[FAIL] MPACCEL test failed: {exc}")
        import traceback
        traceback.print_exc()
        return 1
    finally:
        # Step 4: Final GC and then close the loop
        gc.collect()
        loop.close()
        # Step 5: Final silence if any late GC happens
        sys.stderr.flush()


if __name__ == "__main__":
    raise SystemExit(main())
