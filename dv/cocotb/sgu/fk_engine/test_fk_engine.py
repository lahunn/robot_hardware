import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
from cocotb.queue import Queue
import numpy as np
import random
import sys
import os

# Add project root to path to find trace_generation
# Path from dv/cocotb/sgu/fk_engine to root is ../../../..
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", "..")))

try:
    from trace_generation.core.robot.environment import RobotEnv
    import pybullet as p
    HAS_ROBOT_ENV = True
except ImportError:
    HAS_ROBOT_ENV = False

# Add common directory to path
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "common")))
from math_utils import float_to_q2_14, q2_14_to_float, float_to_q3_13, get_matrix, matrix_to_rot_id
from sgu_config import configure_link_params_via_port

# -----------------------------------------------------------------------------
# Configuration Helpers
# -----------------------------------------------------------------------------
async def configure_iiwa(dut, env):
    """Matches the configuration logic for KUKA IIWA robot"""
    robot_id = env.robotId
    rev_joints = env.valid_joints 
    env.set_config([0.0] * 7)
    
    # 1. Base Setup
    base_state = p.getBasePositionAndOrientation(robot_id, physicsClientId=env.physics_client)
    T_prev_world = get_matrix(base_state[0], base_state[1])
    
    dut._log.info("Configuring IIWA Parameter RAM in FK Engine...")
    
    # 2. Link Parameters
    for i, j_idx in enumerate(rev_joints):
        ls = p.getLinkState(robot_id, j_idx, physicsClientId=env.physics_client)
        T_curr_world = get_matrix(ls[4], ls[5])
        
        # Relative transform T_fixed = inv(T_prev) * T_curr
        T_prev_inv = np.linalg.inv(T_prev_world)
        T_fixed = T_prev_inv @ T_curr_world
        
        # Axis Info
        info = p.getJointInfo(robot_id, j_idx, physicsClientId=env.physics_client)
        axis = info[13] # e.g. [0, 0, 1]
        
        axis_type = 2 # Z DEFAULT
        invert_axis = 0
        
        if abs(axis[0]-1.0) < 0.01: axis_type = 0 # X
        elif abs(axis[0]+1.0) < 0.01: 
            axis_type = 0 # X
            invert_axis = 1
        elif abs(axis[1]-1.0) < 0.01: axis_type = 1 # Y
        elif abs(axis[1]+1.0) < 0.01:
            axis_type = 1 # Y
            invert_axis = 1
        elif abs(axis[2]+1.0) < 0.01:
            axis_type = 2 # Z
            invert_axis = 1
            
        dut._log.info(f"Joint {i} Axis: {axis}, Type: {axis_type}, Invert: {invert_axis}")
        
        R = T_fixed[:3, :3]
        t = T_fixed[:3, 3]
        rot_id = matrix_to_rot_id(R)
        dut._log.info(f"Joint {i}: RotID={rot_id}, R=\n{R}")
        
        is_last = (i == 6)
        active = 1
        joint_idx = i
        
        # Use helper
        # base_addr = 0 -> Address = 0x100 + i*8
        await configure_link_params_via_port(
            dut, dut.clk, 0, i,
            rot_id, t[0], t[1], t[2],
            active, is_last, axis_type, joint_idx, invert_axis
        )
            
        T_prev_world = T_curr_world
        
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)
    dut._log.info("FK Configuration Complete.")

