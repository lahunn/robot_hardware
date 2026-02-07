from .hal import MPAccelHAL
from .sgu import SGUManager
from .cdu import CDUManager
from .sas import SASManager
from .defs import MPAccelDefs
import numpy as np

class MPAccelDriver:
    """
    Top-level driver for the MPAccel hardware accelerator.
    Optimized for high-throughput batch processing and vectorized math.
    """
    def __init__(self, base_addr: int = None, size: int = 0x10000, hal: MPAccelHAL = None):
        if hal is not None:
            self.hal = hal
        else:
            if base_addr is None:
                raise ValueError("base_addr must be provided if no hal instance is given.")
            self.hal = MPAccelHAL(base_addr, size)

        self.sgu = SGUManager(self.hal)
        self.cdu = CDUManager(self.hal)
        self.sas = SASManager(self.hal)
        
        # Internal task queue for batching
        self._batch_queue = []

    async def init_robot(self, robot_config: dict):
        """Load robot kinematic parameters and sphere models using aggregated writes."""
        await self.sas.soft_reset()
        await self.sgu.load_robot_model(robot_config)

    async def update_environment(self, octree_nodes: list):
        """Load environment octree into hardware CDU cores using AXI Full Burst."""
        await self.cdu.load_octree(octree_nodes)

    def add_edge_task(self, state: np.ndarray, new_state: np.ndarray, eps: float):
        """Add a collision detection task to the local queue."""
        disp = new_state - state
        dist = np.linalg.norm(disp)
        
        K = max(1, int(dist / eps))
        delta_q = disp / K
        count = K + 1
        
        task = {
            'start_q': state,
            'delta_q': delta_q,
            'count': count
        }
        self._batch_queue.append(task)

    async def execute_batch(self) -> list:
        """
        Execute all queued tasks, automatically chunking into hardware-limit sizes (16).
        Returns a single combined list of results.
        """
        if not self._batch_queue:
            return []

        all_results = []
        
        # Automatically process in chunks of 16 (Hardware limit)
        for i in range(0, len(self._batch_queue), MPAccelDefs.MAX_TASKS):
            chunk = self._batch_queue[i : i + MPAccelDefs.MAX_TASKS]
            num_tasks = len(chunk)

            # Submit and trigger hardware
            await self.sas.submit_batch(chunk)
            await self.sas.start()
            
            # Wait for hardware state machine to complete
            if not await self.sas.wait_for_done():
                raise TimeoutError(f"MPAccel timed out on batch chunk {i//16}")
                
            # Retrieve results for this chunk
            chunk_results = await self.sas.get_motion_results(num_tasks)
            all_results.extend(chunk_results)

        # Clear queue after full execution
        self._batch_queue = []
        return all_results

    async def check_edge_sync(self, state: np.ndarray, new_state: np.ndarray, eps: float) -> bool:
        """Synchronous single-edge helper."""
        self._batch_queue = []
        self.add_edge_task(state, new_state, eps)
        results = await self.execute_batch()
        return results[0]

    def close(self):
        """Release mapping resources."""
        self.hal.close()