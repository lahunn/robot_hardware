import numpy as np
import asyncio
from typing import List, Dict, Any, Tuple
from .config import *
from .hal import MPAccelHAL

class MPAccelDriver:
    @staticmethod
    def get_default_iiwa_config() -> Dict[str, Any]:
        """
        Returns a fixed 7-DOF IIWA robot configuration for the hardware accelerator.
        These parameters match the hardware representation extracted during DV verification.
        """
        links = [
            {
                "name": "iiwa7_link_0", "rot_id": 0, "t": [0.0, 0.0, 0.0],
                "active": True, "is_last": False, "axis_type": 3, "joint_idx": 0, "invert_axis": 0,
                "spheres": []
            },
            {
                "name": "iiwa7_link_1", "rot_id": 0, "t": [0.0, 0.0, 0.15],
                "active": True, "is_last": False, "axis_type": 2, "joint_idx": 0, "invert_axis": 0,
                "spheres": [[0.0, 0.0, 0.0, 0.007225], [0.0, -0.05, 0.10, 0.005625], [0.0, -0.05, 0.18, 0.007225]]
            },
            {
                "name": "iiwa7_link_2", "rot_id": 12, "t": [0.0, 0.0, 0.19],
                "active": True, "is_last": False, "axis_type": 2, "joint_idx": 1, "invert_axis": 0,
                "spheres": [[0.0, 0.0, 0.0, 0.007225], [0.0, 0.02, 0.06, 0.005625], [0.0, 0.10, 0.03, 0.005625], [0.0, 0.18, 0.0, 0.007225]]
            },
            {
                "name": "iiwa7_link_3", "rot_id": 12, "t": [0.0, 0.21, 0.0],
                "active": True, "is_last": False, "axis_type": 2, "joint_idx": 2, "invert_axis": 0,
                "spheres": [[0.0, 0.0, 0.08, 0.007225], [0.0, 0.06, 0.16, 0.005625], [0.0, 0.05, 0.22, 0.005625]]
            },
            {
                "name": "iiwa7_link_4", "rot_id": 1, "t": [0.0, 0.0, 0.19],
                "active": True, "is_last": False, "axis_type": 2, "joint_idx": 3, "invert_axis": 0,
                "spheres": [[0.0, 0.0, 0.0, 0.007225], [0.0, 0.0, 0.05, 0.005625], [0.0, 0.07, 0.05, 0.004225], [0.0, 0.11, 0.03, 0.004225], [0.0, 0.15, 0.01, 0.005625]]
            },
            {
                "name": "iiwa7_link_5", "rot_id": 12, "t": [0.0, 0.21, 0.0],
                "active": True, "is_last": False, "axis_type": 2, "joint_idx": 4, "invert_axis": 0,
                "spheres": [[0.0, 0.0, 0.02, 0.007225], [0.0, 0.03, 0.07, 0.004225], [0.0, 0.08, 0.13, 0.003025]]
            },
            {
                "name": "iiwa7_link_6", "rot_id": 1, "t": [0.0, 0.0607, 0.19],
                "active": True, "is_last": False, "axis_type": 2, "joint_idx": 5, "invert_axis": 0,
                "spheres": [[0.0, 0.0, 0.0, 0.004225], [0.0, 0.0, 0.05, 0.007225], [0.0, -0.04, 0.075, 0.004225], [0.0, 0.085, 0.06, 0.0049]]
            },
            {
                "name": "iiwa7_link_7", "rot_id": 12, "t": [0.0, 0.081, 0.0607],
                "active": True, "is_last": True, "axis_type": 2, "joint_idx": 6, "invert_axis": 0,
                "spheres": []
            }
        ]
        return {"links": links}

    def __init__(self, hal: MPAccelHAL):
        """
        Main driver for the MPAccel hardware.
        Args:
            hal: Hardware Abstraction Layer (PynqHALAdapter or CocotbHALAdapter)
        """
        self.hal = hal
        self.queued_tasks = []
        # Mutex to ensure atomic access to the AXI bus and hardware pipeline
        self.hw_lock = asyncio.Lock()
        self.last_cycle_count = 0
        self.total_hw_cycles = 0

    async def init_robot(self, robot_config: Dict[str, Any]):
        """
        Configures the robot geometry (LLUT, URDF parameters, and local spheres).
        """
        async with self.hw_lock:
            # First, clear all SAS slots to prevent garbage data from running
            for i in range(16):
                # 32 bytes of zeros
                base_addr = ADDR_SAS_BASE + i * 32
                for word_idx in range(8):
                    await self.hal.write(base_addr + word_idx * 4, 0)
            
            links = robot_config.get("links", [])
            current_geom_row = 0
            # ... rest of init_robot logic ...

            for i, link in enumerate(links[:MAX_LINKS]):
                spheres = link.get("spheres", [])
                cnt = len(spheres)
                is_last = (i == len(links) - 1)
                
                # 1. Config LLUT (Lookup Table for sphere counts and start rows)
                llut_val = pack_llut_entry(cnt, current_geom_row)
                addr_llut = ADDR_SGU_BASE + OFF_SGU_LLUT + i * 4
                await self.hal.write(addr_llut, llut_val)

                # 2. Link URDF Parameters (tx, ty, tz, rotation, etc.)
                w0, w1 = pack_link_params(
                    rot_id=link.get("rot_id", 0),
                    tx=link["t"][0], ty=link["t"][1], tz=link["t"][2],
                    active=link.get("active", True),
                    is_last=is_last,
                    axis_type=link.get("axis_type", 3), # Default to fixed axis
                    joint_idx=link.get("joint_idx", 0),
                    invert_axis=bool(link.get("invert_axis", 0))
                )
                addr_urdf = ADDR_SGU_BASE + OFF_SGU_URDF + i * 8
                await self.hal.write(addr_urdf, w0)
                await self.hal.write(addr_urdf + 4, w1)

                # 3. Sphere Geometries (Local coordinates relative to link)
                # SGU_GEOM uses 32-byte rows (one row per 4 spheres)
                for si, s in enumerate(spheres[:MAX_SPHERES]):
                    row = current_geom_row + (si // 4)
                    lane = si % 4
                    sw0, sw1 = pack_sphere_geom(s[0], s[1], s[2], s[3])
                    # addr = row_base + lane_offset
                    addr_geom = ADDR_SGU_BASE + OFF_SGU_GEOM + row * 32 + lane * 8
                    await self.hal.write(addr_geom, sw0)
                    await self.hal.write(addr_geom + 4, sw1)
                
                # Update current_geom_row based on packed rows
                current_geom_row += (cnt + 3) // 4

    async def update_environment(self, obstacles: List[Tuple[np.ndarray, np.ndarray]]):
        """
        Initializes the linear octree environment in the CDU cores.
        """
        async with self.hw_lock:
            octree_data = generate_octree_data(obstacles)
            for i, val in enumerate(octree_data):
                # Write to the Octree memory base
                await self.hal.write(ADDR_CDU_BASE + i * 4, val)

    async def clear_cycle_counter(self):
        """
        Actively clears the hardware cycle counter by pulsing bit 29 of REG_CTRL.
        """
        async with self.hw_lock:
            await self._clear_cycle_counter_internal()

    async def _clear_cycle_counter_internal(self):
        """Internal clear without lock acquisition."""
        # Write 1 to bit 29 (cnt_clear)
        await self.hal.write(ADDR_CSR_BASE + OFF_CTRL, (1 << 29))
        self.total_hw_cycles = 0

    def add_edge_task(self, state_start: np.ndarray, state_end: np.ndarray, eps: float = 0.05):
        """
        Adds a motion segment task to the local queue.
        Calculates required interpolation steps based on epsilon.
        """
        diff = state_end - state_start
        dist = np.linalg.norm(diff)
        steps = max(1, int(dist / eps))
        # Step delta per hardware tick
        delta = diff / steps
        
        self.queued_tasks.append({
            "start": state_start.tolist(),
            "delta": delta.tolist(),
            "count": steps
        })

    async def execute_batch(self) -> List[bool]:
        """
        Submits up to 16 tasks to hardware SAS RAM and triggers execution.
        Returns a list of booleans: True if collision-free, False if collision detected.
        """
        async with self.hw_lock:
            if not self.queued_tasks:
                return []

            # SAS supports up to 16 logical motions in one batch
            num_tasks = min(len(self.queued_tasks), 16)
            tasks_to_run = self.queued_tasks[:num_tasks]
            self.queued_tasks = self.queued_tasks[num_tasks:]

            # 1. Upload task metadata to SAS RAM
            for i, task in enumerate(tasks_to_run):
                # Returns 8 32-bit words
                words = pack_sas_motion_config(
                    motion_id=i,
                    pose_count=task["count"],
                    start_pose=task["start"],
                    step_delta=task["delta"]
                )
                base_addr = ADDR_SAS_BASE + i * 32
                for word_idx, val in enumerate(words):
                    await self.hal.write(base_addr + word_idx * 4, val)

            # 1.1 Clear all remaining unused slots to prevent re-running old tasks
            for j in range(num_tasks, 16):
                # Word 7 of sas_motion_config_t contains [pose_count, motion_id]. 
                # Setting it to 0 ensures hardware sees an invalid task and skips it.
                await self.hal.write(ADDR_SAS_BASE + j * 32 + 28, 0)

            # 1.2 Clear cycle counter before starting
            await self._clear_cycle_counter_internal()

            # 2. Trigger start (Bit 0 of REG_CTRL)
            # Read current value to preserve mode and other settings
            ctrl_val = await self.hal.read(ADDR_CSR_BASE + OFF_CTRL)
            # Set step_size to 3 (bits 7:3) and start to 1 (bit 0)
            # (3 << 3) = 24 (0x18). Mask 0xF9 clears step_size and start bit.
            new_ctrl = (ctrl_val & ~0xF9) | (3 << 3) | 1
            await self.hal.write(ADDR_CSR_BASE + OFF_CTRL, new_ctrl)

            # 3. Wait for Hardware Interrupt
            # Typical motion planning takes < 100ms
            await self.hal.wait_for_irq(timeout=1000000)

            # 4. Read Collision Bitmap
            # 1 = Collision found for motion i
            collision_bitmap = await self.hal.read(ADDR_CSR_BASE + OFF_COLLISION_MAP)

            # 4.1 Read Hardware Cycle Counter
            self.last_cycle_count = await self.hal.read(ADDR_CSR_BASE + OFF_CYCLE_COUNT)
            self.total_hw_cycles += self.last_cycle_count
            
            # 5. Clear Interrupt (Bit 30 of CSR_CTRL)
            # Match logic in test_batch_correctness.py
            await self.hal.write(ADDR_CSR_BASE + OFF_CTRL, (1 << 30))
            
            results = []
            for i in range(num_tasks):
                # 1 means hardware DETECTED collision
                collided = (collision_bitmap >> i) & 0x1
                # Return True if FREE (not collided), False if COLLIDED
                results.append(not bool(collided))
                
            return results

    async def check_edge_immediate(self, start: np.ndarray, end: np.ndarray, eps: float = 0.05) -> bool:
        """
        Helper for serial algorithms (like RRT) that need immediate results.
        Flushes previous tasks and executes the requested edge immediately.
        """
        # Save previous queue
        old_queue = self.queued_tasks
        self.queued_tasks = []
        
        self.add_edge_task(start, end, eps)
        # Handle cases where the edge might be split into multiple 16-task batches (unlikely but safe)
        final_ok = True
        while self.queued_tasks:
            batch_res = await self.execute_batch()
            if not all(batch_res):
                final_ok = False
                break
        
        # Restore old queue
        self.queued_tasks = old_queue
        return final_ok
