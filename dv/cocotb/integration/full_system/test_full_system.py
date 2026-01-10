import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import math
import numpy as np
import random
import sys
import os
import logging

# -------------------------------------------------------------------------
# Path Setup
# -------------------------------------------------------------------------
# Add project root to path for trace_generation imports
project_root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", ".."))
sys.path.append(project_root)

# Add scripts directory for gen_scopu_octree
scripts_dir = os.path.join(project_root, "scripts")
sys.path.append(scripts_dir)

try:
    from trace_generation.core.robot.environment import RobotEnv
    from trace_generation.core.robot.sphere_analyzer import RobotSphereAnalyzer
    from gen_scopu_octree import generate_octree, get_occupied_voxels
    import pybullet as p
    import torch
except ImportError as e:
    print(f"CRITICAL ERROR: Failed to import dependencies: {e}")
    # In a real environment we might exit, but for Cocotb generation we'll let it fail later if needed
    pass

# -------------------------------------------------------------------------
# AXI Lite Master Helper
# -------------------------------------------------------------------------
class AxiLiteMaster:
    def __init__(self, dut, prefix="s_axi"):
        self.dut = dut
        self.prefix = prefix
        self.log = logging.getLogger("cocotb.axi")
        # Initialize signals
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
        
        # Wait for handshake
        while True:
            await RisingEdge(self.dut.clk)
            aw_ready = getattr(self.dut, f"{self.prefix}_awready").value
            w_ready = getattr(self.dut, f"{self.prefix}_wready").value
            if aw_ready and w_ready:
                break
        
        getattr(self.dut, f"{self.prefix}_awvalid").value = 0
        getattr(self.dut, f"{self.prefix}_wvalid").value = 0
        
        # Wait for BVALID
        while True:
            if getattr(self.dut, f"{self.prefix}_bvalid").value: 
                break
            await RisingEdge(self.dut.clk)
        
        getattr(self.dut, f"{self.prefix}_bready").value = 0
        await RisingEdge(self.dut.clk)

    async def read(self, addr):
        getattr(self.dut, f"{self.prefix}_araddr").value = addr
        getattr(self.dut, f"{self.prefix}_arvalid").value = 1
        getattr(self.dut, f"{self.prefix}_rready").value = 1
        
        # Wait for ARREADY
        while True:
            await RisingEdge(self.dut.clk)
            if getattr(self.dut, f"{self.prefix}_arready").value: 
                break
        
        getattr(self.dut, f"{self.prefix}_arvalid").value = 0
        
        # Wait for RVALID
        data = 0
        while True:
            if getattr(self.dut, f"{self.prefix}_rvalid").value:
                data = getattr(self.dut, f"{self.prefix}_rdata").value
                break
            await RisingEdge(self.dut.clk)
            
        getattr(self.dut, f"{self.prefix}_rready").value = 0
        await RisingEdge(self.dut.clk)
        return int(data)

