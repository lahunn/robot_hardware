import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import math
import numpy as np
import random
import sys
import os

# Add project root to path for trace_generation imports
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..")))
from trace_generation.core.robot.environment import RobotEnv
from trace_generation.core.robot.sphere_analyzer import RobotSphereAnalyzer
import pybullet as p

# -------------------------------------------------------------------------
# AXI Lite Master Helper
# -------------------------------------------------------------------------
class AxiLiteMaster:
    def __init__(self, dut, prefix="s_axi"):
        self.dut = dut
        self.prefix = prefix
        getattr(dut, f"{prefix}_awvalid").value = 0
        getattr(dut, f"{prefix}_wvalid").value = 0
        getattr(dut, f"{prefix}_bready").value = 0
        getattr(dut, f"{prefix}_arvalid").value = 0
        getattr(dut, f"{prefix}_rready").value = 0

    async def write(self, addr, data):
        getattr(self.dut, f"{self.prefix}_awaddr").value = addr
        getattr(self.dut, f"{self.prefix}_awvalid").value = 1
        getattr(self.dut, f"{self.prefix}_wdata").value = data
        getattr(self.dut, f"{self.prefix}_wstrb").value = 0xF
        getattr(self.dut, f"{self.prefix}_wvalid").value = 1
        getattr(self.dut, f"{self.prefix}_bready").value = 1
        while True:
            await RisingEdge(self.dut.clk)
            if getattr(self.dut, f"{self.prefix}_awready").value and getattr(self.dut, f"{self.prefix}_wready").value:
                break
        getattr(self.dut, f"{self.prefix}_awvalid").value = 0
        getattr(self.dut, f"{self.prefix}_wvalid").value = 0
        while True:
            if getattr(self.dut, f"{self.prefix}_bvalid").value: break
            await RisingEdge(self.dut.clk)
        getattr(self.dut, f"{self.prefix}_bready").value = 0
        await RisingEdge(self.dut.clk)

    async def read(self, addr):
        getattr(self.dut, f"{self.prefix}_araddr").value = addr
        getattr(self.dut, f"{self.prefix}_arvalid").value = 1
        getattr(self.dut, f"{self.prefix}_rready").value = 1
        while True:
            await RisingEdge(self.dut.clk)
            if getattr(self.dut, f"{self.prefix}_arready").value: break
        getattr(self.dut, f"{self.prefix}_arvalid").value = 0
        while True:
            if getattr(self.dut, f"{self.prefix}_rvalid").value:
                data = getattr(self.dut, f"{self.prefix}_rdata").value
                break
            await RisingEdge(self.dut.clk)
        getattr(self.dut, f"{self.prefix}_rready").value = 0
        await RisingEdge(self.dut.clk)
        return data

# -------------------------------------------------------------------------
# Conversion Helpers
# -------------------------------------------------------------------------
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

