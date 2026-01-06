import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge
import math
import numpy as np
import random

# -------------------------------------------------------------------------
# 1. DH Parameters & Helper Functions
# -------------------------------------------------------------------------
# IIWA DH Parameters (Standard DH) - Extracted and Verified
IIWA_DH = [
    {"a": 0.0, "d": 0.34, "alpha": math.pi / 2},
    {"a": 0.0, "d": 0.0, "alpha": -math.pi / 2},
    {"a": 0.0, "d": 0.40, "alpha": -math.pi / 2},
    {"a": 0.0, "d": 0.0, "alpha": math.pi / 2},
    {"a": 0.0, "d": 0.40, "alpha": math.pi / 2},
    {"a": 0.0, "d": 0.0, "alpha": -math.pi / 2},
    {"a": 0.0, "d": 0.152, "alpha": 0.0},
]

def float_to_q214(val):
    val = max(-2.0, min(1.9999, float(val)))
    return int(round(val * 16384)) & 0xFFFF

def q214_to_float(val):
    if val & 0x8000:
        val -= 65536
    return val / 16384.0

def float_to_q313(val):
    return int(round(val * 8192)) & 0xFFFF

def standard_dh_matrix(a, d, alpha, theta):
    c, s = math.cos(theta), math.sin(theta)
    ca, sa = math.cos(alpha), math.sin(alpha)
    # Standard DH: Rot_z(theta) * Trans_z(d) * Trans_x(a) * Rot_x(alpha)
    # T = [ c  -s*ca   s*sa   a*c ]
    #     [ s   c*ca  -c*sa   a*s ]
    #     [ 0   sa     ca     d   ]
    #     [ 0   0      0      1   ]
    return np.array([
        [c, -s * ca, s * sa, a * c],
        [s,  c * ca, -c * sa, a * s],
        [0,      sa,      ca, d],
        [0,       0,       0, 1]
    ])

# -------------------------------------------------------------------------
# 2. Test Bench Components
# -------------------------------------------------------------------------
class FKDriver:
    def __init__(self, dut):
        self.dut = dut
        self.dut.cfg_we_i.value = 0
        self.dut.valid_i.value = 0
        self.dut.pose_ready_i.value = 1 # Always ready to accept result

    async def reset(self):
        self.dut.rst_n.value = 0
        await RisingEdge(self.dut.clk)
        await RisingEdge(self.dut.clk)
        self.dut.rst_n.value = 1
        await RisingEdge(self.dut.clk)

    async def config_dh(self, dh_params):
        base = 0x100
        for i, cfg in enumerate(dh_params):
            # Encode params to fixed point
            a_fixed = float_to_q214(cfg["a"])
            d_fixed = float_to_q214(cfg["d"])
            sin_alpha_fixed = float_to_q214(math.sin(cfg["alpha"]))
            cos_alpha_fixed = float_to_q214(math.cos(cfg["alpha"]))
            
            # Write Word 0: {a, d}
            w0 = (a_fixed << 16) | d_fixed
            await self.config_write(base + i * 8, w0)
            
            # Write Word 1: {sin_alpha, cos_alpha}
            w1 = (sin_alpha_fixed << 16) | cos_alpha_fixed
            await self.config_write(base + i * 8 + 4, w1)

    async def config_write(self, addr, data):
        self.dut.cfg_addr_i.value = addr
        self.dut.cfg_wdata_i.value = data
        self.dut.cfg_we_i.value = 1
        await RisingEdge(self.dut.clk)
        self.dut.cfg_we_i.value = 0

    async def send_angles(self, angles):
        # Pack 7 angles into angles_i input (112 bits)
        # angles_i is a packed struct with one member: logic signed [15:0] angles [6:0];
        # angles[0] is at [15:0], angles[6] is at [111:96]
        packed_val = 0
        for i, ang in enumerate(angles):
            val = float_to_q313(ang)
            packed_val |= (val & 0xFFFF) << (i * 16)
            
        self.dut.angles_i.value = packed_val
        self.dut.valid_i.value = 1
        await RisingEdge(self.dut.clk)
        self.dut.valid_i.value = 0