# -----------------------------------------------------------------------------
# Core Test Runner
# -----------------------------------------------------------------------------
async def run_fk_test(dut, mode="single", num_poses=10, min_delay=0, max_delay=0):
    if not HAS_ROBOT_ENV:
        cocotb.log.error("RobotEnv or PyBullet not found. Skipping test.")
        return

    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    env = RobotEnv("iiwa", OBB_GUI=False)
    
    # Reset
    dut.rst_n.value = 0
    dut.soft_rst_n_i.value = 0 # Assert sync reset
    dut.valid_i.value = 0
    dut.pose_ready_i.value = 1 
    await Timer(50, units="ns")
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1 # Deassert sync reset
    await RisingEdge(dut.clk)

    await configure_iiwa(dut, env)
    
    golden_queue = Queue()
    # pose_t low bits are: _padding[3:0] + link_id[LINK_IDX_W-1:0]
    # Derive dynamic offsets to stay aligned with scopu_pkg changes.
    pose_low_ctrl_w = 4 + len(dut.link_id_o)
    
    # --- Producer Task ---
    async def producer():
        dut._log.info(f"Starting Producer: {num_poses} poses, mode={mode}")
        for p_idx in range(num_poses):
            # 1. Random Input
            q_vals = [random.uniform(env.lower_bounds[i], env.upper_bounds[i]) for i in range(7)]
            
            # 2. Pack
            packed_q = 0
            for i, q in enumerate(q_vals):
                packed_q |= (float_to_q3_13(q) << (i * 16))
            
            # 3. Calculate Golden
            env.set_config(q_vals)
            expected_links = []
            for i in range(7):
                state = p.getLinkState(env.robotId, env.valid_joints[i], physicsClientId=env.physics_client)
                expected_links.append(np.array(state[4])) # Pos X,Y,Z
            
            await golden_queue.put(expected_links)
            
            # 4. Handshake
            dut.angles_i.value = packed_q
            dut.valid_i.value = 1
            
            while True:
                await RisingEdge(dut.clk)
                await Timer(0.1, units="ns")
                if dut.ready_o.value == 1:
                    break 
            
            

            # 5. Delay
            if mode == "single":
                dut.valid_i.value = 0
                await Timer(1000, units="ns") 
            # For burst, we do NOT deassert valid immediately, 
            # we loop back and assign new data.
            
        dut.valid_i.value = 0
        dut._log.info("Producer finished sending all poses.")

    # --- Consumer Task ---
    async def consumer():
        dut._log.info("Starting Consumer...")
        for p_idx in range(num_poses):
            expected_links = await golden_queue.get()

            # In burst mode pose_valid_o can stay high continuously.
            # Use link_id_o==0 as the start-of-pose marker instead of waiting
            # for a valid low-high transition.
            while True:
                if dut.pose_valid_o.value and int(dut.link_id_o.value) == 0:
                    break
                await RisingEdge(dut.clk)
            
            for l_idx in range(7):
                while not (dut.pose_valid_o.value and int(dut.link_id_o.value) == l_idx):
                    await RisingEdge(dut.clk)
                
                raw = int(dut.pose_data_o.value)
                # Unpack TX, TY, TZ from pose_t using dynamic low control width.
                tz_lsb = pose_low_ctrl_w
                ty_lsb = tz_lsb + 16
                tx_lsb = ty_lsb + 16
                tx = q2_14_to_float((raw >> tx_lsb) & 0xFFFF)
                ty = q2_14_to_float((raw >> ty_lsb) & 0xFFFF)
                tz = q2_14_to_float((raw >> tz_lsb) & 0xFFFF)
                rtl_pos = np.array([tx, ty, tz])
                
                golden_pos = expected_links[l_idx]
                dist = np.linalg.norm(rtl_pos - golden_pos)
                
                dut._log.info(f"Pose {p_idx} Link {l_idx}: RTL={rtl_pos}, Golden={golden_pos}, Dist={dist:.4f}")

                if dist > 0.05:
                    dut._log.error(f"Pose {p_idx} Link {l_idx} Mismatch! Dist: {dist:.4f}")
                    raise Exception(f"Validation Mismatch at Pose {p_idx} Link {l_idx}")
                
                await RisingEdge(dut.clk)
                
            if (p_idx + 1) % 5 == 0:
                dut._log.info(f"Verified {p_idx+1}/{num_poses} poses.")

    prod = cocotb.start_soon(producer())
    cons = cocotb.start_soon(consumer())
    
    await cons
    dut._log.info(f"Test Scenario {mode} Passed!")
    env.close()

# -----------------------------------------------------------------------------
# Scenarios
# -----------------------------------------------------------------------------

@cocotb.test()
async def test_fk_iiwa_single(dut):
    """Scenario 1: Single pose verification with idle gaps"""
    await run_fk_test(dut, mode="single", num_poses=5)

@cocotb.test()

async def test_fk_iiwa_burst(dut):

    """Scenario 2: High-throughput burst streaming"""

    await run_fk_test(dut, mode="burst", num_poses=20)
