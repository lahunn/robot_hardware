import numpy as np
from typing import List, Optional
from .collision_env import CollisionEnv
from .mpaccel.driver import MPAccelDriver

class MPAccelCollisionEnv:
    """
    MPAccel-Accelerated Collision Environment.
    Acts as a drop-in high-performance replacement for CollisionEnv.
    Uses the MPAccel hardware via its Python driver.
    """

    def __init__(
        self,
        robot_env,
        base_addr: int,
        robot_config: dict,
        RRT_EPS: float = 0.1,
    ):
        """
        Initialize the hardware-accelerated environment.
        
        Args:
            robot_env: RobotEnv instance.
            base_addr: AXI base address of the MPAccel hardware.
            robot_config: Robot geometry and kinematic config for SGU.
            RRT_EPS: Step size for interpolation.
        """
        self.robot_env = robot_env
        self.RRT_EPS = RRT_EPS
        
        # Initialize the hardware driver
        self.driver = MPAccelDriver(base_addr=base_addr)
        
        # 1. Initialize Robot Model (SGU)
        # This is a one-time cost
        import asyncio
        try:
            # Try to use current loop or run once
            loop = asyncio.get_event_loop()
            if loop.is_running():
                # Note: In production systems, initialization should happen 
                # before the main planning loop starts.
                # Here we use a safe blocking approach for script usage.
                import concurrent.futures
                with concurrent.futures.ThreadPoolExecutor() as executor:
                    executor.submit(asyncio.run, self.driver.init_robot(robot_config)).result()
            else:
                loop.run_until_complete(self.driver.init_robot(robot_config))
        except RuntimeError:
            asyncio.run(self.driver.init_robot(robot_config))

        # Placeholder for data logging compatibility
        self.config_list = []

    def load_obstacles(self, octree_data: list):
        """
        Load environment octree into MPAccel CDU cores.
        """
        import asyncio
        asyncio.run(self.driver.update_environment(octree_data))

    def _state_fp(self, state: np.ndarray) -> bool:
        """
        Check a single state for collision using hardware.
        """
        # A single state is treated as an edge with 0 delta and count=1
        return self._edge_fp(state, state)

    def _edge_fp(self, state: np.ndarray, new_state: np.ndarray) -> bool:
        """
        Hardware-accelerated edge check.
        Replaces the discretization loop with a single SAS task.
        """
        import asyncio
        # Synchronous wrapper for the driver's async check
        is_safe = asyncio.run(self.driver.check_edge_sync(state, new_state, self.RRT_EPS))
        
        # Maintain a simple log for consistency
        self.config_list.append(np.array([state, new_state]))
        
        return is_safe

    def check_edges_batch(self, edges: List[tuple]) -> List[bool]:
        """
        High-throughput batch interface.
        Submit up to hundreds of edges at once.
        """
        for start, end in edges:
            self.driver.add_edge_task(start, end, self.RRT_EPS)
        
        import asyncio
        return asyncio.run(self.driver.execute_batch())

    def close(self):
        """Release hardware mapping."""
        self.driver.close()
