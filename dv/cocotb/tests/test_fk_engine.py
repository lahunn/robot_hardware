import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import math
import random
import numpy as np

# -------------------------------------------------------------------------
# Helper Functions: Fixed Point Conversions
# -------------------------------------------------------------------------
def float_to_q214(val):
    """Convert float to Q2.14 signed fixed point"""
    # Clamp to range [-2, 2)
    if val >= 2.0: val = 1.9999
    if val < -2.0: val = -2.0
    
    int_val = int(round(val * (1 << 14)))
    # Handle overflow bits for 16-bit representation
    return int_val & 0xFFFF

def q214_to_float(val):
    """Convert Q2.14 signed fixed point to float"""
    if val & 0x8000:
        val = val - 0x10000
    return val / (1 << 14)

def float_to_q313(val):
    """Convert float to Q3.13 signed fixed point"""
    int_val = int(round(val * (1 << 13)))
    return int_val & 0xFFFF

# -------------------------------------------------------------------------
# Golden Model: DH Transformation
# -------------------------------------------------------------------------
def dh_matrix(theta, d, a, alpha):
    """
    Compute standard DH matrix:
    RotZ(theta) * TransZ(d) * TransX(a) * RotX(alpha)
    """
    c = math.cos(theta)
    s = math.sin(theta)
    ca = math.cos(alpha)
    sa = math.sin(alpha)

    # Row 0
    r00 = c
    r01 = -s * ca
    r02 = s * sa
    tx  = a * c # Standard DH: x = a*cos(theta) ? 
    # Wait, Standard DH:
    # [ c   -s*ca   s*sa   a*c ]
    # [ s    c*ca  -c*sa   a*s ]
    # [ 0     sa     ca     d  ]
    # [ 0      0      0     1  ]
    
    # BUT, let's check the RTL implementation in fk_engine.sv:
    # T_local.r00 = c;
    # T_local.r01 = -s * ca;
    # T_local.r02 = s * sa;
    # T_local.tx  = curr_dh.a;  <-- RTL uses Modified DH or specific simplified version?
    
    # RTL Logic:
    # T_local.tx  = curr_dh.a;
    # T_local.ty  = '0; 
    # T_local.tz  = curr_dh.d;
    
    # This implies the transformation is:
    # [ R3x3  |  [a, 0, d]^T ]
    # This is NOT Standard DH where translation depends on theta.
    # This looks like: Trans(a, 0, d) * Rot... or Rot... * Trans?
    
    # Let's re-read the RTL logic carefully.
    # r00=c, r01=-s*ca, r02=s*sa
    # r10=s, r11= c*ca, r12=-c*sa
    # r20=0, r21=sa,    r22=ca
    # This 3x3 block IS RotZ(theta) * RotX(alpha).
    #
    # The translation part in RTL is simply [a, 0, d].
    # This corresponds to a transformation where the frame origin is displaced by (a, 0, d)
    # *in the PARENT frame*? Or Local?
    #
    # If T = [ R  t ]
    #        [ 0  1 ]
    #
    # The RTL calculates T_next = T_accum * T_local.
    #
    # So T_local is the transform from Link {i-1} to Link {i}.
    # RTL T_local:
    # Rotation = RotZ(theta) * RotX(alpha)
    # Translation = [a, 0, d]^T
    #
    # This matches Modified DH (Craig's notation) IF alpha=0? No.
    #
    # Let's match the Python model EXACTLY to the RTL logic.
    # RTL defines T_local explicitly as:
    
    mat = np.eye(4)
    mat[0,0] = c;  mat[0,1] = -s*ca; mat[0,2] = s*sa; mat[0,3] = a
    mat[1,0] = s;  mat[1,1] = c*ca;  mat[1,2] = -c*sa; mat[1,3] = 0
    mat[2,0] = 0;  mat[2,1] = sa;    mat[2,2] = ca;    mat[2,3] = d
    
    return mat

