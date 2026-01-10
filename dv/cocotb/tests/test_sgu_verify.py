import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, ReadOnly
from cocotb.queue import Queue
import numpy as np
import random
import torch
import sys
import os

# Add project root
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..")))
from trace_generation.core.robot.environment import RobotEnv
from trace_generation.core.robot.sphere_analyzer import RobotSphereAnalyzer
import pybullet as p

# -----------------------------------------------------------------------------
# Fixed Point Helpers
# -----------------------------------------------------------------------------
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

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------
async def configure_sgu_iiwa(dut, env, analyzer):
    """
    Configures SGU Parameter RAMs.
    Returns: total_hw_spheres (int)
    """
    robot_id = env.robotId
    local_spheres_info = analyzer.get_link_spheres_info()
    all_chain_joints = list(range(8)) # Base + 7 Joints
    
    current_sram_row = 0
    total_hw_spheres = 0
    
    base_state = p.getBasePositionAndOrientation(robot_id, physicsClientId=env.physics_client)
    T_prev_world = get_matrix(base_state[0], base_state[1])
    
    dut._log.info("Configuring SGU RAMs...")

    for i, j_idx in enumerate(all_chain_joints):
        info = p.getJointInfo(robot_id, j_idx, physicsClientId=env.physics_client)
        j_type = info[2]
        link_name = info[12].decode('utf-8')
        
        # 1. FK Params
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

        # 2. Spheres
        spheres = local_spheres_info.get(link_name, np.array([]))
        count = len(spheres)
        
        # LLUT Entry
        dut.cfg_addr_i.value = 0x000 + (i * 4)
        dut.cfg_wdata_i.value = ((current_sram_row & 0xF) << 6) | (count & 0x3F)
        await RisingEdge(dut.clk)
        
        # Geometry Data
        num_rows = (count + 3) // 4
        for r_idx in range(num_rows):
            for lane in range(4):
                s_idx = r_idx * 4 + lane
                if s_idx < count:
                    s = spheres[s_idx]
                    # Format: r^2, z, y, x
                    cx, cy, cz, r2 = float_to_q214(s[0]), float_to_q214(s[1]), float_to_q214(s[2]), float_to_q214(s[3]**2)
                else:
                    cx, cy, cz, r2 = 0, 0, 0, 0
                
                # Each lane is 64-bit: {r2[15:0], cz[15:0], cy[15:0], cx[15:0]}
                # But Config Port is 32-bit.
                # Word 0: {cy, cx}
                # Word 1: {r2, cz}
                base_word_offset = (current_sram_row + r_idx)*32 + (lane * 2)*4
                
                dut.cfg_addr_i.value = 0x500 + base_word_offset
                dut.cfg_wdata_i.value = (cy << 16) | (cx & 0xFFFF)
                await RisingEdge(dut.clk)
                
                dut.cfg_addr_i.value = 0x500 + base_word_offset + 4
                dut.cfg_wdata_i.value = (r2 << 16) | (cz & 0xFFFF)
                await RisingEdge(dut.clk)
        
        current_sram_row += num_rows
        total_hw_spheres += count
        T_prev_world = T_curr_world

    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)
    dut._log.info(f"SGU Configured: {total_hw_spheres} spheres total.")
    return total_hw_spheres

