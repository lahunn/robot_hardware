import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import random
import math
import numpy as np

# -------------------------------------------------------------------------
# Helper Functions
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

class PTEngineDriver:
    def __init__(self, dut):
        self.dut = dut
        self.dut.valid_i.value = 0
        self.dut.pose_i.value = 0
        self.dut.local_spheres_i.value = 0
        self.dut.valid_mask_i.value = 0
        self.dut.base_sphere_idx_i.value = 0

    async def reset(self):
        self.dut.rst_n.value = 0
        await RisingEdge(self.dut.clk)
        await RisingEdge(self.dut.clk)
        self.dut.rst_n.value = 1
        await RisingEdge(self.dut.clk)

    async def send_batch(self, pose, spheres, mask, base_idx):
        """
        Send one batch of 4 spheres + 1 pose.
        pose: dict {'R': 3x3 array, 't': 3x1 array, 'link_id': int}
        spheres: list of 4 dicts {'c': [x,y,z], 'r2': float}
        """
        # 1. Pack Pose
        # pose_t struct: r00..r22, tx,ty,tz, link_id, padding
        # LSB is padding.
        # Check scopu_pkg for order.
        # r00 is MSB? Usually struct packed fields are from left to right in bit range.
        # But in assignment: r00 is [199:184] etc.
        
        # To match SystemVerilog packed struct logic:
        # fields are concatenated. First field is MSB.
        
        p_val = 0
        # Row 0
        p_val = (p_val << 16) | float_to_q214(pose['R'][0,0])
        p_val = (p_val << 16) | float_to_q214(pose['R'][0,1])
        p_val = (p_val << 16) | float_to_q214(pose['R'][0,2])
        # Row 1
        p_val = (p_val << 16) | float_to_q214(pose['R'][1,0])
        p_val = (p_val << 16) | float_to_q214(pose['R'][1,1])
        p_val = (p_val << 16) | float_to_q214(pose['R'][1,2])
        # Row 2
        p_val = (p_val << 16) | float_to_q214(pose['R'][2,0])
        p_val = (p_val << 16) | float_to_q214(pose['R'][2,1])
        p_val = (p_val << 16) | float_to_q214(pose['R'][2,2])
        # Translation
        p_val = (p_val << 16) | float_to_q214(pose['t'][0])
        p_val = (p_val << 16) | float_to_q214(pose['t'][1])
        p_val = (p_val << 16) | float_to_q214(pose['t'][2])
        # Link ID
        p_val = (p_val << 4)  | (pose['link_id'] & 0xF)
        # Padding
        p_val = (p_val << 4)  | 0
        
        self.dut.pose_i.value = p_val
        
        # 2. Pack Spheres (256 bits)
        # [Lane 3] ... [Lane 0]
        # Each lane: r2(MSB), cz, cy, cx(LSB)
        
        s_val = 0
        for i in reversed(range(4)): # 3 -> 0
            s = spheres[i]
            lane_val = 0
            lane_val = (lane_val << 16) | float_to_q214(s['r2'])
            lane_val = (lane_val << 16) | float_to_q214(s['c'][2])
            lane_val = (lane_val << 16) | float_to_q214(s['c'][1])
            lane_val = (lane_val << 16) | float_to_q214(s['c'][0])
            
            s_val = (s_val << 64) | lane_val
            
        self.dut.local_spheres_i.value = s_val
        self.dut.valid_mask_i.value = mask
        self.dut.base_sphere_idx_i.value = base_idx
        self.dut.valid_i.value = 1
        
        await RisingEdge(self.dut.clk)
        self.dut.valid_i.value = 0 # Single cycle pulse

# -------------------------------------------------------------------------
# Test Cases
# -------------------------------------------------------------------------

