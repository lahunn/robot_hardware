import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
from cocotb.types import LogicArray
import os
import sys
import numpy as np

# Add path for common utils and project root
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", ".."))
sys.path.append(PROJECT_ROOT)
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "common")))

from dem_config import (
    configure_dem_via_port, 
    generate_octree_data
)
from test_cdu_cluster import (
    pack_cdu_task, 
    unpack_cdu_result, 
    bit_accurate_sphere_aabb, 
    get_occupied_node_aabbs
)

def slice_signed(val, high, low):
    """Slice a large integer and interpret as 16-bit signed."""
    mask = (1 << (high - low + 1)) - 1
    extracted = (val >> low) & mask
    if extracted >= 0x8000:
        return extracted - 0x10000
    return extracted

@cocotb.test()
async def test_repro_mismatch_batch38(dut):
    """Reproduce the mismatch with deep internal probing of ALU inputs."""
    from trace_generation_board.utils.problem import ProblemManager
    
    clock = Clock(dut.clk, 1, unit="ns")
    cocotb.start_soon(clock.start())
    
    # 1. Setup Environment
    prob_path = os.path.join(PROJECT_ROOT, "problems", "G1", "problems.pkl")
    pm = ProblemManager(prob_path)
    prob = pm.init_new_problem(0)
    obstacles = [((float(p[0]), float(p[1]), float(p[2])), (float(h[0]), float(h[1]), float(h[2]))) 
                for h, p in prob["obstacles"]]

    voxel_obstacles = get_occupied_node_aabbs(obstacles)
    target_task = (-0.03883106748005294, -0.31940333098373397, 0.055511370287798734, 0.0025)
    
    # Reset
    dut.rst_n.value = 0
    dut.soft_rst_n_i.value = 0
    await Timer(10, unit="ns")
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1
    await RisingEdge(dut.clk)

    # Build Octree
    octree_data = [int(x, 16) for x in generate_octree_data(obstacles)]
    await configure_dem_via_port(dut, dut.clk, octree_data)

    # 3. Deep Probe Monitor
    core2 = dut.gen_cdu_cores[2].i_core
    alu = core2.i_alu
    
    async def monitor_alu():
        while True:
            await RisingEdge(dut.clk)
            if int(alu.start_i.value):
                # Sample ALU inputs
                scx = alu.sphere_cx.value.to_signed()
                scy = alu.sphere_cy.value.to_signed()
                scz = alu.sphere_cz.value.to_signed()
                sr2 = alu.sphere_r2.value.to_signed()
                
                # Manual slicing for packed struct aabb_t (96 bits total)
                # Layout: {min_x[16], max_x[16], min_y[16], max_y[16], min_z[16], max_z[16]}
                aabb_val = alu.aabb_i.value.to_unsigned()
                min_x = slice_signed(aabb_val, 95, 80)
                max_x = slice_signed(aabb_val, 79, 64)
                min_y = slice_signed(aabb_val, 63, 48)
                max_y = slice_signed(aabb_val, 47, 32)
                min_z = slice_signed(aabb_val, 31, 16)
                max_z = slice_signed(aabb_val, 15, 0)
                
                dut._log.info(f"[ALU_INPUT] T={cocotb.utils.get_sim_time('ns')}ns")
                dut._log.info(f"  Sphere: ({scx}, {scy}, {scz}) R2={sr2}")
                dut._log.info(f"  AABB X: [{min_x}, {max_x}] Y: [{min_y}, {max_y}] Z: [{min_z}, {max_z}]")
                
            if int(alu.done_o.value):
                hit = int(alu.intersect_o.value)
                dut._log.info(f"[ALU_RESULT] T={cocotb.utils.get_sim_time('ns')}ns | Hit={hit}")

    cocotb.start_soon(monitor_alu())

    # 4. Dispatch
    num_cdus = len(dut.cdu_valid_i)
    task_width = len(dut.cdu_task_i) // num_cdus
    payload = pack_cdu_task(target_task[0], target_task[1], target_task[2], target_task[3], task_width)
    
    while not int(core2.task_ready_o.value):
        await RisingEdge(dut.clk)

    dut.cdu_task_i.value = (payload << (2 * task_width))
    dut.cdu_valid_i.value = (1 << 2)
    dut.result_ready_i.value = (1 << 2)
    await RisingEdge(dut.clk)
    dut.cdu_valid_i.value = 0

    # 5. Wait for finish
    for _ in range(5000):
        await RisingEdge(dut.clk)
        if (int(dut.result_valid_o.value) >> 2) & 1:
            break
            
    dut._log.info("Reproduction test finished.")
