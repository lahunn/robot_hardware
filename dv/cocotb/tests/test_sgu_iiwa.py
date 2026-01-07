import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import math
import numpy as np
import random
import torch
import sys
import os

# Add project root to path
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..")))
from trace_generation.core.robot.environment import RobotEnv
from trace_generation.core.robot.sphere_analyzer import RobotSphereAnalyzer
import pybullet as p

# -------------------------------------------------------------------------
# Helpers
# -------------------------------------------------------------------------
def float_to_q214(val):
    val = max(-2.0, min(1.9999, float(val)))
    return int(round(val * 16384)) & 0xFFFF

def q214_to_float(val):
    if val & 0x8000: val -= 65536
    return val / 16384.0

def float_to_q313(val):
    val = max(-4.0, min(3.9999, float(val)))
    return int(round(val * 8192)) & 0xFFFF

def get_matrix(pos, quat):
    m = np.eye(4)
    m[:3, :3] = np.array(p.getMatrixFromQuaternion(quat)).reshape(3, 3)
    m[:3, 3] = pos
    return m

# -------------------------------------------------------------------------
# SGU Configuration
# -------------------------------------------------------------------------
async def configure_sgu_iiwa(dut, env, analyzer):
    """
    Configures SGU including Base Link + 7 Revolute Links.
    """
    robot_id = env.robotId
    # Get the sequence of links that have spheres
    name_to_idx = analyzer.cuda_model.kinematics_config.link_name_to_idx_map
    local_spheres_info = analyzer.get_link_spheres_info()
    
    # We want to identify ALL links in the chain that have spheres.
    # For IIWA, the chain is: base_link -> link_0 -> link_1 ... -> link_7
    # valid_joints are revolute joints (link_1 to link_7).
    # link_0 is connected by a fixed joint.
    
    # 1. Identify full chain links
    # In PyBullet, joint i connects parent to child i.
    # For IIWA standard URDF: 0:fixed, 1..7:revolute
    all_chain_joints = list(range(8)) # Joint 0 to 7
    
    current_sram_row = 0
    total_hw_spheres = 0
    
    # Initial transform (World to Base)
    base_state = p.getBasePositionAndOrientation(robot_id, physicsClientId=env.physics_client)
    T_prev_world = get_matrix(base_state[0], base_state[1])

    for i, j_idx in enumerate(all_chain_joints):
        info = p.getJointInfo(robot_id, j_idx, physicsClientId=env.physics_client)
        j_type = info[2]
        link_name = info[12].decode('utf-8')
        
        # --- A. Kinematics (FK Engine) ---
        ls = p.getLinkState(robot_id, j_idx, physicsClientId=env.physics_client)
        T_curr_world = get_matrix(ls[4], ls[5])
        T_fixed = np.linalg.inv(T_prev_world) @ T_curr_world
        
        axis = info[13]
        axis_type = 3 # Fixed
        if j_type == p.JOINT_REVOLUTE:
            axis_type = 2 # Z
            if abs(axis[0]-1.0) < 0.01: axis_type = 0
            elif abs(axis[1]-1.0) < 0.01: axis_type = 1
            
        R, t = T_fixed[:3, :3], T_fixed[:3, 3]
        rf, tf = [float_to_q214(x) for x in R.flatten()], [float_to_q214(x) for x in t]
        
        # Joint index in input 'angles_i'
        # Fixed joints use index 0 (ignored by hardware if axis=Fixed)
        # Revolute joints use 0..6
        joint_input_idx = (env.valid_joints.index(j_idx)) if j_idx in env.valid_joints else 0
        
        is_last = (i == len(all_chain_joints) - 1)
        
        words_fk = [
            (rf[0] << 16) | rf[1], (rf[2] << 16) | rf[3], (rf[4] << 16) | rf[5],
            (rf[6] << 16) | rf[7], (rf[8] << 16),
            (tf[0] << 16) | tf[1], (tf[2] << 16),
            (1 << 31) | (int(is_last) << 30) | (axis_type << 28) | (joint_input_idx << 24)
        ]
        
        for w_idx, val in enumerate(words_fk):
            dut.cfg_addr_i.value = 0x100 + (i * 32) + (w_idx * 4)
            dut.cfg_wdata_i.value = val
            dut.cfg_we_i.value = 1
            await RisingEdge(dut.clk)

        # --- B. Spheres (SRAM) ---
        spheres = local_spheres_info.get(link_name, np.array([]))
        count = len(spheres)
        
        # LLUT
        dut.cfg_addr_i.value = 0x000 + (i * 4)
        dut.cfg_wdata_i.value = ((current_sram_row & 0xF) << 6) | (count & 0x3F)
        await RisingEdge(dut.clk)
        
        # Sphere Data
        num_rows = (count + 3) // 4
        for r_idx in range(num_rows):
            for lane in range(4):
                s_idx = r_idx * 4 + lane
                if s_idx < count:
                    s = spheres[s_idx]
                    cx, cy, cz, r2 = float_to_q214(s[0]), float_to_q214(s[1]), float_to_q214(s[2]), float_to_q214(s[3]**2)
                else:
                    cx, cy, cz, r2 = 0, 0, 0, 0
                
                base_word = lane * 2
                dut.cfg_addr_i.value = 0x500 + (current_sram_row + r_idx)*32 + base_word*4
                dut.cfg_wdata_i.value = (cy << 16) | (cx & 0xFFFF)
                await RisingEdge(dut.clk)
                dut.cfg_addr_i.value = 0x500 + (current_sram_row + r_idx)*32 + (base_word+1)*4
                dut.cfg_wdata_i.value = (r2 << 16) | (cz & 0xFFFF)
                await RisingEdge(dut.clk)
        
        current_sram_row += num_rows
        total_hw_spheres += count
        T_prev_world = T_curr_world

    dut.cfg_we_i.value = 0
    dut._log.info(f"Configured SGU with {total_hw_spheres} spheres across {len(all_chain_joints)} links.")
    return total_hw_spheres