# -----------------------------------------------------------------------------
# Main Test Logic
# -----------------------------------------------------------------------------
async def run_sgu_test(dut, mode="single", num_poses=10, min_delay=0, max_delay=0):
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    
    # Init Env
    env = RobotEnv("iiwa", OBB_GUI=False)
    analyzer = RobotSphereAnalyzer("iiwa")
    
    # Reset
    dut.rst_n.value = 0
    dut.angles_valid_i.value = 0
    dut.ready_i.value = 1 # Always ready to accept output for now
    await Timer(50, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    # Config
    total_expected_spheres = await configure_sgu_iiwa(dut, env, analyzer)
    
    golden_queue = Queue()
    
    # -------------------------------------------------------
    # Producer
    # -------------------------------------------------------
    async def producer():
        dut._log.info(f"Producer Start. Mode={mode}, Poses={num_poses}")
        for i in range(num_poses):
            # 1. Gen Random Angles
            q_vals = [random.uniform(env.lower_bounds[j], env.upper_bounds[j]) for j in range(7)]
            
            # 2. Golden Model Calc (GPU)
            q_tensor = torch.tensor(q_vals, dtype=torch.float32, device="cuda:0")
            golden_spheres = analyzer.get_world_spheres(q_tensor)
            await golden_queue.put(golden_spheres)
            
            # 3. Pack Input
            packed_q = 0
            for j, q in enumerate(q_vals):
                packed_q |= (float_to_q313(q) << (j * 16))
            
            # 4. Driver with Backpressure Handshake
            dut.angles_data_i.value = packed_q
            dut.angles_valid_i.value = 1
            
            while True:
                await RisingEdge(dut.clk)
                if dut.angles_ready_o.value == 1:
                    break
            
            dut.angles_valid_i.value = 0
            
            # 5. Injection Delay
            if mode == "single":
                 # Wait for frame to clear completely
                 await Timer(2000, units="ns")
            elif mode == "random":
                delay = random.randint(min_delay, max_delay)
                if delay > 0:
                    for _ in range(delay): await RisingEdge(dut.clk)
                    
        dut._log.info("Producer Finished.")

    # -------------------------------------------------------
    # Consumer
    # -------------------------------------------------------
    async def consumer():
        dut._log.info("Consumer Start.")
        for i in range(num_poses):
            collected_spheres = []
            frame_done = False
            
            golden_spheres = await golden_queue.get()
            
            # Wait for frame end
            while not frame_done:
                await ReadOnly() # Check signals at end of cycle
                
                # Check Data Valid (Parallel lanes)
                if dut.sphere_valid_o.value == 1:
                    data = int(dut.sphere_data_o.value)
                    # Decode 4 lanes
                    for lane in range(4):
                        # Each lane is 75 bits
                        # struct { link_id:4, valid:1, idx:6, r2:16, cz:16, cy:16, cx:16 }
                        # Total 75 bits.
                        # BUT wait, standard packed struct is MSB first?
                        # cx (MSB) ... valid (LSB)
                        
                        lane_val = (data >> (lane * 75)) & ((1 << 75) - 1)
                        is_valid = lane_val & 1

                        
                        if is_valid:
                            cx = q214_to_float((lane_val >> 59) & 0xFFFF)
                            cy = q214_to_float((lane_val >> 43) & 0xFFFF)
                            cz = q214_to_float((lane_val >> 27) & 0xFFFF)
                            # r2 = q214_to_float((lane_val >> 11) & 0xFFFF)
                            collected_spheres.append(np.array([cx, cy, cz]))

                # Check End of Frame
                if dut.all_preds_done_o.value == 1:
                    frame_done = True
                
                await RisingEdge(dut.clk)
            
            # Verify Frame
            dut._log.info(f"Frame {i}: Got {len(collected_spheres)} spheres")
            
            if len(collected_spheres) != total_expected_spheres:
                raise Exception(f"Count mismatch! Got {len(collected_spheres)}, Exp {total_expected_spheres}")
            
            # Nearest neighbor matching
            hw_points = np.array(collected_spheres)
            gd_points = golden_spheres[:, :3] # Remove radius for dist check input
            
            # Simple verification: max error of nearest match
            # For every hardware sphere, find closest golden sphere
            errors = []
            for hp in hw_points:
                dists = np.linalg.norm(gd_points - hp, axis=1)
                errors.append(np.min(dists))
            
            max_err = np.max(errors)
            if max_err > 0.05:
                dut._log.error(f"Pose {i} Accuracy Fail: Max Error {max_err:.5f}")
                raise Exception("Accuracy Failure")
                
            if (i+1) % 10 == 0:
                dut._log.info(f"Verified {i+1}/{num_poses} poses. Max Err: {max_err:.5f}")

        dut._log.info("Consumer Finished.")

    # Run
    prod = cocotb.start_soon(producer())
    cons = cocotb.start_soon(consumer())
    await cons
    dut._log.info("Test Passed.")
    env.close()

# -----------------------------------------------------------------------------
# Scenarios
# -----------------------------------------------------------------------------
@cocotb.test()
async def test_sgu_single(dut):
    """Basic Functional Check"""
    await run_sgu_test(dut, mode="single", num_poses=5)

@cocotb.test()
async def test_sgu_burst(dut):
    """High Throughput Check"""
    # 50 poses back-to-back
    await run_sgu_test(dut, mode="burst", num_poses=50)

@cocotb.test()
async def test_sgu_random(dut):
    """Random Intervals (FIFO Empty/Full transitions)"""
    await run_sgu_test(dut, mode="random", num_poses=30, min_delay=1, max_delay=10)