async def monitor_poses(dut, expected_poses):
    """
    Monitors output poses and compares with expected.
    """
    collected_poses = []
    
    # We expect 7 poses for 7 links
    for i in range(7):
        # Wait for valid output
        while not dut.pose_valid_o.value:
            await RisingEdge(dut.clk)
        
        # Read Pose
        # Output is `pose_t pose_data_o` (200 bits).
        # Layout (MSB first):
        # r00, r01, r02, r10, r11, r12, r20, r21, r22, tx, ty, tz, link_id, padding
        
        val = dut.pose_data_o.value.integer
        
        def extract_q214(full_val, bit_offset):
            # Extract 16 bits
            chunk = (full_val >> bit_offset) & 0xFFFF
            return q214_to_float(chunk)
        
        mat = np.eye(4)
        mat[0,0] = extract_q214(val, 184)
        mat[0,1] = extract_q214(val, 168)
        mat[0,2] = extract_q214(val, 152)
        
        mat[1,0] = extract_q214(val, 136)
        mat[1,1] = extract_q214(val, 120)
        mat[1,2] = extract_q214(val, 104)
        
        mat[2,0] = extract_q214(val, 88)
        mat[2,1] = extract_q214(val, 72)
        mat[2,2] = extract_q214(val, 56)
        
        mat[0,3] = extract_q214(val, 40) # tx
        mat[1,3] = extract_q214(val, 24) # ty
        mat[2,3] = extract_q214(val, 8)  # tz
        
        link_id = (val >> 4) & 0xF
        
        collected_poses.append((link_id, mat))
        
        # Check against expected
        exp_mat = expected_poses[i]
        
        # Compare
        diff = np.abs(mat - exp_mat)
        max_diff = np.max(diff)
        
        pos_err = np.linalg.norm(mat[:3,3] - exp_mat[:3,3])
        rot_err = np.linalg.norm(mat[:3,:3] - exp_mat[:3,:3])
        
        dut._log.info(f"Link {link_id}: Pos Err={pos_err:.6f}, Rot Err={rot_err:.6f}")
        
        if pos_err > 0.005: # 5mm tolerance for fixed point
            dut._log.error(f"Link {link_id} Position Mismatch!\nGot:\n{mat}\nExp:\n{exp_mat}")
            raise ValueError(f"Link {link_id} Position Error too high: {pos_err}")
            
        await RisingEdge(dut.clk) # Consume one cycle
        
    return collected_poses

# -------------------------------------------------------------------------
# 3. Main Test
# -------------------------------------------------------------------------
@cocotb.test()
async def test_fk_engine_iiwa(dut):
    """
    Validates the FK Engine with Standard DH parameters for IIWA.
    """
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())
    
    driver = FKDriver(dut)
    await driver.reset()
    
    dut._log.info("Configuring DH Parameters...")
    await driver.config_dh(IIWA_DH)
    
    # Generate Random Angles
    angles = [random.uniform(-math.pi, math.pi) for _ in range(7)]
    # angles = [0.0] * 7 # Zero test
    
    dut._log.info(f"Test Angles: {[f'{a:.3f}' for a in angles]}")
    
    # Compute Expected Poses (Python Model)
    expected_poses = []
    T_curr = np.eye(4)
    for i, cfg in enumerate(IIWA_DH):
        T_local = standard_dh_matrix(cfg["a"], cfg["d"], cfg["alpha"], angles[i])
        T_curr = T_curr @ T_local
        expected_poses.append(T_curr)
        
    # Run Hardware
    dut._log.info("Starting Hardware Execution...")
    monitor_task = cocotb.start_soon(monitor_poses(dut, expected_poses))
    await driver.send_angles(angles)
    
    # Wait for completion
    await monitor_task
    
    dut._log.info("Test Passed!")
