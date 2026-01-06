import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge
import math
import numpy as np
import random
import sys
import os

# -------------------------------------------------------------------------
# 1. Standard DH Parameters (KUKA LBR iiwa 7 R800 - Textbook)
# -------------------------------------------------------------------------
IIWA_DH_MANUAL = [
    {'a': 0.0000, 'd': 0.3400, 'alpha': -math.pi/2, 'theta_off': 0.0},
    {'a': 0.0000, 'd': 0.0000, 'alpha': math.pi/2, 'theta_off': 0.0},
    {'a': 0.0000, 'd': 0.4000, 'alpha': math.pi/2, 'theta_off': 0.0},
    {'a': 0.0000, 'd': 0.0000, 'alpha': -math.pi/2, 'theta_off': 0.0},
    {'a': 0.0000, 'd': 0.4000, 'alpha': -math.pi/2, 'theta_off': 0.0},
    {'a': 0.0000, 'd': 0.0000, 'alpha': math.pi/2, 'theta_off': 0.0},
    {'a': 0.0000, 'd': 0.1260, 'alpha': 0.0000, 'theta_off': 0.0},
]

# -------------------------------------------------------------------------
# 2. Math Helpers
# -------------------------------------------------------------------------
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
    return np.array([
        [c, -s * ca, s * sa, a * c],
        [s, c * ca, -c * sa, a * s],
        [0, sa, ca, d],
        [0, 0, 0, 1]
    ])

# -------------------------------------------------------------------------
# 3. Test Drivers
# -------------------------------------------------------------------------
class SGUDriver:
    def __init__(self, dut):
        self.dut = dut
        self.dut.cfg_we_i.value = 0
        self.dut.angles_valid_i.value = 0
        self.dut.ready_i.value = 1 # Predictor ready

    async def reset(self):
        self.dut.rst_n.value = 0
        await RisingEdge(self.dut.clk)
        await RisingEdge(self.dut.clk)
        self.dut.rst_n.value = 1
        await RisingEdge(self.dut.clk)

    async def config_write(self, addr, data):
        self.dut.cfg_addr_i.value = addr
        self.dut.cfg_wdata_i.value = data
        self.dut.cfg_we_i.value = 1
        await RisingEdge(self.dut.clk)
        self.dut.cfg_we_i.value = 0

    async def send_angles(self, angles):
        packed = 0
        for i, ang in enumerate(angles):
            packed |= float_to_q313(ang) << (i * 16)
        self.dut.angles_data_i.value = packed
        self.dut.angles_valid_i.value = 1
        
        # Wait for handshake
        # Protocol: valid_i -> ready_o goes low (busy) -> ready_o goes high (done)
        # Note: In sphere_gen_top, angles_ready_o indicates "Ready to accept NEW angles".
        # It goes low when processing starts.
        
        # Wait for accept
        await RisingEdge(self.dut.clk) 
        self.dut.angles_valid_i.value = 0
        
        # Wait for processing done (ready_o High) is handled in main loop by waiting for output spheres
        
async def configure_dh(driver, dh_params):
    base = 0x100
    for i, cfg in enumerate(dh_params):
        w0 = (float_to_q214(cfg["a"]) << 16) | float_to_q214(cfg["d"])
        w1 = (float_to_q214(math.sin(cfg["alpha"])) << 16) | float_to_q214(math.cos(cfg["alpha"]))
        await driver.config_write(base + i * 8, w0)
        await driver.config_write(base + i * 8 + 4, w1)

async def configure_spheres(driver, spheres_per_link):
    # spheres_per_link: dict {link_idx: [(x,y,z,r), ...]}
    sram_base = 0x200
    llut_base = 0x000
    current_row = 0
    
    for link_id in range(7):
        spheres = spheres_per_link.get(link_id, [])
        count = len(spheres)
        
        # Write LLUT: {StartRow[9:0], Count[5:0]} -> actually {StartRow[3:0], Count[5:0]} in simple encoding?
        # Looking at RTL: start_row <= llut_rdata[11:6]; num_spheres <= llut_rdata[5:0];
        # So StartRow is 6 bits.
        await driver.config_write(
            llut_base + link_id * 4, ((current_row & 0x3F) << 6) | (count & 0x3F)
        )

        # Write SRAM (4 spheres per row)
        rows_needed = (count + 3) // 4
        for r in range(rows_needed):
            for lane in range(4):
                idx = r * 4 + lane
                if idx < count:
                    sp = spheres[idx]
                    cx, cy, cz, r_val = [float_to_q214(x) for x in sp]
                    r2_val = float_to_q214(sp[3]**2) # Hardware expects r^2? 
                    # Checking previous script: yes, sp[3]**2. 
                    # But here I'll generate (x,y,z,r) and pass r^2.
                    # Wait, hardware stores `radius_sq`.
                else:
                    cx, cy, cz, r2_val = 0, 0, 0, 0

                # SRAM layout: 
                # Word 0: {cy, cx}
                # Word 1: {r2, cz}
                offset = (current_row + r) * 32 + lane * 8
                await driver.config_write(sram_base + offset, (cy << 16) | (cx & 0xFFFF))
                await driver.config_write(sram_base + offset + 4, (r2_val << 16) | (cz & 0xFFFF))
        
        current_row += rows_needed

