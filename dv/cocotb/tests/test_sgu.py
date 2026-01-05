import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import math
import numpy as np

# -------------------------------------------------------------------------
# Helpers
# -------------------------------------------------------------------------
def float_to_q214(val):
    val = float(val)
    if val >= 2.0: val = 1.9999
    if val < -2.0: val = -2.0
    int_val = int(round(val * 16384))
    return int_val & 0xFFFF

def q214_to_float(val):
    if val & 0x8000:
        val -= 65536
    return val / 16384.0

def float_to_q313(val):
    int_val = int(round(val * 8192))
    return int_val & 0xFFFF

# -------------------------------------------------------------------------
# Models
# -------------------------------------------------------------------------
def dh_matrix(theta, d, a, alpha):
    c = math.cos(theta)
    s = math.sin(theta)
    ca = math.cos(alpha)
    sa = math.sin(alpha)
    mat = np.eye(4)
    mat[0,0] = c;  mat[0,1] = -s*ca; mat[0,2] = s*sa; mat[0,3] = a
    mat[1,0] = s;  mat[1,1] = c*ca;  mat[1,2] = -c*sa; mat[1,3] = 0
    mat[2,0] = 0;  mat[2,1] = sa;    mat[2,2] = ca;    mat[2,3] = d
    return mat

class SGUDriver:
    def __init__(self, dut):
        self.dut = dut
        self.dut.cfg_we_i.value = 0
        self.dut.angles_valid_i.value = 0
        self.dut.ready_i.value = 1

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
            packed |= (float_to_q313(ang) << (i*16))
        
        self.dut.angles_data_i.value = packed
        self.dut.angles_valid_i.value = 1
        
        # Wait for handshake (Valid & Ready high at RisingEdge)
        while True:
            if self.dut.angles_ready_o.value:
                await RisingEdge(self.dut.clk)
                break
            await RisingEdge(self.dut.clk)
             
        self.dut.angles_valid_i.value = 0