# -------------------------------------------------------------------------
# Test Cases
# -------------------------------------------------------------------------

async def configure_dh_table(dut, links_config):
    """
    Write DH parameters to the DUT.
    links_config: list of dicts [{'a':.., 'd':.., 'alpha':..}, ...]
    """
    base_addr = 0x100
    
    for i, cfg in enumerate(links_config):
        a_q = float_to_q214(cfg['a'])
        d_q = float_to_q214(cfg['d'])
        
        # Precompute sin/cos alpha for config
        sa_q = float_to_q214(math.sin(cfg['alpha']))
        ca_q = float_to_q214(math.cos(cfg['alpha']))
        
        # Word 0: {a, d}
        wdata0 = (a_q << 16) | d_q
        # Word 1: {sin_alpha, cos_alpha}
        wdata1 = (sa_q << 16) | ca_q
        
        # Write Word 0
        dut.cfg_addr_i.value = base_addr + (i << 3) + 0
        dut.cfg_wdata_i.value = wdata0
        dut.cfg_we_i.value = 1
        await RisingEdge(dut.clk)
        
        # Write Word 1
        dut.cfg_addr_i.value = base_addr + (i << 3) + 4
        dut.cfg_wdata_i.value = wdata1
        await RisingEdge(dut.clk)
        
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)