async def collect_output(dut, expected_count):
    collected = []
    # Safety timeout
    for _ in range(10000):
        if dut.sphere_valid_o.value:
            data = dut.sphere_data_o.value
            # 4 Lanes, 75 bits each
            for lane in range(4):
                if len(collected) >= expected_count: break
                
                lane_val = (int(data) >> (lane * 75)) & ((1 << 75) - 1)
                # Bit 0 is valid
                if lane_val & 1:
                    # Extract fields
                    # Layout: 
                    # valid: 0
                    # link_id: 1..4 (4 bits)
                    # sphere_idx: 5..10 (6 bits)
                    # r2: 11..26 (16 bits)
                    # cz: 27..42
                    # cy: 43..58
                    # cx: 59..74
                    
                    cx = q214_to_float((lane_val >> 59) & 0xFFFF)
                    cy = q214_to_float((lane_val >> 43) & 0xFFFF)
                    cz = q214_to_float((lane_val >> 27) & 0xFFFF)
                    r2 = q214_to_float((lane_val >> 11) & 0xFFFF)
                    
                    collected.append((cx, cy, cz, r2))
                    
        if len(collected) >= expected_count:
            break
            
        await RisingEdge(dut.clk)
        
    return collected

# -------------------------------------------------------------------------
# 4. Main Verification
# -------------------------------------------------------------------------
@cocotb.test()
async def test_sgu_iiwa_internal(dut):
    """
    Verifies SGU hardware against Python Standard DH model.
    """
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())
    driver = SGUDriver(dut)
    await driver.reset()

    dut._log.info("Configuring SGU (Standard DH)...")
    await configure_dh(driver, IIWA_DH_MANUAL)
    
    # Generate Random Spheres
    # 2 spheres per link
    spheres_per_link = {}
    total_spheres = 0
    for i in range(7):
        # Local spheres: random positions around origin
        s1 = (random.uniform(-0.1, 0.1), random.uniform(-0.1, 0.1), random.uniform(-0.1, 0.1), 0.05)
        s2 = (random.uniform(-0.1, 0.1), random.uniform(-0.1, 0.1), random.uniform(-0.1, 0.1), 0.03)
        spheres_per_link[i] = [s1, s2]
        total_spheres += 2
        
    await configure_spheres(driver, spheres_per_link)
    
    dut._log.info("Starting Random Tests...")
    
    for t in range(5):
        angles = [random.uniform(-1.5, 1.5) for _ in range(7)]
        dut._log.info(f"Test {t}: Angles {[f'{a:.2f}' for a in angles]}")
        
        # 1. Compute Expected Result (Python)
        expected_spheres = []
        
        T_curr = np.eye(4)
        transforms = []
        for i, cfg in enumerate(IIWA_DH_MANUAL):
            theta = angles[i] + cfg['theta_off']
            T_local = standard_dh_matrix(cfg['a'], cfg['d'], cfg['alpha'], theta)
            T_curr = T_curr @ T_local
            transforms.append(T_curr.copy())
            
        # Map spheres
        for link_id in range(7):
            T_link = transforms[link_id]
            for sp in spheres_per_link[link_id]:
                # Apply T_link to sp position
                p_local = np.array([sp[0], sp[1], sp[2], 1.0])
                p_global = T_link @ p_local
                
                expected_spheres.append((p_global[0], p_global[1], p_global[2], sp[3]**2))
                
        # 2. Run Hardware
        await driver.send_angles(angles)
        collected = await collect_output(dut, total_spheres)
        
        # 3. Compare
        # Note: Collected order might differ if SGU processes in parallel, but SGU processes links sequentially and lanes in parallel.
        # Order should be: Link 0 (s0, s1), Link 1 (s0, s1)...
        
        if len(collected) != len(expected_spheres):
            raise ValueError(f"Missing output! Got {len(collected)}, Exp {len(expected_spheres)}")
            
        for i, (got, exp) in enumerate(zip(collected, expected_spheres)):
            # Pos error
            dist = math.sqrt((got[0]-exp[0])**2 + (got[1]-exp[1])**2 + (got[2]-exp[2])**2)
            
            if dist > 0.01: # 1cm tolerance
                dut._log.error(f"Mismatch at sphere {i}: Got {got[:3]} Exp {exp[:3]} Dist {dist:.4f}")
                raise ValueError("Verification Failed")
                
    dut._log.info("PASS: SGU hardware matches Standard DH model.")