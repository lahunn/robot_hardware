import struct
import numpy as np
import asyncio
from .hal import MPAccelHAL
from .primitives import MPAccelMath
from .defs import MPAccelDefs

class SASManager:
    """
    Manages the Spatially Aware Scheduler (SAS).
    Handles motion task submission, hardware triggering, and result retrieval.
    """
    def __init__(self, hal: MPAccelHAL):
        self.hal = hal

    def pack_task(self, motion_id: int, count: int, start_q: np.ndarray, delta_q: np.ndarray) -> bytes:
        """
        Pack a motion task into the 32-byte hardware format.
        Ref: sas_motion_config_t in sas_pkg.sv
        Structure (MSB to LSB): 
        [motion_id(16), pose_count(16), step_delta(7*16), start_pose(7*16)]
        """
        # 1. Convert float angles to Q3.13 fixed point
        start_fixed = [MPAccelMath.float_to_q313(q) for q in start_q]
        delta_fixed = [MPAccelMath.float_to_q313(dq) for dq in delta_q]

        # 2. Pack using struct (Little Endian for AXI)
        return struct.pack("<7h7hHH", 
            *start_fixed,  # [111:0]
            *delta_fixed,  # [223:112]
            count,         # [239:224]
            motion_id      # [255:240]
        )

    async def submit_batch(self, tasks: list):
        """
        Submit a batch of motion tasks to the SAS Metadata RAM.
        tasks: List of dicts {'start_q': [], 'delta_q': [], 'count': int}
        """
        if len(tasks) > MPAccelDefs.MAX_TASKS:
            raise ValueError(f"Batch size {len(tasks)} exceeds hardware limit of 16.")

        batch_payload = b""
        for i, task in enumerate(tasks):
            batch_payload += self.pack_task(
                motion_id=i, 
                count=task['count'], 
                start_q=task['start_q'], 
                delta_q=task['delta_q']
            )

        # Write entire block to SAS RAM
        await self.hal.write_block(MPAccelDefs.ADDR_SAS_RAM_BASE, batch_payload)

    async def start(self):
        """Trigger the hardware to start processing the batch."""
        await self.hal.write32(MPAccelDefs.REG_CTRL, MPAccelDefs.CTRL_START)

    async def soft_reset(self):
        """Perform a hardware soft reset."""
        await self.hal.write32(MPAccelDefs.REG_CTRL, MPAccelDefs.CTRL_SOFT_RST)
        # Optimized for both HW and SIM: 1us is plenty for reset propagation
        await self.hal.sleep(1e-6)

    async def wait_for_done(self, timeout_ms: int = 1000) -> bool:
        """
        Poll the status register until the DONE bit is set.
        Returns True if successful, False on timeout.
        """
        import time
        start_time = time.time()
        while (time.time() - start_time) * 1000 < timeout_ms:
            status = await self.hal.read32(MPAccelDefs.REG_STATUS)
            if status & MPAccelDefs.STATUS_DONE:
                return True
            # Increased polling frequency for simulation performance
            await self.hal.sleep(1e-6)
        return False

    async def get_collision_map(self) -> int:
        """
        Read the 16-bit collision bitmap from hardware.
        Bit i = 1 means Motion ID i has a collision.
        """
        val = await self.hal.read32(MPAccelDefs.REG_COLLISION_MAP)
        return val & 0xFFFF

    async def get_motion_results(self, num_tasks: int) -> list:
        """
        Helper to get results as a list of booleans (True = Safe, False = Collision).
        """
        bitmap = await self.get_collision_map()
        return [not bool((bitmap >> i) & 0x1) for i in range(num_tasks)]