# -------------------------------------------------------------------------
# Test
# -------------------------------------------------------------------------
@cocotb.test()
async def test_sgu_integration(dut):
    """
    SGU Integration Test:
    1. Config DH (FK) and Spheres (SRAM).
    2. Stream 2 Poses back-to-back.
    3. Verify output spheres world coordinates.
    """
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())
    driver = SGUDriver(dut)
    await driver.reset()
    
    # Helper to check output batch
    async def check_batch(expected_points, timeout_cycles=200):
        # Wait for valid
        elapsed_cycles = 0
        while not dut.sphere_valid_o.value:
            await RisingEdge(dut.clk)
            elapsed_cycles += 1
            if elapsed_cycles >= timeout_cycles:
                raise TimeoutError(f"Timeout waiting for sphere_valid_o after {timeout_cycles} cycles")
            
        data = dut.sphere_data_o.value
        
        for i, exp in enumerate(expected_points):
            # Slice Lane i (75 bits)
            offset = i * 75
            val = (int(data) >> offset) & ((1<<75)-1)
            
            # Fields: cx[74:59], cy[58:43], cz[42:27] ... valid[0]
            # Valid is LSB
            valid = val & 1
            assert valid == 1, f"Lane {i} expected valid"
            
            cx = q214_to_float((val >> 59) & 0xFFFF)
            cy = q214_to_float((val >> 43) & 0xFFFF)
            cz = q214_to_float((val >> 27) & 0xFFFF)
            
            dut._log.info(f"  Got ({cx:.2f}, {cy:.2f}, {cz:.2f}) Exp {exp}")
            
            assert abs(cx - exp[0]) < 0.01
            assert abs(cy - exp[1]) < 0.01
            assert abs(cz - exp[2]) < 0.01
            
        await RisingEdge(dut.clk) # Consumed

    # --- 1. Configuration ---
    dut._log.info("Configuring SGU...")
    
    # 1.1 DH Parameters (FK Engine)
    dh_configs = [
        {'a': 0.5, 'd': 0.2, 'alpha': 0.0},
        {'a': 0.5, 'd': 0.0, 'alpha': 0.0},
        {'a': 0.2, 'd': 0.0, 'alpha': 0.0}
    ] + [{'a':0,'d':0,'alpha':0}]*4
    
    fk_base = 0x100
    for i, cfg in enumerate(dh_configs):
        w0 = (float_to_q214(cfg['a']) << 16) | float_to_q214(cfg['d'])
        w1 = (float_to_q214(math.sin(cfg['alpha'])) << 16) | float_to_q214(math.cos(cfg['alpha']))
        await driver.config_write(fk_base + i*8, w0)
        await driver.config_write(fk_base + i*8 + 4, w1)

    # 1.2 Local Spheres (SRAM)
    await driver.config_write(0x000, 0x004) # Link 0: Row 0, Count 4
    await driver.config_write(0x004, 0x040) # Link 1: Row 1, Count 0
    await driver.config_write(0x008, 0x045) # Link 2: Row 1, Count 5
    
    sram_base = 0x200
    for i in range(4):
        cx = float_to_q214(0.1 * (i+1))
        w0 = (0 << 16) | cx # cy=0, cx
        w1 = (0 << 16) | 0  # r2=0, cz=0
        await driver.config_write(sram_base + i*8, w0)
        await driver.config_write(sram_base + i*8 + 4, w1)
        
    for i in range(4):
        cy = float_to_q214(0.1 * (i+1))
        w0 = (cy << 16) | 0 # cy, cx=0
        w1 = 0
        await driver.config_write(sram_base + 32 + i*8, w0)
        await driver.config_write(sram_base + 32 + i*8 + 4, w1)
        
    cz = float_to_q214(0.1)
    w0 = 0
    w1 = (0 << 16) | cz
    await driver.config_write(sram_base + 64 + 0, w0)
    await driver.config_write(sram_base + 64 + 4, w1)
    for k in range(3):
        await driver.config_write(sram_base + 64 + 8 + k*8, 0)
        await driver.config_write(sram_base + 64 + 8 + k*8 + 4, 0)

    dut._log.info("Config Done.")
    
    # --- 2. Execution ---
    angles0 = [0.0] * 7
    angles1 = [math.pi/2] + [0.0]*6
    
    expected_pose0 = [
        [(0.6, 0, 0.2), (0.7, 0, 0.2), (0.8, 0, 0.2), (0.9, 0, 0.2)],
        [(1.2, 0.1, 0.2), (1.2, 0.2, 0.2), (1.2, 0.3, 0.2), (1.2, 0.4, 0.2)],
        [(1.2, 0.0, 0.3)]
    ]
    
    # Pose 1: q0 = pi/2, others 0.
    # Link 0 (Base): T_world_0 = Trans(0.5, 0, 0.2). Fixed.
    # Link 1: T_0_1 = RotZ(q0) * Trans(0.5, 0, 0)
    # Link 2: T_1_2 = Trans(0.2, 0, 0)
    # T_world_2 = T_world_0 * T_0_1 * T_1_2
    # R_world_0 = I, t_world_0 = [0.5, 0, 0.2]
    # R_0_1 = [0 -1 0; 1 0 0; 0 0 1], t_0_1 = [0, 0.5, 0] (Wait, RotZ(90)*[0.5, 0, 0] = [0, 0.5, 0])
    # T_world_1 = [0 -1 0 0.5; 1 0 0 0.5; 0 0 1 0.2; 0 0 0 1]
    # T_world_2 = T_world_1 * [1 0 0 0.2; 0 1 0 0; 0 0 1 0; 0 0 0 1]
    #           = [0 -1 0 0.5; 1 0 0 0.7; 0 0 1 0.2; 0 0 0 1]
    
    # Expected Pose 1:
    # Link 0: Local (x,0,0) -> World (0.5, x, 0.2)
    # Link 2: Local (0,y,0) -> World (0.5-y, 0.7, 0.2)
    # Link 2: Local (0,0,z) -> World (0.5, 0.7, 0.2+z)
    
    expected_pose1 = [
        # Link 0
        [(0.5, 0.1, 0.2), (0.5, 0.2, 0.2), (0.5, 0.3, 0.2), (0.5, 0.4, 0.2)],
        # Link 2 Batch 1
        [(0.4, 0.7, 0.2), (0.3, 0.7, 0.2), (0.2, 0.7, 0.2), (0.1, 0.7, 0.2)],
        # Link 2 Batch 2
        [(0.5, 0.7, 0.3)]
    ]

    dut._log.info("Sending Pose 0...")
    await driver.send_angles(angles0)
    
    dut._log.info("Checking Pose 0 Output...")
    await check_batch(expected_pose0[0])
    await check_batch(expected_pose0[1])
    await check_batch(expected_pose0[2])
    
    dut._log.info("Pose 0 Verified. Waiting for FK to be ready for Pose 1...")
    while not dut.angles_ready_o.value:
        await RisingEdge(dut.clk)

    dut._log.info("Sending Pose 1...")
    await driver.send_angles(angles1)
    
    dut._log.info("Checking Pose 1 Output...")
    await check_batch(expected_pose1[0])
    await check_batch(expected_pose1[1])
    await check_batch(expected_pose1[2])
    
    dut._log.info("SGU Integration Test Passed!")
