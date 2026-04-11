import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import random

def float_to_q214(val):
    """Convert float to Q2.14 signed 16-bit integer."""
    scaled = int(round(val * (1 << 14)))
    # Handle overflow/underflow for 16-bit signed
    if scaled > 32767: scaled = 32767
    if scaled < -32768: scaled = -32768
    return scaled & 0xFFFF # Return unsigned representation for packing

def q214_to_float(val):
    """Convert Q2.14 signed 16-bit integer to float."""
    # Handle signed 16-bit
    if val & 0x8000:
        val -= 0x10000
    return val / (1 << 14)

def pack_aabb(min_x, max_x, min_y, max_y, min_z, max_z):
    """Pack AABB fields into a single 96-bit integer."""
    res = 0
    res |= float_to_q214(min_x) << 80
    res |= float_to_q214(max_x) << 64
    res |= float_to_q214(min_y) << 48
    res |= float_to_q214(max_y) << 32
    res |= float_to_q214(min_z) << 16
    res |= float_to_q214(max_z) << 0
    return res

@cocotb.test()
async def test_intersection_unit_basic(dut):
    """Test basic intersection and non-intersection cases."""
    
    clock = Clock(dut.clk, 1, units="ns")
    cocotb.start_soon(clock.start())
    
    dut.rst_n.value = 0
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    # Test case 1: Sphere inside AABB
    # Sphere center (0.5, 0.5, 0.5), r=0.1 (r^2 = 0.01)
    # AABB (0, 0, 0) to (1, 1, 1)
    dut.sphere_cx.value = float_to_q214(0.5)
    dut.sphere_cy.value = float_to_q214(0.5)
    dut.sphere_cz.value = float_to_q214(0.5)
    dut.sphere_r2.value = float_to_q214(0.01)
    
    dut.aabb_i.value = pack_aabb(0.0, 1.0, 0.0, 1.0, 0.0, 1.0)
    
    dut.start_i.value = 1
    await RisingEdge(dut.clk)
    dut.start_i.value = 0
    
    # Wait for pipeline (3 stages)
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    
    dut._log.info(f"Test 1: intersect_o={dut.intersect_o.value}")
    assert dut.intersect_o.value == 1, "Sphere inside AABB should intersect"
    
    # Test case 2: Sphere far away from AABB
    # Sphere center (1.9, 1.9, 1.9), r=0.1 (r^2 = 0.01)
    # AABB (0, 0, 0) to (1, 1, 1)
    dut.sphere_cx.value = float_to_q214(1.9) 
    dut.sphere_cy.value = float_to_q214(1.9)
    dut.sphere_cz.value = float_to_q214(1.9)
    dut.sphere_r2.value = float_to_q214(0.01)
    
    dut.start_i.value = 1
    await RisingEdge(dut.clk)
    dut.start_i.value = 0
    
    # Wait for pipeline (3 stages)
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    
    dut._log.info(f"Test 2: intersect_o={dut.intersect_o.value}")
    assert dut.intersect_o.value == 0, "Sphere far from AABB should not intersect"

    # Test case 3: Sphere touching AABB
    # Sphere center (1.05, 0.5, 0.5), r=0.1 (r^2 = 0.01)
    # Distance to closest point (1.0, 0.5, 0.5) is 0.05. 0.05^2 = 0.0025 < 0.01 -> Intersect.
    dut.sphere_cx.value = float_to_q214(1.05)
    dut.sphere_cy.value = float_to_q214(0.5)
    dut.sphere_cz.value = float_to_q214(0.5)
    dut.sphere_r2.value = float_to_q214(0.01)
    
    dut.start_i.value = 1
    await RisingEdge(dut.clk)
    dut.start_i.value = 0
    
    # Wait for pipeline (3 stages)
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    
    dut._log.info(f"Test 3: intersect_o={dut.intersect_o.value}")
    assert dut.intersect_o.value == 1, "Sphere touching AABB should intersect"

@cocotb.test()
async def test_intersection_unit_random(dut):
    """Randomized testing for intersection unit."""
    clock = Clock(dut.clk, 1, units="ns")
    cocotb.start_soon(clock.start())
    
    dut.rst_n.value = 0
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

    pass_count = 0
    for i in range(100):
        # Generate random AABB
        x1, x2 = sorted([random.uniform(-1.5, 1.5) for _ in range(2)])
        y1, y2 = sorted([random.uniform(-1.5, 1.5) for _ in range(2)])
        z1, z2 = sorted([random.uniform(-1.5, 1.5) for _ in range(2)])
        
        dut.aabb_i.value = pack_aabb(x1, x2, y1, y2, z1, z2)
        
        # Generate random sphere
        cx = random.uniform(-1.8, 1.8)
        cy = random.uniform(-1.8, 1.8)
        cz = random.uniform(-1.8, 1.8)
        r = random.uniform(0.01, 0.2)
        r2 = r*r
        
        dut.sphere_cx.value = float_to_q214(cx)
        dut.sphere_cy.value = float_to_q214(cy)
        dut.sphere_cz.value = float_to_q214(cz)
        dut.sphere_r2.value = float_to_q214(r2)
        
        dut.start_i.value = 1
        await RisingEdge(dut.clk)
        dut.start_i.value = 0
        
        # Wait for pipeline (3 stages)
        await RisingEdge(dut.clk)
        await RisingEdge(dut.clk)
        await RisingEdge(dut.clk)
        
        # Calculate expected result in Python (floating point)
        px = max(x1, min(cx, x2))
        py = max(y1, min(cy, y2))
        pz = max(z1, min(cz, z2))
        
        dist_sq = (px - cx)**2 + (py - cy)**2 + (pz - cz)**2
        expected = 1 if dist_sq < r2 else 0
        
        if dut.intersect_o.value == expected:
            pass_count += 1
        else:
            # Check for near-boundary cases where fixed-point might differ from float
            if abs(dist_sq - r2) < 0.001:
                pass_count += 1 # Accept small precision errors
            else:
                dut._log.error(f"Mismatch at iteration {i}:")
                dut._log.error(f"  Sphere: ({cx}, {cy}, {cz}) r2={r2}")
                dut._log.error(f"  AABB: ({x1}, {y1}, {z1}) to ({x2}, {y2}, {z2})")
                dut._log.error(f"  DistSq={dist_sq}, Expected={expected}, Got={dut.intersect_o.value}")
                assert False, f"Intersection result mismatch at iter {i}"
    
    dut._log.info(f"Random test passed: {pass_count}/100 cases matched.")
