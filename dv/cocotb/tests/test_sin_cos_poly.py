import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import math

def float_to_q313(val):
    """Convert float to Q3.13 signed fixed point"""
    int_val = int(round(val * (1 << 13)))
    if int_val >= (1 << 15): int_val = (1 << 15) - 1
    if int_val < -(1 << 15): int_val = -(1 << 15)
    return int_val & 0xFFFF

def q214_to_float(val):
    """Convert Q2.14 signed fixed point to float"""
    # handle 16-bit signed
    if val & 0x8000:
        val = val - 0x10000
    return val / (1 << 14)

@cocotb.test()
async def test_sin_cos_poly_sweep(dut):
    """Sweep input angles and compare with math.sin/math.cos"""
    
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    
    dut.rst_n.value = 0
    await Timer(20, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    # Latency is 5 cycles
    latency = 5
    
    # Inputs and expected results queue
    inputs = []
    
    # Sweep from -pi to pi with step
    steps = 100
    for i in range(steps + 1):
        angle = -math.pi + (2 * math.pi * i / steps)
        inputs.append(angle)
        
    for i in range(len(inputs) + latency):
        if i < len(inputs):
            dut.theta_i.value = float_to_q313(inputs[i])
        
        await RisingEdge(dut.clk)
        
        # Check result after latency
        if i >= latency:
            ref_angle = inputs[i - latency]
            ref_sin = math.sin(ref_angle)
            ref_cos = math.cos(ref_angle)
            
            dut_sin = q214_to_float(int(dut.sin_o.value))
            dut_cos = q214_to_float(int(dut.cos_o.value))
            
            err_sin = abs(dut_sin - ref_sin)
            err_cos = abs(dut_cos - ref_cos)
            
            # Tolerance: Q2.14 LSB is 1/16384 ~= 0.00006
            # Polynomial approximation error target: < 0.003
            tolerance = 0.003 
            
            dut._log.debug(f"Angle: {ref_angle:6.3f} | Sin: {dut_sin:7.4f} (ref {ref_sin:7.4f}, err {err_sin:7.4f}) | Cos: {dut_cos:7.4f} (ref {ref_cos:7.4f}, err {err_cos:7.4f})")
            
            assert err_sin < tolerance, f"Sin error too high at {ref_angle}: got {dut_sin}, exp {ref_sin}, err {err_sin}"
            assert err_cos < tolerance, f"Cos error too high at {ref_angle}: got {dut_cos}, exp {ref_cos}, err {err_cos}"

    dut._log.info("Sin/Cos Polynomial Sweep Test Passed!")
