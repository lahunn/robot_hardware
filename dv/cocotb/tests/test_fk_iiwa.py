import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import math
import numpy as np
import random
import sys
import os

# Add project root to path to find trace_generation
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..")))
from trace_generation.core.robot.environment import RobotEnv
import pybullet as p

def float_to_q214(val):
    val = max(-2.0, min(1.9999, float(val)))
    return int(round(val * 16384)) & 0xFFFF

def float_to_q313(val):
    val = max(-4.0, min(3.9999, float(val)))
    return int(round(val * 8192)) & 0xFFFF

def get_matrix(pos, quat):
    m = np.eye(4)
    m[:3, :3] = np.array(p.getMatrixFromQuaternion(quat)).reshape(3, 3)
    m[:3, 3] = pos
    return m

async def configure_iiwa_precise(dut, env):
    """
    Configure RTL by calculating T_fixed = T_prev_inv * T_curr at q=0.
    """
    robot_id = env.robotId
    rev_joints = env.valid_joints # [1, 2, 3, 4, 5, 6, 7]
    
    # Set robot to zero configuration
    env.set_config([0.0] * 7)
    
    # Parent pose starts as Identity (Base Link)
    # Actually, base link might have an offset. Let's get it.
    base_state = p.getBasePositionAndOrientation(robot_id, physicsClientId=env.physics_client)
    T_prev_world = get_matrix(base_state[0], base_state[1])
    
    for i, j_idx in enumerate(rev_joints):
        # Current link world pose at q=0
        ls = p.getLinkState(robot_id, j_idx, physicsClientId=env.physics_client)
        T_curr_world = get_matrix(ls[4], ls[5])
        
        # Calculate T_fixed = inv(T_prev_world) * T_curr_world
        # T_curr = T_prev * T_fixed  => T_fixed = inv(T_prev) * T_curr
        T_prev_inv = np.linalg.inv(T_prev_world)
        T_fixed = T_prev_inv @ T_curr_world
        
        # Get Axis in current link frame
        info = p.getJointInfo(robot_id, j_idx, physicsClientId=env.physics_client)
        axis = info[13]
        axis_type = 2
        if abs(axis[0]-1.0) < 0.01: axis_type = 0
        elif abs(axis[1]-1.0) < 0.01: axis_type = 1
        
        # Prepare for RTL
        R = T_fixed[:3, :3]
        t = T_fixed[:3, 3]
        r_f = [float_to_q214(x) for x in R.flatten()]
        t_f = [float_to_q214(x) for x in t]
        is_last = (i == 6)
        
        words = [
            (r_f[0] << 16) | r_f[1], (r_f[2] << 16) | r_f[3], (r_f[4] << 16) | r_f[5],
            (r_f[6] << 16) | r_f[7], (r_f[8] << 16),
            (t_f[0] << 16) | t_f[1], (t_f[2] << 16),
            (1 << 31) | (int(is_last) << 30) | (axis_type << 28) | (i << 24)
        ]
        
        base_addr = 0x100 + (i * 32)
        dut.cfg_we_i.value = 1
        for widx, val in enumerate(words):
            dut.cfg_addr_i.value = base_addr + (widx * 4)
            dut.cfg_wdata_i.value = val
            await RisingEdge(dut.clk)
            
        # Update T_prev for next link
        T_prev_world = T_curr_world
        
    dut.cfg_we_i.value = 0
    dut._log.info("Configured IIWA using relative transform extraction.")

@cocotb.test()
async def test_fk_iiwa_env(dut):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    env = RobotEnv("iiwa", OBB_GUI=False)
    
    dut.rst_n.value = 0
    dut.valid_i.value = 0
    dut.pose_ready_i.value = 1
    await Timer(20, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    await configure_iiwa_precise(dut, env)
    
    # Test random poses
    for tc in range(5):
        q_vals = [random.uniform(env.lower_bounds[i], env.upper_bounds[i]) for i in range(7)]
        env.set_config(q_vals)
        
        packed_q = 0
        for i, q in enumerate(q_vals):
            packed_q |= (float_to_q313(q) << (i * 16))
            
        dut.angles_i.value = packed_q
        dut.valid_i.value = 1
        await RisingEdge(dut.clk)
        dut.valid_i.value = 0
        
        for i in range(7):
            while not dut.pose_valid_o.value: await RisingEdge(dut.clk)
            
            raw = int(dut.pose_data_o.value)
            
            def get_v(bits):
                if bits & 0x8000: bits -= 0x10000
                return bits / 16384.0
            
            rtl_pos = np.array([get_v((raw >> 40) & 0xFFFF), get_v((raw >> 24) & 0xFFFF), get_v((raw >> 8) & 0xFFFF)])
            
            state = p.getLinkState(env.robotId, env.valid_joints[i], physicsClientId=env.physics_client)
            expected_pos = np.array(state[4])
            
            dist = np.linalg.norm(rtl_pos - expected_pos)
            dut._log.info(f"Link {i}: RTL {np.round(rtl_pos, 4)} | Golden {np.round(expected_pos, 4)} | Err {dist:.6f}")
            
            assert dist < 0.05, f"Error Link {i}: {dist}"
            await RisingEdge(dut.clk)
            
    env.close()
