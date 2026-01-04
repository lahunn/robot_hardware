import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
from cocotb.binary import BinaryValue

# Helper to convert float to Q2.14
def float_to_q214(val):
    # Q2.14: 1 sign, 1 integer, 14 fractional
    # Range: -2.0 to 1.9999
    # Scale by 2^14
    int_val = int(val * (1 << 14))
    if int_val > 32767: int_val = 32767
    if int_val < -32768: int_val = -32768
    return int_val & 0xFFFF

def q214_to_float(val):
    # Handle sign extension
    if val > 32767:
        val -= 65536
    return val / (1 << 14)

async def reset_dut(dut):
    dut.rst_n.value = 0
    dut.cfg_we_i.value = 0
    dut.angles_valid_i.value = 0
    dut.ready_i.value = 1 # Always ready for now
    await Timer(20, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

async def configure_sgu(dut):
    # 1. Configure LLUT for Link 0
    # Link 0: Start Row 0, Count 4
    # Address: 0x000 + (0 << 2) = 0x000
    # Data: {start_row[3:0], count[5:0]} = {0, 4} = 0x004
    
    dut.cfg_addr_i.value = 0x000
    dut.cfg_wdata_i.value = 0x004
    dut.cfg_we_i.value = 1
    await RisingEdge(dut.clk)
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)

    # 2. Write Sphere Data for Row 0 (4 Spheres)
    # Sphere 0: cx=1.0, cy=0.5, cz=0.25, r2=0.1
    # Sphere 1: cx=2.0, cy=0.0, cz=0.0,  r2=0.2
    # Sphere 2: cx=0.0, cy=0.0, cz=0.0,  r2=0.0 (Dummy)
    # Sphere 3: cx=0.0, cy=0.0, cz=0.0,  r2=0.0 (Dummy)
    
    spheres = [
        {'cx': 1.0, 'cy': 0.5, 'cz': 0.25, 'r2': 0.1},
        {'cx': 2.0, 'cy': 0.0, 'cz': 0.0,  'r2': 0.2},
        {'cx': 0.0, 'cy': 0.0, 'cz': 0.0,  'r2': 0.0},
        {'cx': 0.0, 'cy': 0.0, 'cz': 0.0,  'r2': 0.0}
    ]
    
    base_addr = 0x080
    
    for i, s in enumerate(spheres):
        cx = float_to_q214(s['cx'])
        cy = float_to_q214(s['cy'])
        cz = float_to_q214(s['cz'])
        r2 = float_to_q214(s['r2'])
        
        # Write 1: {cz, r2} (LSB 32 bits of the 64-bit sphere)
        # Packed struct: cx, cy, cz, r2 (LSB)
        # So [31:0] is {cz, r2}
        wdata1 = (cz << 16) | r2
        
        # Write 2: {cx, cy} (MSB 32 bits)
        wdata2 = (cx << 16) | cy
        
        # Address doesn't strictly matter for the intermediate writes, 
        # but let's increment it for realism.
        # The 8th write determines the row.
        
        dut.cfg_addr_i.value = base_addr + (i * 8) 
        dut.cfg_wdata_i.value = wdata1
        dut.cfg_we_i.value = 1
        await RisingEdge(dut.clk)
        
        dut.cfg_addr_i.value = base_addr + (i * 8) + 4
        dut.cfg_wdata_i.value = wdata2
        await RisingEdge(dut.clk)
        
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)

@cocotb.test()
async def test_sgu_basic_flow(dut):
    """
    Test SGU basic flow:
    1. Configure Link 0 with 4 spheres.
    2. Send one angle packet.
    3. Verify output spheres for Link 0.
    """
    
    # Start Clock
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    
    # Reset
    await reset_dut(dut)
    
    # Configure
    await configure_sgu(dut)
    
    # Send Angles
    # Just dummy data, FK engine ignores values for now and uses link_id as translation
    dut.angles_data_i.value = 0 
    dut.angles_valid_i.value = 1
    await RisingEdge(dut.clk)
    dut.angles_valid_i.value = 0
    
    # Wait for Output
    # We expect Link 0 output.
    # FK Engine: Link 0 -> tx=0, ty=0, tz=0.
    # Parallel Transform: Global = Local + Translation.
    # So Output = Input.
    
    # Wait for valid
    for _ in range(20):
        await RisingEdge(dut.clk)
        if dut.sphere_valid_o.value == 1:
            break
    
    assert dut.sphere_valid_o.value == 1, "Output valid never asserted"
    
    # Check Data
    # We expect 4 spheres.
    # Sphere 0: cx=1.0
    
    # Access packed array output
    # sphere_data_o is [3:0] of sphere_geo_t
    # sphere_geo_t is packed.
    # Cocotb sees it as a large binary vector.
    # We need to slice it.
    # sphere_geo_t width: 16*4 + 6 + 4 + 1 = 64 + 11 = 75 bits.
    # 4 lanes = 300 bits.
    
    # Let's just check the first sphere (Lane 0)
    # Lane 0 is at the LSB end?
    # sphere_data_o[0] is LSB.
    
    # Helper to extract field from packed struct
    # sphere_geo_t:
    # cx (16), cy (16), cz (16), r2 (16), sphere_idx (6), link_id (4), valid (1)
    # Total 75 bits.
    
    data = dut.sphere_data_o.value
    
    # Lane 0
    lane0 = data & ((1<<75) - 1)
    
    # Extract fields
    valid = lane0 & 1
    link_id = (lane0 >> 1) & 0xF
    sphere_idx = (lane0 >> 5) & 0x3F
    r2 = (lane0 >> 11) & 0xFFFF
    cz = (lane0 >> 27) & 0xFFFF
    cy = (lane0 >> 43) & 0xFFFF
    cx = (lane0 >> 59) & 0xFFFF
    
    dut._log.info(f"Lane 0: Valid={valid}, Link={link_id}, Idx={sphere_idx}")
    dut._log.info(f"Coords: ({q214_to_float(cx)}, {q214_to_float(cy)}, {q214_to_float(cz)})")
    
    assert valid == 1, "Lane 0 should be valid"
    assert link_id == 0, "Link ID should be 0"
    assert sphere_idx == 0, "Sphere Index should be 0"
    
    # Check Coords (Sphere 0 was 1.0, 0.5, 0.25)
    assert abs(q214_to_float(cx) - 1.0) < 0.01
    assert abs(q214_to_float(cy) - 0.5) < 0.01
    assert abs(q214_to_float(cz) - 0.25) < 0.01
    
    dut._log.info("SGU Basic Flow Test Passed!")

