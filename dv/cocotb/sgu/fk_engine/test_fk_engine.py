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
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "common")))
from utils import float_to_q2_14, q2_14_to_float, float_to_q3_13

# -----------------------------------------------------------------------------
# Configuration Helpers
# -----------------------------------------------------------------------------
def get_matrix(pos, quat):
    m = np.eye(4)
    m[:3, :3] = np.array(p.getMatrixFromQuaternion(quat)).reshape(3, 3)
    m[:3, 3] = pos
    return m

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
        if abs(axis[0]-1.0) < 0.01: axis_type = 0 # X
        elif abs(axis[1]-1.0) < 0.01: axis_type = 1 # Y
        
        R = T_fixed[:3, :3]
        t = T_fixed[:3, 3]
        r_f = [float_to_q2_14(x) for x in R.flatten()]
        t_f = [float_to_q2_14(x) for x in t] 
        is_last = (i == 6)
        
        # Packing: 7 words per link (Optimized for 224-bit SRAM)
        # Word 0: r00, r01
        # Word 1: r02, r10
        # Word 2: r11, r12
        # Word 3: r20, r21
        # Word 4: r22, tx
        # Word 5: ty,  tz
        # Word 6: Flags
        
        words = [
            (r_f[0] << 16) | (r_f[1] & 0xFFFF),
            (r_f[2] << 16) | (r_f[3] & 0xFFFF),
            (r_f[4] << 16) | (r_f[5] & 0xFFFF),
            (r_f[6] << 16) | (r_f[7] & 0xFFFF),
            (r_f[8] << 16) | (t_f[0] & 0xFFFF),
            (t_f[1] << 16) | (t_f[2] & 0xFFFF),
            (1 << 31) | (int(is_last) << 30) | (axis_type << 28) | (i << 24)
        ]
        
        base_addr = 0x100 + (i * 32)
        dut.cfg_we_i.value = 1
        for widx, val in enumerate(words):
            dut.cfg_addr_i.value = base_addr + (widx * 4)
            dut.cfg_wdata_i.value = val
            await RisingEdge(dut.clk)
            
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
                if dut.ready_o.value == 1:
                    break 
            dut.valid_i.value = 0
            
            # 5. Delay
            if mode == "single":
                await Timer(1000, units="ns") 
            elif mode == "random":
                delay = random.randint(min_delay, max_delay)
                for _ in range(delay): await RisingEdge(dut.clk)

    # --- Consumer Task ---
    async def consumer():
        dut._log.info("Starting Consumer...")
        for p_idx in range(num_poses):
            expected_links = await golden_queue.get()
            
            for l_idx in range(7):
                while not dut.pose_valid_o.value:
                    await RisingEdge(dut.clk)
                
                raw = int(dut.pose_data_o.value)
                # Unpack TX, TY, TZ (matches previous unpack logic)
                tx = q2_14_to_float((raw >> 40) & 0xFFFF)
                ty = q2_14_to_float((raw >> 24) & 0xFFFF)
                tz = q2_14_to_float((raw >> 8) & 0xFFFF)
                rtl_pos = np.array([tx, ty, tz])
                
                golden_pos = expected_links[l_idx]
                dist = np.linalg.norm(rtl_pos - golden_pos)
                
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

@cocotb.test()
async def test_fk_iiwa_random(dut):
    """Scenario 3: Randomized load and intervals"""
    await run_fk_test(dut, mode="random", num_poses=20, min_delay=1, max_delay=15)