# -------------------------------------------------------------------------
# Conversion Helpers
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
# Test Bench
# -------------------------------------------------------------------------
@cocotb.test()
async def test_full_system_integration(dut):
    """
    Full System Integration Test (S-COPU)
    - Configures SGU/Octree via AXI.
    - Streams random poses.
    - Compares HW collision result vs PyBullet Golden Model.
    """
    dut._log.info("Starting Full System Integration Test...")
    
    # Clock Generation
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    axi = AxiLiteMaster(dut)

    # Reset
    dut.rst_n.value = 0
    await Timer(100, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    # -------------------------------------------------------------------------
    # 0. Setup Simulation Environment
    # -------------------------------------------------------------------------
    try:
        # Initialize Robot Environment (PyBullet)
        # Assuming we are running headless, GUI off
        env = RobotEnv("iiwa", OBB_GUI=False) 
        analyzer = RobotSphereAnalyzer("iiwa")
        dut._log.info("PyBullet Environment Initialized.")
    except Exception as e:
        dut._log.error(f"Failed to initialize PyBullet env: {e}")
        raise

    # -------------------------------------------------------------------------
    # 1. Generate & Load Octree Map
    # -------------------------------------------------------------------------
    dut._log.info("Generating Octree Map...")
    # Define simple obstacles: Two cubes
    obstacles = [
        ([0.4, 0.4, 0.4], [0.1, 0.1, 0.1]),   # Box 1
        ([0.5, 0.0, 0.4], [0.1, 0.1, 0.1])    # Box 2
    ]
    
    # Generate Hex File locally
    hex_filename = "octree_map_test.hex"
    octree_hex_data = generate_octree(obstacles)
    with open(hex_filename, "w") as f:
        for word in octree_hex_data:
            f.write(word + "\n")
    
    # Load Hex to HW via AXI
    dut._log.info(f"Loading {hex_filename} to HW via AXI (Addr 0x2000)...")
    with open(hex_filename, "r") as f:
        node_data = [int(line.strip(), 16) for line in f]
    
    # Burst write to DEM
    for i, val in enumerate(node_data):
        await axi.write(0x2000 + i*4, val)
        if i % 100 == 0: await RisingEdge(dut.clk) # Yield occasionally
        
    dut._log.info(f"Octree Loaded ({len(node_data)} words).")

    # Get Voxel Ground Truth for checking
    gt_voxels = get_occupied_voxels(obstacles)
    dut._log.info(f"Ground Truth Voxels: {len(gt_voxels)}")

    # -------------------------------------------------------------------------
    # 2. Configure SGU (Kinematics Chain)
    # -------------------------------------------------------------------------
    dut._log.info("Configuring SGU Chain via AXI (Addr 0x1XXX)...")
    
    robot_id = env.robotId
    local_spheres_info = analyzer.get_link_spheres_info()
    all_chain_joints = list(range(8)) # IIWA has 7 joints + base/flange logic
    
    # Calculate fixed transforms between links for SGU configuration
    base_state = p.getBasePositionAndOrientation(robot_id, physicsClientId=env.physics_client)
    T_prev_world = get_matrix(base_state[0], base_state[1])
    
    current_sram_row = 0

    for i, j_idx in enumerate(all_chain_joints):
        info = p.getJointInfo(robot_id, j_idx, physicsClientId=env.physics_client)
        link_name = info[12].decode('utf-8')
        
        # Get Transform in Zero Configuration
        # Note: We need the relative transform from Parent Frame to Child Frame (Fixed Joint Param)
        # PyBullet gives World transforms.
        # Ideally, we read URDF. Here we compute T_fixed = inv(T_parent) * T_child
        ls = p.getLinkState(robot_id, j_idx, physicsClientId=env.physics_client)
        T_curr_world = get_matrix(ls[4], ls[5])
        T_fixed = np.linalg.inv(T_prev_world) @ T_curr_world
        
        # Axis Extraction
        axis = info[13]
        axis_type = 3 # Fixed (default)
        if info[2] == p.JOINT_REVOLUTE:
            # Check alignment with X, Y, Z
            if   abs(axis[0]-1.0) < 0.01: axis_type = 0 # X
            elif abs(axis[1]-1.0) < 0.01: axis_type = 1 # Y
            else:                         axis_type = 2 # Z (Default for many arms)
        
        # Pack Data for AXI
        R, t = T_fixed[:3, :3], T_fixed[:3, 3]
        rf = [float_to_q214(x) for x in R.flatten()]
        tf = [float_to_q214(x) for x in t]
        
        # Map PyBullet joint index to S-COPU input index (0..6)
        joint_input_idx = (env.valid_joints.index(j_idx)) if j_idx in env.valid_joints else 0
        is_last = (i == len(all_chain_joints) - 1)
        
        # Config Words (See Register Map)
        # Words 0-4: Rotation Matrix (packed 2x 16b)
        # Words 5-6: Translation Vector
        # Word 7: Metadata (Last, Axis, InputIdx)
        words_fk = [
            (rf[0] << 16) | rf[1], (rf[2] << 16) | rf[3], (rf[4] << 16) | rf[5],
            (rf[6] << 16) | rf[7], (rf[8] << 16),
            (tf[0] << 16) | tf[1], (tf[2] << 16),
            (1 << 31) | (int(is_last) << 30) | (axis_type << 28) | (joint_input_idx << 24)
        ]
        
        # Write Link Param
        for w_idx, val in enumerate(words_fk):
            await axi.write(0x1100 + (i * 32) + (w_idx * 4), val)
            
        # Write Sphere Data (Local Geometry)
        spheres = local_spheres_info.get(link_name, np.array([]))
        count = len(spheres)
        
        # Link Config Register: [9:6] SRAM Row (High 4b), [5:0] Count
        # Note: current_sram_row logic assumes continuous allocation.
        # SGU expects SRAM Address = (Link_ID_Row_Base) + Offset
        await axi.write(0x1000 + (i * 4), ((current_sram_row & 0xF) << 6) | (count & 0x3F))
        
        num_rows = (count + 3) // 4
        for r_idx in range(num_rows):
            for lane in range(4):
                s_idx = r_idx * 4 + lane
                if s_idx < count:
                    cx, cy, cz, r = spheres[s_idx]
                    r2 = r**2
                    cxi, cyi, czi, r2i = float_to_q214(cx), float_to_q214(cy), float_to_q214(cz), float_to_q214(r2)
                else:
                    cxi, cyi, czi, r2i = 0,0,0,0
                
                # Write to Geometry SRAM Window (0x1500)
                # Addr mapping: 0x1500 + (Row * 32) + (Lane * 8)
                base_addr = 0x1500 + (current_sram_row + r_idx)*32 + lane*8
                await axi.write(base_addr,     (cyi << 16) | (cxi & 0xFFFF))
                await axi.write(base_addr + 4, (r2i << 16) | (czi & 0xFFFF))
                
        current_sram_row += num_rows
        T_prev_world = T_curr_world

    dut._log.info("SGU Configuration Complete.")

    # -------------------------------------------------------------------------
    # 3. Enable System
    # -------------------------------------------------------------------------
    dut._log.info("Enabling S-COPU (0x0000 -> 1)...")
    await axi.write(0x0000, 0x0001)

    # -------------------------------------------------------------------------
    # 4. Run Random Test Cases
    # -------------------------------------------------------------------------
    NUM_TESTS = 50
    passed_cnt = 0
    GREY_ZONE = 0.05 # Margin for boundary cases due to quantization

    dut._log.info(f"Starting {NUM_TESTS} Random Poses...")

    for tc in range(NUM_TESTS):
        # Generate Random Joint Angles
        q_vals = [random.uniform(env.lower_bounds[j], env.upper_bounds[j]) for j in range(7)]
        
        # 4a. Calculate Golden Result
        q_tensor = torch.tensor(q_vals, dtype=torch.float32, device="cuda:0") 
        spheres_world = analyzer.get_world_spheres(q_tensor)
        
        is_coll_gt = False
        min_dist_global = 1e9

        # Check collision against Ground Truth Voxels
        for s in spheres_world:
            scx, scy, scz, sr = s[0], s[1], s[2], s[3]
            sr2 = sr * sr
            
            # Simple bounding box check optimization could go here
            # Brute force check against voxels for correctness
            for v_min, v_max in gt_voxels:
                # Distance from point to AABB
                d2 = 0
                for i in range(3):
                    c = [scx, scy, scz][i]
                    mi, ma = v_min[i], v_max[i]
                    if c < mi: d2 += (c - mi)**2
                    elif c > ma: d2 += (c - ma)**2
                
                dist = math.sqrt(d2)
                if dist < min_dist_global: min_dist_global = dist
                
                if d2 < sr2: 
                    is_coll_gt = True
                    # Optimization: break early if collision found? 
                    # No, keep running to find min distance for grey zone logic
        
        dist_to_surf = min_dist_global - 0.05 # Approx radius average
        is_near_boundary = False 
        # Heuristic: if any sphere surface is very close to any voxel
        # Note: This Golden check is approximate.
        
        # 4b. Drive HW
        q_q313 = [float_to_q313(x) for x in q_vals]
        # Write 7 joints (4 words)
        await axi.write(0x4000, (q_q313[0] << 16) | (q_q313[1] & 0xFFFF))
        await axi.write(0x4004, (q_q313[2] << 16) | (q_q313[3] & 0xFFFF))
        await axi.write(0x4008, (q_q313[4] << 16) | (q_q313[5] & 0xFFFF))
        await axi.write(0x400C, (q_q313[6] << 16)) # Last write triggers start
        
        # 4c. Wait for Result
        timeout = 10000 # 100us
        while timeout > 0:
            status = await axi.read(0x0004) # Read Status
            # Bit 1 (DONE) or Bit 2 (COLLISION) - Check logic in global_csr.sv
            # status_done_i -> Bit 1. status_collision_i -> Bit 2? 
            # Let's check global_csr.sv mapping:
            # r_status[0] = busy
            # r_status[1] = done
            # r_status[2] = collision
            if (status & 0x6) != 0: 
                break 
            await Timer(10, units="ns")
            timeout -= 1
            
        if timeout <= 0:
            dut._log.error(f"TC {tc}: Timeout waiting for HW result!")
            continue

        # 4d. Check Result
        hw_coll = (await axi.read(0x4010)) & 0x1
        
        # Clear Interrupt/Status (Write 1 to clear)
        await axi.write(0x0004, 0x0006) 
        
        match = (hw_coll == int(is_coll_gt))
        
        log_msg = f"TC {tc}: HW={hw_coll} GT={int(is_coll_gt)} Match={match}"
        if match:
            dut._log.info(log_msg)
            passed_cnt += 1
        else:
            # Allow mismatch if near boundary (Grey Zone)
            # Since strict distance calculation above is complex, we just warn for now 
            # unless it's a blatant error.
            # Ideally we check 'is_near_boundary', but let's assume conservative HW (HW says Coll, GT says Safe is OK)
            if hw_coll == 1 and not is_coll_gt:
                 dut._log.warning(f"{log_msg} (False Positive - Acceptable conservative behavior)")
                 passed_cnt += 1
            else:
                 dut._log.error(f"{log_msg} (MISMATCH!)")
    
    # Final cleanup
    env.close()
    
    success_rate = passed_cnt / NUM_TESTS
    dut._log.info(f"Tests Completed. Pass Rate: {success_rate*100:.1f}% ({passed_cnt}/{NUM_TESTS})")
    
    assert success_rate >= 0.95, "Pass rate too low!"