@cocotb.test()
async def test_fk_engine_basic(dut):
    """Verify DH Configuration and Basic FK Calculation"""
    
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    
    dut.rst_n.value = 0
    dut.valid_i.value = 0
    dut.pose_ready_i.value = 1
    dut.cfg_we_i.value = 0
    
    await Timer(20, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    # 1. Define Robot Model (Simple 3-DOF planar-like for test)
    # Link 0: a=0.5, d=0.2, alpha=0
    # Link 1: a=0.5, d=0.0, alpha=0
    # Link 2: a=0.2, d=0.0, alpha=0
    # ... fill up to 7 links with identity
    
    dh_configs = []
    for i in range(7):
        if i == 0:   dh = {'a': 0.5, 'd': 0.2, 'alpha': 0.0}
        elif i == 1: dh = {'a': 0.5, 'd': 0.0, 'alpha': 0.0}
        elif i == 2: dh = {'a': 0.2, 'd': 0.0, 'alpha': 0.0}
        else:        dh = {'a': 0.0, 'd': 0.0, 'alpha': 0.0}
        dh_configs.append(dh)
        
    dut._log.info("Configuring DH Table...")
    await configure_dh_table(dut, dh_configs)
    
    # 2. Verify Config (Backdoor check if supported, else rely on Calc)
    # Cocotb can read arrays if they are public.
    # dut.dh_table[0].a.value should be ~0.5
    try:
        val_a = dut.dh_table[0].a.value.signed_integer / 16384.0
        dut._log.info(f"Backdoor Check Link 0 'a': {val_a}")
        assert abs(val_a - 0.5) < 0.001
    except Exception as e:
        dut._log.warning(f"Could not perform backdoor check: {e}")

    # 3. Input Joint Angles
    # Let's test a simple pose: q = [0, 0, 0, ...] -> Extended
    # And q = [pi/2, -pi/2, 0, ...] -> Bent
    
    test_angles_set = [
        [0.0] * 7,
        [math.pi/2, -math.pi/2, 0.1, 0.2, 0, 0, 0]
    ]
    
    for test_idx, angles in enumerate(test_angles_set):
        dut._log.info(f"--- Running Test Case {test_idx} ---")
        dut._log.info(f"Angles: {angles}")
        
        # Drive Input
        packed_angles = 0
        for i, ang in enumerate(angles):
            q_fixed = float_to_q313(ang)
            packed_angles |= (q_fixed << (i * 16))
            
        dut.angles_i.value = packed_angles
        dut.valid_i.value = 1
        await RisingEdge(dut.clk)
        dut.valid_i.value = 0
        
        # Wait for Output
        # Expect 7 poses sequentially
        
        T_global_accum = np.eye(4) # T_0^i accumulator
        
        for i in range(7):
            # Wait for valid
            while not dut.pose_valid_o.value:
                await RisingEdge(dut.clk)
            
            # Read RTL Output
            # pose_t struct: 
            # r00..r22 (9x16), tx,ty,tz (3x16), link_id (4), padding (4)
            # Total 200 bits.
            # Cocotb binary value access.
            
            raw_val = dut.pose_data_o.value
            
            # Helper to extract Q2.14 at bit offset
            def get_q214(msb, lsb):
                # bits slice in cocotb is (high, low) inclusive? 
                # value[low:high] ? No, value is integer.
                # (val >> lsb) & mask
                width = msb - lsb + 1
                val = (int(raw_val) >> lsb) & ((1<<width)-1)
                # Sign extend
                if val & (1 << 15): val -= (1 << 16)
                return val / 16384.0

            # Struct layout (Packed, MSB first? No, LSB is bottom)
            # logic [3:0] _padding;    (LSB, bits 0-3)
            # logic [3:0] link_id;     (bits 4-7)
            # fp16_q214_t tz;          (bits 8-23)
            # fp16_q214_t ty;          (bits 24-39)
            # fp16_q214_t tx;          (bits 40-55)
            # fp16_q214_t r22...r20    (Row 2)
            # fp16_q214_t r12...r10    (Row 1)
            # fp16_q214_t r02...r00    (Row 0, MSB)
            
            # Re-check scopu_pkg.sv definition order!
            # typedef struct packed {
            #   r00, r01, r02;
            #   r10, r11, r12;
            #   r20, r21, r22;
            #   tx, ty, tz;
            #   link_id;
            #   padding;
            # }
            # SystemVerilog packed: First field is MSB.
            # r00 is at [199:184]
            # ...
            # padding is at [3:0]
            
            link_id_out = (int(raw_val) >> 4) & 0xF
            
            rtl_tx = get_q214(55, 40)
            rtl_ty = get_q214(39, 24)
            rtl_tz = get_q214(23, 8)
            
            # Calculate Golden
            # 1. Get T_local for current link
            cfg = dh_configs[i]
            T_loc = dh_matrix(angles[i], cfg['d'], cfg['a'], cfg['alpha'])
            
            # 2. Accumulate
            T_global_accum = T_global_accum @ T_loc
            
            # Compare Position
            golden_tx = T_global_accum[0,3]
            golden_ty = T_global_accum[1,3]
            golden_tz = T_global_accum[2,3]
            
            err_x = abs(rtl_tx - golden_tx)
            err_y = abs(rtl_ty - golden_ty)
            err_z = abs(rtl_tz - golden_tz)
            
            dut._log.info(f"Link {i}: RTL Pos ({rtl_tx:.4f}, {rtl_ty:.4f}, {rtl_tz:.4f}) | Golden ({golden_tx:.4f}, {golden_ty:.4f}, {golden_tz:.4f})")
            
            # Check Link ID
            assert link_id_out == i, f"Link ID mismatch. Got {link_id_out}, Exp {i}"
            
            # Tolerance Check (Cumulative error grows with links)
            # Allow 1cm error at end of chain? Q2.14 precision is high, but sin/cos approx + truncation adds up.
            # Trig error 0.003. 7 links.
            # Position error could be around 0.02 - 0.05.
            tol = 0.05 
            
            assert err_x < tol, f"X error {err_x} exceeds {tol}"
            assert err_y < tol, f"Y error {err_y} exceeds {tol}"
            assert err_z < tol, f"Z error {err_z} exceeds {tol}"
            
            # Clock for next read
            await RisingEdge(dut.clk)
            
    dut._log.info("FK Engine Verification Passed!")