# -------------------------------------------------------------------------
# Test Loop
# -------------------------------------------------------------------------
@cocotb.test()
async def test_sgu_iiwa_curobo(dut):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    env = RobotEnv("iiwa", OBB_GUI=False)
    analyzer = RobotSphereAnalyzer("iiwa")
    
    dut.rst_n.value = 0
    dut.angles_valid_i.value = 0
    dut.ready_i.value = 1
    await Timer(20, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    total_expected = await configure_sgu_iiwa(dut, env, analyzer)

    for tc in range(3):
        q_vals = [random.uniform(env.lower_bounds[i], env.upper_bounds[i]) for i in range(7)]
        env.set_config(q_vals)
        
        # Golden Reference
        q_tensor = torch.tensor(q_vals, dtype=torch.float32, device="cuda:0")
        golden_spheres = analyzer.get_world_spheres(q_tensor)
        
        # Run Hardware
        packed_q = 0
        for i, q in enumerate(q_vals):
            packed_q |= (float_to_q313(q) << (i * 16))
        
        dut.angles_data_i.value = packed_q
        dut.angles_valid_i.value = 1
        await RisingEdge(dut.clk)
        dut.angles_valid_i.value = 0
        
        # Collect
        collected = []
        timeout = 5000
        while len(collected) < total_expected and timeout > 0:
            if dut.sphere_valid_o.value:
                data = int(dut.sphere_data_o.value)
                for lane in range(4):
                    lane_val = (data >> (lane * 75)) & ((1 << 75) - 1)
                    if lane_val & 1:
                        cx = q214_to_float((lane_val >> 59) & 0xFFFF)
                        cy = q214_to_float((lane_val >> 43) & 0xFFFF)
                        cz = q214_to_float((lane_val >> 27) & 0xFFFF)
                        collected.append(np.array([cx, cy, cz]))
            await RisingEdge(dut.clk)
            timeout -= 1
            
        assert len(collected) == total_expected, f"Count mismatch! Got {len(collected)}, Exp {total_expected}"
        assert len(collected) == len(golden_spheres), f"Hardware/CuRobo total mismatch! HW {len(collected)} CuRobo {len(golden_spheres)}"
        
        # Match nearest neighbors (robust to order)
        errors = []
        for hw_p in collected:
            dists = np.linalg.norm(golden_spheres[:, :3] - hw_p, axis=1)
            errors.append(np.min(dists))
            
        mean_err = np.mean(errors)
        max_err = np.max(errors)
        dut._log.info(f"TC {tc}: Mean Err {mean_err:.6f} | Max Err {max_err:.6f}")
        assert max_err < 0.05, f"Accuracy fail! Max error {max_err}"

    env.close()
    dut._log.info("SGU IIWA CuRobo Integration Test Passed!")