@cocotb.test()
async def test_pt_engine_random(dut):
    """Randomized test for Parallel Transform Engine"""
    
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())
    driver = PTEngineDriver(dut)
    await driver.reset()
    
    # Generate Test Vectors
    num_tests = 10
    
    for t in range(num_tests):
        dut._log.info(f"--- Test Batch {t} ---")
        
        # 1. Random Pose
        # Simple rotation around Z or arbitrary
        theta = random.uniform(-3.14, 3.14)
        c, s = math.cos(theta), math.sin(theta)
        R = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
        tx = random.uniform(-1.0, 1.0)
        ty = random.uniform(-1.0, 1.0)
        tz = random.uniform(-1.0, 1.0)
        
        pose_cfg = {
            'R': R,
            't': [tx, ty, tz],
            'link_id': random.randint(0, 15)
        }
        
        # 2. Random Spheres
        spheres = []
        for i in range(4):
            spheres.append({
                'c': [random.uniform(-0.5, 0.5) for _ in range(3)],
                'r2': random.uniform(0.01, 0.1)
            })
            
        mask = 0xF # All valid
        base_idx = t * 4
        
        # 3. Drive
        await driver.send_batch(pose_cfg, spheres, mask, base_idx)
        
        # 4. Wait for latency (3 cycles)
        # The output valid should go high 3 cycles later
        # Cycle 0: Input driven
        # Cycle 1: S1
        # Cycle 2: S2
        # Cycle 3: S3 (Output valid)
        
        await RisingEdge(dut.clk) 
        await RisingEdge(dut.clk)
        
        # Verify Output
        if dut.valid_o.value != 1:
            await RisingEdge(dut.clk) # Wait one more if needed
            
        assert dut.valid_o.value == 1, "Output valid not asserted at expected latency"
        
        # Read Output
        # spheres_o is packed array [3:0]
        # We need to slice it.
        # Width per sphere: 75 bits.
        
        raw_out = dut.spheres_o.value
        
        for i in range(4):
            # Extract Lane i
            # LSB is Lane 0
            offset = i * 75
            
            # Helper to get bits
            def get_bits(val, offset, width):
                mask = (1 << width) - 1
                return (val >> offset) & mask
                
            # sphere_geo_t: cx, cy, cz, r2, idx, link, valid
            # MSB: cx
            lane_bits = get_bits(int(raw_out), offset, 75)
            
            # Check Valid
            valid_bit = lane_bits & 1
            assert valid_bit == 1, f"Lane {i} valid bit 0"
            
            # Extract Coords
            # valid(1), link(4), idx(6), r2(16), cz(16), cy(16), cx(16) -> Wait order?
            # struct packed { cx; cy; cz; r2; ... }
            # cx is MSB [74:59]
            
            cx_int = get_bits(lane_bits, 59, 16)
            cy_int = get_bits(lane_bits, 43, 16)
            cz_int = get_bits(lane_bits, 27, 16)
            
            # Calculate Golden
            p_local = np.array(spheres[i]['c'])
            p_world = R @ p_local + np.array([tx, ty, tz])
            
            # RTL Result
            rtl_x = q214_to_float(cx_int)
            rtl_y = q214_to_float(cy_int)
            rtl_z = q214_to_float(cz_int)
            
            # Compare
            tol = 0.005 # Tolerance for Q2.14 rounding
            
            dut._log.info(f"Lane {i}: Local{p_local} -> World RTL({rtl_x:.3f},{rtl_y:.3f},{rtl_z:.3f}) Exp({p_world[0]:.3f},{p_world[1]:.3f},{p_world[2]:.3f})")
            
            assert abs(rtl_x - p_world[0]) < tol, f"X Mismatch: {rtl_x} vs {p_world[0]}"
            assert abs(rtl_y - p_world[1]) < tol, f"Y Mismatch: {rtl_y} vs {p_world[1]}"
            assert abs(rtl_z - p_world[2]) < tol, f"Z Mismatch: {rtl_z} vs {p_world[2]}"
            
    dut._log.info("PT Engine Random Test Passed!")
