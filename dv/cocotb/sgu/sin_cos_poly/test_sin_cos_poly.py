import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import math
import sys
import os

# Add common directory to path
sys.path.append(
    os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "common"))
)
from utils import float_to_q3_13, q2_14_to_float


@cocotb.test()
async def test_sin_cos_poly_sweep(dut):
    """Sweep input angles and compare with math.sin/math.cos"""

    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    # Initialize DUT inputs
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1
    dut.valid_i.value = 0
    dut.ready_i.value = 1
    dut.theta_i.value = 0

    # Reset
    dut.rst_n.value = 0
    dut.soft_rst_n_i.value = 0
    await Timer(20, units="ns")
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1
    await RisingEdge(dut.clk)

    # Latency is 5 cycles
    latency = 5

    # Inputs and expected results queue
    inputs = []

    # Sweep from -pi to pi with step
    # 2*pi approx 6.28.
    # Q3.13 max is ~4.0. Range is [-4, 4].
    # So we cover full circle.

    steps = 200
    for i in range(steps + 1):
        angle = -math.pi + (2 * math.pi * i / steps)
        inputs.append(angle)

    for i in range(len(inputs) + latency + 5):
        if i < len(inputs):
            dut.valid_i.value = 1
            dut.theta_i.value = float_to_q3_13(inputs[i])
        else:
            dut.valid_i.value = 0

        await RisingEdge(dut.clk)

        # Check result after latency
        if i >= latency and i < len(inputs) + latency:
            ref_angle = inputs[i - latency]
            ref_sin = math.sin(ref_angle)
            ref_cos = math.cos(ref_angle)

            dut_sin = q2_14_to_float(int(dut.sin_o.value))
            dut_cos = q2_14_to_float(int(dut.cos_o.value))

            err_sin = abs(dut_sin - ref_sin)
            err_cos = abs(dut_cos - ref_cos)

            # Tolerance: Q2.14 LSB is 1/16384 ~= 0.00006
            # Polynomial approximation error target: < 0.003
            tolerance = 0.003

            if i % 20 == 0:
                dut._log.info(
                    f"Angle: {ref_angle:6.3f} | Sin: {dut_sin:7.4f} (ref {ref_sin:7.4f}, err {err_sin:7.4f}) | Cos: {dut_cos:7.4f} (ref {ref_cos:7.4f}, err {err_cos:7.4f})"
                )

            assert err_sin < tolerance, (
                f"Sin error too high at {ref_angle}: got {dut_sin}, exp {ref_sin}, err {err_sin}"
            )
            assert err_cos < tolerance, (
                f"Cos error too high at {ref_angle}: got {dut_cos}, exp {ref_cos}, err {err_cos}"
            )

    dut._log.info("Sin/Cos Polynomial Sweep Test Passed!")
