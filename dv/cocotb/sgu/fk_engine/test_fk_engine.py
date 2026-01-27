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

def matrix_to_rot_id(R):
    # Standard Orthogonal Matrices
    # ID 0: Identity
    if np.allclose(R, np.eye(3), atol=1e-3): return 0
    
    # ID 1: RX 90
    m = np.array([[1,0,0],[0,0,-1],[0,1,0]])
    if np.allclose(R, m, atol=1e-3): return 1
    # ID 2: RX 180
    m = np.array([[1,0,0],[0,-1,0],[0,0,-1]])
    if np.allclose(R, m, atol=1e-3): return 2
    # ID 3: RX 270
    m = np.array([[1,0,0],[0,0,1],[0,-1,0]])
    if np.allclose(R, m, atol=1e-3): return 3
    
    # ID 4: RY 90
    m = np.array([[0,0,1],[0,1,0],[-1,0,0]])
    if np.allclose(R, m, atol=1e-3): return 4
    # ID 5: RY 180
    m = np.array([[-1,0,0],[0,1,0],[0,0,-1]])
    if np.allclose(R, m, atol=1e-3): return 5
    # ID 6: RY 270
    m = np.array([[0,0,-1],[0,1,0],[1,0,0]])
    if np.allclose(R, m, atol=1e-3): return 6
    
    # ID 7: RZ 90
    m = np.array([[0,-1,0],[1,0,0],[0,0,1]])
    if np.allclose(R, m, atol=1e-3): return 7
    # ID 8: RZ 180
    m = np.array([[-1,0,0],[0,-1,0],[0,0,1]])
    if np.allclose(R, m, atol=1e-3): return 8
    # ID 9: RZ 270
    m = np.array([[0,1,0],[-1,0,0],[0,0,1]])
    if np.allclose(R, m, atol=1e-3): return 9
    
    # Face Diagonals (180 deg)
    # ID 10: X <-> Y, Z->-Z
    m = np.array([[0,1,0],[1,0,0],[0,0,-1]])
    if np.allclose(R, m, atol=1e-3): return 10
    # ID 11: X <-> Z, Y->-Y
    m = np.array([[0,0,1],[0,-1,0],[1,0,0]])
    if np.allclose(R, m, atol=1e-3): return 11
    # ID 12: Y <-> Z, X->-X
    m = np.array([[-1,0,0],[0,0,1],[0,1,0]])
    if np.allclose(R, m, atol=1e-3): return 12
    # ID 13: X <-> -Y, Z->-Z
    m = np.array([[0,-1,0],[-1,0,0],[0,0,-1]])
    if np.allclose(R, m, atol=1e-3): return 13
    # ID 14: X <-> -Z, Y->-Y
    m = np.array([[0,0,-1],[0,-1,0],[-1,0,0]])
    if np.allclose(R, m, atol=1e-3): return 14
    # ID 15: Y <-> -Z, X->-X
    m = np.array([[-1,0,0],[0,0,-1],[0,-1,0]])
    if np.allclose(R, m, atol=1e-3): return 15
    
    # Body Diagonals (120 deg)
    # ID 16: X->Y->Z->X
    m = np.array([[0,0,1],[1,0,0],[0,1,0]])
    if np.allclose(R, m, atol=1e-3): return 16
    # ID 17: X->Z->Y->X
    m = np.array([[0,1,0],[0,0,1],[1,0,0]])
    if np.allclose(R, m, atol=1e-3): return 17
    # ID 18
    m = np.array([[0,-1,0],[0,0,1],[-1,0,0]])
    if np.allclose(R, m, atol=1e-3): return 18
    # ID 19
    m = np.array([[0,0,-1],[1,0,0],[0,-1,0]])
    if np.allclose(R, m, atol=1e-3): return 19
    # ID 20
    m = np.array([[0,1,0],[0,0,-1],[-1,0,0]])
    if np.allclose(R, m, atol=1e-3): return 20
    # ID 21
    m = np.array([[0,0,1],[-1,0,0],[0,-1,0]])
    if np.allclose(R, m, atol=1e-3): return 21
    # ID 22
    m = np.array([[0,-1,0],[0,0,-1],[1,0,0]])
    if np.allclose(R, m, atol=1e-3): return 22
    # ID 23
    m = np.array([[0,0,-1],[-1,0,0],[0,1,0]])
    if np.allclose(R, m, atol=1e-3): return 23
    
    return 0 # Fallback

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
        tx_f = float_to_q2_14(t[0]) & 0xFFFF
        ty_f = float_to_q2_14(t[1]) & 0xFFFF
        tz_f = float_to_q2_14(t[2]) & 0xFFFF
        
        is_last = (i == 6)
        active = 1
        joint_idx = i
        invert_axis = 0
        
        # Packing according to fk_engine.sv unpack_link_config:
        # raw[62:58]: rot_id
        # raw[57:42]: tx
        # raw[41:26]: ty
        # raw[25:10]: tz
        # raw[9]: active
        # raw[8]: is_last
        # raw[7:6]: axis_type
        # raw[5:2]: joint_idx
        # raw[1]: invert_axis
        
        # Construct 64-bit raw value
        raw = (rot_id << 58) | (tx_f << 42) | (ty_f << 26) | (tz_f << 10) | \
              (active << 9) | (int(is_last) << 8) | (axis_type << 6) | \
              (joint_idx << 2) | (invert_axis << 1)
        
        # Split into two 32-bit words
        word_low = raw & 0xFFFFFFFF
        word_high = (raw >> 32) & 0xFFFFFFFF
        
        base_addr = 0x100 + (i * 8)
        dut.cfg_we_i.value = 1
        
        # Send Word 0 (Low)
        dut.cfg_addr_i.value = base_addr
        dut.cfg_wdata_i.value = word_low
        await RisingEdge(dut.clk)
        
        # Send Word 1 (High)
        dut.cfg_addr_i.value = base_addr + 4
        dut.cfg_wdata_i.value = word_high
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

@cocotb.test()
async def test_fk_iiwa_random(dut):
    """Scenario 3: Randomized load and intervals"""
    await run_fk_test(dut, mode="random", num_poses=20, min_delay=1, max_delay=15)