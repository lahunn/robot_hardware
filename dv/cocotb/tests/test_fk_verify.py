import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, ReadOnly
from cocotb.queue import Queue
import numpy as np
import random
import sys
import os

# Add project root to path to find trace_generation
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..")))
from trace_generation.core.robot.environment import RobotEnv
import pybullet as p

# -----------------------------------------------------------------------------
# Fixed Point Helpers
# -----------------------------------------------------------------------------
def float_to_q214(val):
    """Q2.14 for Configuration Matrices [-2.0, 2.0)"""
    val = max(-2.0, min(1.9999, float(val)))
    return int(round(val * 16384)) & 0xFFFF

def float_to_q313(val):
    """Q3.13 for Joint Angles [-4.0, 4.0) to cover PI"""
    val = max(-4.0, min(3.9999, float(val)))
    return int(round(val * 8192)) & 0xFFFF

def q214_to_float(val):
    if val & 0x8000: val -= 0x10000
    return val / 16384.0

# -----------------------------------------------------------------------------
# Environment & Config
# -----------------------------------------------------------------------------
def get_matrix(pos, quat):
    m = np.eye(4)
    m[:3, :3] = np.array(p.getMatrixFromQuaternion(quat)).reshape(3, 3)
    m[:3, 3] = pos
    return m

async def reset_dut(dut):
    dut.rst_n.value = 0
    dut.valid_i.value = 0
    dut.pose_ready_i.value = 1  # Always ready to accept result in this test
    dut.angles_i.value = 0
    await Timer(50, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)

async def configure_iiwa(dut, env):
    """Matches test_fk_iiwa.py configuration logic"""
    robot_id = env.robotId
    rev_joints = env.valid_joints 
    env.set_config([0.0] * 7)
    
    # 1. Base Setup
    base_state = p.getBasePositionAndOrientation(robot_id, physicsClientId=env.physics_client)
    T_prev_world = get_matrix(base_state[0], base_state[1])
    
    dut._log.info("Configuring IIWA Parameter RAM...")
    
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
        r_f = [float_to_q214(x) for x in R.flatten()]
        t_f = [float_to_q214(x) for x in t] # Position uses Q2.14
        is_last = (i == 6)
        
        # Packing: 8 words per link
        # Word 0-4: Rotation 9 elements packed in pairs (last one single)
        # Word 5-6: Translation 3 elements
        # Word 7: Config flags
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
            
        T_prev_world = T_curr_world
        
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)
    dut._log.info("Configuration Complete.")

# -----------------------------------------------------------------------------
# Test Logic with Robust Handshake
# -----------------------------------------------------------------------------
async def run_fk_test(dut, mode="single", num_poses=10, min_delay=0, max_delay=0):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    env = RobotEnv("iiwa", OBB_GUI=False)
    
    await reset_dut(dut)
    await configure_iiwa(dut, env)
    
    golden_queue = Queue()
    
    # --- Producer Task: Robust Valid/Ready Handshake ---
    async def producer():
        dut._log.info(f"Producer starting: {num_poses} poses, mode={mode}")
        for p_idx in range(num_poses):
            # 1. Random Input
            q_vals = [random.uniform(env.lower_bounds[i], env.upper_bounds[i]) for i in range(7)]
            
            # 2. Pack (Angles use Q3.13)
            packed_q = 0
            for i, q in enumerate(q_vals):
                packed_q |= (float_to_q313(q) << (i * 16))
            
            # 3. Calculate Golden
            env.set_config(q_vals)
            expected_links = []
            for i in range(7):
                state = p.getLinkState(env.robotId, env.valid_joints[i], physicsClientId=env.physics_client)
                expected_links.append(np.array(state[4])) # Pos X,Y,Z
            
            await golden_queue.put(expected_links)
            
            # 4. Standard Valid/Ready Handshake (Robust)
            # Cycle 0: Set Valid=1, Data=Q
            # Cycle 0->1 Edge: RTL sees Valid=1. 
            # If RTL Ready=1 at Edge 1, data taken.
            dut.angles_i.value = packed_q
            dut.valid_i.value = 1
            
            # Wait for acceptance
            while True:
                await RisingEdge(dut.clk)
                # Check if Ready was high during the rising edge we just passed
                if dut.ready_o.value == 1:
                    break 
            
            # Deassert Valid AFTER data is taken
            dut.valid_i.value = 0
            
            # 5. Injection Delay
            if mode == "single":
                # Ensure pipeline drains
                await Timer(1000, units="ns") 
            elif mode == "random":
                delay = random.randint(min_delay, max_delay)
                if delay > 0:
                    for _ in range(delay): await RisingEdge(dut.clk)

        dut._log.info("Producer finished.")

    # --- Consumer Task: Check Results ---
    async def consumer():
        dut._log.info("Consumer starting...")
        for p_idx in range(num_poses):
            expected_links = await golden_queue.get()
            
            for l_idx in range(7):
                # Poll for Valid output
                while not dut.pose_valid_o.value:
                    await RisingEdge(dut.clk)
                
                # Sample Output
                raw = int(dut.pose_data_o.value)
                
                # Extract TX, TY, TZ (Q2.14)
                # Based on RTL: T_acc is pose_t. 
                # struct packed {fp16_q214_t r00... r22; fp16_q214_t tx, ty, tz; logic active...} is link_param_t
                # pose_t is usually simpler. Let's assume standard pose_t 
                # (usually just matrix elements). 
                # Assuming raw layout aligns with previous tests: bit 40=TX, 24=TY, 8=TZ
                tx = q214_to_float((raw >> 40) & 0xFFFF)
                ty = q214_to_float((raw >> 24) & 0xFFFF)
                tz = q214_to_float((raw >> 8) & 0xFFFF)
                rtl_pos = np.array([tx, ty, tz])
                
                golden_pos = expected_links[l_idx]
                dist = np.linalg.norm(rtl_pos - golden_pos)
                
                if dist > 0.05:
                    dut._log.error(f"Pose {p_idx} Link {l_idx}: RTL {rtl_pos} != Golden {golden_pos} (Err: {dist:.4f})")
                    # Debug Info
                    dut._log.info(f"Debug Raw Hex: {hex(raw)}")
                    raise Exception(f"Validation Mismatch at Pose {p_idx}")
                
                await RisingEdge(dut.clk)
                
            if (p_idx + 1) % 5 == 0:
                dut._log.info(f"Verified {p_idx+1}/{num_poses} poses.")
                
        dut._log.info("Consumer finished.")
    
    # Run Tasks
    prod = cocotb.start_soon(producer())
    cons = cocotb.start_soon(consumer())
    
    await cons # Wait for consumer to verify everything
    await RisingEdge(dut.clk)
    dut._log.info("Test Passed Successfully.")
    env.close()

# -----------------------------------------------------------------------------
# Scenarios
# -----------------------------------------------------------------------------

@cocotb.test()
async def test_fk_single_pose(dut):
    """Slow verification: 1 pose at a time"""
    await run_fk_test(dut, mode="single", num_poses=5)

@cocotb.test()
async def test_fk_burst_stream(dut):
    """Stress Test: 50 poses back-to-back"""
    await run_fk_test(dut, mode="burst", num_poses=50)

@cocotb.test()
async def test_fk_random_intervals(dut):
    """Coverage: Random gaps between inputs"""
    await run_fk_test(dut, mode="random", num_poses=30, min_delay=1, max_delay=10)