# -------------------------------------------------------------------------
# Full System Test
# -------------------------------------------------------------------------
@cocotb.test()
async def test_full_system_axi_regression(dut):
    """Full System Regression: AXI Config -> Octree Load -> Multi-Pose Collision Detection."""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    axi = AxiLiteMaster(dut)
    env = RobotEnv("iiwa", OBB_GUI=False)
    analyzer = RobotSphereAnalyzer("iiwa")
    
    # 1. Reset
    dut.rst_n.value = 0
    await Timer(50, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    # 2. Configure SGU (Robot Model)
    dut._log.info("Configuring SGU via AXI...")
    robot_id = env.robotId
    local_spheres_info = analyzer.get_link_spheres_info()
    all_chain_joints = list(range(8))
    current_sram_row = 0
    base_state = p.getBasePositionAndOrientation(robot_id, physicsClientId=env.physics_client)
    T_prev_world = get_matrix(base_state[0], base_state[1])

    for i, j_idx in enumerate(all_chain_joints):
        info = p.getJointInfo(robot_id, j_idx, physicsClientId=env.physics_client)
        link_name = info[12].decode('utf-8')
        ls = p.getLinkState(robot_id, j_idx, physicsClientId=env.physics_client)
        T_curr_world = get_matrix(ls[4], ls[5])
        T_fixed = np.linalg.inv(T_prev_world) @ T_curr_world
        
        axis = info[13]
        axis_type = 3 # Fixed
        if info[2] == p.JOINT_REVOLUTE:
            axis_type = 2 # Z
            if abs(axis[0]-1.0) < 0.01: axis_type = 0
            elif abs(axis[1]-1.0) < 0.01: axis_type = 1
            
        R, t = T_fixed[:3, :3], T_fixed[:3, 3]
        rf, tf = [float_to_q214(x) for x in R.flatten()], [float_to_q214(x) for x in t]
        joint_input_idx = (env.valid_joints.index(j_idx)) if j_idx in env.valid_joints else 0
        is_last = (i == len(all_chain_joints) - 1)
        
        # FK Config (0x1100 base)
        words_fk = [
            (rf[0] << 16) | rf[1], (rf[2] << 16) | rf[3], (rf[4] << 16) | rf[5],
            (rf[6] << 16) | rf[7], (rf[8] << 16),
            (tf[0] << 16) | tf[1], (tf[2] << 16),
            (1 << 31) | (int(is_last) << 30) | (axis_type << 28) | (joint_input_idx << 24)
        ]
        for w_idx, val in enumerate(words_fk):
            await axi.write(0x1100 + (i * 32) + (w_idx * 4), val)

        # LLUT (0x1000 base)
        spheres = local_spheres_info.get(link_name, np.array([]))
        count = len(spheres)
        await axi.write(0x1000 + (i * 4), ((current_sram_row & 0xF) << 6) | (count & 0x3F))
        
        # Sphere SRAM (0x1500 base)
        num_rows = (count + 3) // 4
        for r_idx in range(num_rows):
            for lane in range(4):
                s_idx = r_idx * 4 + lane
                cx, cy, cz, r2 = (float_to_q214(spheres[s_idx][0]), float_to_q214(spheres[s_idx][1]), 
                                  float_to_q214(spheres[s_idx][2]), float_to_q214(spheres[s_idx][3]**2)) if s_idx < count else (0,0,0,0)
                await axi.write(0x1500 + (current_sram_row + r_idx)*32 + lane*8, (cy << 16) | (cx & 0xFFFF))
                await axi.write(0x1500 + (current_sram_row + r_idx)*32 + lane*8 + 4, (r2 << 16) | (cz & 0xFFFF))
        current_sram_row += num_rows
        T_prev_world = T_curr_world

    # 3. Load Octree Map (0x2000)
    dut._log.info("Loading Octree Map via AXI...")
    hex_path = "../../octree_map.hex"
    if not os.path.exists(hex_path): hex_path = "octree_map.hex"
    with open(hex_path, "r") as f:
        for i, line in enumerate(f):
            await axi.write(0x2000 + i*4, int(line.strip(), 16))

    # 4. Enable System
    await axi.write(0x0000, 0x0001) # SCOPU_EN=1
    
    # 5. Run Multiple Test Poses
    # We will test 10 random poses and check hardware results
    # To determine ground truth, we check if any sphere is in the obstacle regions
    # Obstacle 1: (0.4, 0.4, -0.4) h=0.1
    # Obstacle 2: (-0.4, -0.4, 0.4) h=0.1
    obstacles = [([0.4, 0.4, -0.4], 0.1), ([-0.4, -0.4, 0.4], 0.1)]

    for tc in range(10):
        q_vals = [random.uniform(env.lower_bounds[j], env.upper_bounds[j]) for j in range(7)]
        # Golden Model
        import torch
        q_tensor = torch.tensor(q_vals, dtype=torch.float32, device="cuda:0")
        spheres_world = analyzer.get_world_spheres(q_tensor) # Returns numpy array
        
        is_coll_gt = False
        for s in spheres_world:
            for c, h in obstacles:
                # Sphere-AABB check
                dx = max(0, abs(s[0] - c[0]) - h)
                dy = max(0, abs(s[1] - c[1]) - h)
                dz = max(0, abs(s[2] - c[2]) - h)
                if (dx*dx + dy*dy + dz*dz) < (s[3]*s[3]):
                    is_coll_gt = True
                    break
            if is_coll_gt: break
            
        dut._log.info(f"TC {tc}: GT Collision={is_coll_gt}. Sending to HW...")
        
        # Send Pose via AXI Mailbox (0x4000)
        q_q313 = [float_to_q313(x) for x in q_vals]
        await axi.write(0x4000, (q_q313[0] << 16) | q_q313[1])
        await axi.write(0x4004, (q_q313[2] << 16) | q_q313[3])
        await axi.write(0x4008, (q_q313[4] << 16) | q_q313[5])
        await axi.write(0x400C, (q_q313[6] << 16)) # Trigger
        
        # Wait for Done status in CSR (0x0004) or Interrupt
        # For simplicity, poll CSR
        while True:
            status = await axi.read(0x0004)
            if status & 0x2: break # G_DONE bit
            await Timer(50, units="ns")
            
        # Read result (0x4010)
        hw_res_reg = await axi.read(0x4010)
        hw_coll = hw_res_reg & 0x1
        
        dut._log.info(f"TC {tc} Result: HW={hw_coll} GT={int(is_coll_gt)}")
        assert hw_coll == int(is_coll_gt), f"Result mismatch at TC {tc}!"
        
        # Clear status for next pose (W1C for Bit 1:DONE and Bit 2:COLLISION)
        await axi.write(0x0004, 0x0006) 

    env.close()
    dut._log.info("Full System AXI Regression Passed!")
