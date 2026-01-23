import sys
import os
import numpy as np
import torch
import math
import pybullet as p_module

# Add project root to path
# Assumes this file is in dv/cocotb/model/
# Root is ../../../
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../"))
if PROJECT_ROOT not in sys.path:
    sys.path.append(PROJECT_ROOT)

try:
    from trace_generation.core.robot.environment import RobotEnv
    from trace_generation.core.robot.sphere_analyzer import RobotSphereAnalyzer
except ImportError as e:
    # Allow import failure during CI/generation if tools aren't present
    # But print warning
    # print(f"Warning: trace_generation reference model import failed: {e}")
    RobotEnv = None
    RobotSphereAnalyzer = None

class SCopuRefModel:
    """
    S-COPU Reference Model based on PyBullet (RobotEnv) and CuRobo (RobotSphereAnalyzer).
    """
    def __init__(self, robot_name="franka", device="cpu"):
        self.enabled = False
        if RobotEnv and RobotSphereAnalyzer:
            self.enabled = True
            self.robot_name = robot_name
            self.device = device
            
            # Initialize Sphere Analyzer (CuRobo) for Reference Spheres
            try:
                self.analyzer = RobotSphereAnalyzer(robot_name=robot_name, device=device)
            except Exception as e:
                print(f"Failed to init RobotSphereAnalyzer: {e}")
                self.analyzer = None

            # Initialize Environment (PyBullet) for Collision Ground Truth
            try:
                self.env = RobotEnv(robot_name=robot_name, OBB_GUI=False, enable_self_collision=True)
            except Exception as e:
                print(f"Failed to init RobotEnv: {e}")
                self.env = None

    def get_links_pos(self, config_angles):
        """
        Get link positions for debugging.
        """
        if not self.enabled or not self.env:
            return []
        return self.env.get_robot_points(config_angles, end_point=False)

    def get_expected_spheres(self, joint_angles):
        """
        Get expected sphere positions [x, y, z, r] in world frame.
        joint_angles: List or Array of joint angles (radians).
        Returns: Numpy array [N, 4] where N is number of spheres.
        """
        if not self.enabled or not self.analyzer:
            return np.array([])
        
        # Ensure input is suitable for pytorch
        # joint_angles might be a list of floats
        q_tensor = torch.tensor(joint_angles, dtype=torch.float32, device=self.analyzer.device).unsqueeze(0)
        
        # Get world spheres from CuRobo model
        # Returns [x, y, z, r]
        world_spheres = self.analyzer.get_world_spheres(q_tensor)
        
        # world_spheres is a numpy array (because get_world_spheres calls .cpu().numpy())
        return world_spheres

    def check_collision(self, joint_angles):
        """
        Check collision using PyBullet environment.
        Returns: Boolean (True if collision)
        """
        if not self.enabled or not self.env:
            return False
            
        self.env.set_config(joint_angles)
        
        # Perform collision check
        # This checks self-collision (if enabled) and environment collision
        # Utilizes the stored physics client ID
        contact_points = p_module.getContactPoints(self.env.robotId, physicsClientId=self.env.physics_client)
        
        return len(contact_points) > 0

    def convert_to_hw_format(self, spheres_array):
        """
        Convert [x, y, z, r] to dictionary mirroring hardware format (squared radius).
        """
        hw_spheres = []
        for s in spheres_array:
            x, y, z, r = s
            hw_spheres.append({
                'cx': x,
                'cy': y,
                'cz': z,
                'radius_sq': r * r
            })
        return hw_spheres

    def close(self):
        if self.env:
            self.env.close()
