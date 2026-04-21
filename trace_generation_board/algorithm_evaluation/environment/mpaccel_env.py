import numpy as np
import asyncio
from typing import List, Tuple, Dict, Any
from trace_generation_board.core.collision.mpaccel.driver import MPAccelDriver

class MPAccelEnv:
    def __init__(self, driver: MPAccelDriver, robot_config: Dict[str, Any], obstacles: List[Tuple[np.ndarray, np.ndarray]], bound=None, eps=0.1, verifier=None):
        """
        MPAccel 硬件加速环境适配器
        """
        self.driver = driver
        self.robot_config = robot_config
        self.obstacles = obstacles
        self.eps = eps
        self.verifier = verifier
        
        # 算法需要的属性
        self.config_dim = 7 # MPAccel 针对 7-DOF 机器人优化
        if bound is None:
            self.bound = [(-np.pi, np.pi)] * self.config_dim
        else:
            self.bound = bound
            
        self.init_state = np.zeros(self.config_dim)
        self.goal_state = np.zeros(self.config_dim)
        
        self._collision_checks = 0

    async def init_hardware(self):
        """初始化硬件机器人和环境"""
        print("[INFO] Initializing MPAccel hardware...")
        await self.driver.init_robot(self.robot_config)
        await self.driver.update_environment(self.obstacles)
        self._collision_checks = 0

    async def _state_fp_probe(self, state: np.ndarray) -> Tuple[bool, Dict, List]:
        """单点碰撞检测 (通过长度为 0 的边来实现)"""
        self._collision_checks += 1
        # 在硬件中，起止点相同即为单点检测
        is_free = await self.driver.check_edge_immediate(state, state)
        
        if self.verifier:
            v_free, _, _ = self.verifier._state_fp_probe(state)
            if is_free != v_free:
                print(f"[VERIFIER] State Mismatch at #{self._collision_checks}: HW={is_free}, CPU={v_free}")
        
        return is_free, {}, []

    async def _edge_fp_probe(self, state1: np.ndarray, state2: np.ndarray) -> Tuple[bool, Dict, List]:
        """边碰撞检测"""
        self._collision_checks += 1
        is_free = await self.driver.check_edge_immediate(state1, state2, eps=self.eps)
        
        if self.verifier:
            v_free, _, _ = self.verifier._edge_fp_probe(state1, state2)
            if is_free != v_free:
                print(f"[VERIFIER] Edge Mismatch at #{self._collision_checks}: HW={is_free}, CPU={v_free}")
                
        return is_free, {}, []

    def collision_check_count(self):
        return self._collision_checks
        
    def set_problem(self, start, goal):
        self.init_state = start
        self.goal_state = goal
