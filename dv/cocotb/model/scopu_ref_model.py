import sys
import os
import numpy as np
import torch
import math

# Add project root to path
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../"))
if PROJECT_ROOT not in sys.path:
    sys.path.append(PROJECT_ROOT)

try:
    from trace_generation.core.robot.modular_env import ModularEnv
except ImportError as e:
    ModularEnv = None

class SCopuRefModel:
    """
    S-COPU Reference Model based on ModularEnv.
    Uses 'sphere' collision model to match S-COPU hardware logic.
    """
    def __init__(self, robot_name="iiwa", device="cuda:0"):
        self.enabled = False
        if ModularEnv:
            try:
                # Initialize ModularEnv with sphere collision model
                # Note: SphereEnvGeometric currently hardcodes device internally, 
                # but we pass parameters for future compatibility.
                self.modular_env = ModularEnv(
                    robot_name=robot_name,
                    collision_model_type="sphere",
                    enable_self_collision=False,
                )
                self.env = self.modular_env.robot_env
                self.analyzer = self.modular_env.collision_env.detector.sphere_analyzer
                self.enabled = True
            except Exception as e:
                print(f"Failed to init ModularEnv: {e}")
                self.modular_env = None

    def load_obstacles(self, obstacles):
        """
        Load obstacles into the environment.
        obstacles: List of (center, half_ext) - matches test_batch_correctness.py format
        """
        if not self.enabled or not self.modular_env:
            return
            
        # Standardize format: ModularEnv.load_obstacles expects [(halfExtents, basePosition), ...]
        formatted_obstacles = []
        for item in obstacles:
            if len(item) == 2:
                p1, p2 = item
                # test_batch_correctness.py passes (center, half_ext)
                # ModularEnv expects (halfExtents, basePosition)
                formatted_obstacles.append((p2, p1))
        
        self.modular_env.load_obstacles(formatted_obstacles)

    def check_collision(self, joint_angles):
        """
        Check collision using ModularEnv.
        Returns: Boolean (True if collision)
        """
        if not self.enabled or not self.modular_env:
            return False
            
        # ModularEnv._state_fp returns True if FREE (no collision)
        is_free = self.modular_env._state_fp(np.array(joint_angles))
        return not is_free

    def get_links_pos(self, config_angles):
        """Get link positions for debugging."""
        if not self.enabled:
            return []
        return self.modular_env.get_robot_points(config_angles, end_point=False)

    def get_expected_spheres(self, joint_angles):
        """Get expected sphere positions [x, y, z, r] in world frame."""
        if not self.enabled or not self.analyzer:
            return np.array([])
        
        q_tensor = torch.tensor(joint_angles, dtype=torch.float32, device=self.analyzer.device).unsqueeze(0)
        world_spheres = self.analyzer.get_world_spheres(q_tensor)
        return world_spheres

    def close(self):
        if self.enabled and self.modular_env:
            self.modular_env.close()
