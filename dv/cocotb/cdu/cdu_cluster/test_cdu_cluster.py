import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import os
import sys

# Add path for common utils
sys.path.append(
    os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "common"))
)

from dem_config import configure_dem_via_port, generate_octree_data


def float_to_q214(val):
    scaled = int(round(val * (1 << 14)))
    if scaled > 32767:
        scaled = 32767
    if scaled < -32768:
        scaled = -32768
    return scaled & 0xFFFF


def pack_cdu_task(cx, cy, cz, r2):
    """
    Layout from scopu_pkg.sv:
    typedef struct packed {
      fp16_q214_t              cx;
      fp16_q214_t              cy;
      fp16_q214_t              cz;
      fp16_q214_t              radius_sq; // 0 indicates INVALID (Bubble)
    } cdu_task_t;
    Total: 64 bits.
    """
    res = 0
    res |= (float_to_q214(cx)) << 48
    res |= (float_to_q214(cy)) << 32
    res |= (float_to_q214(cz)) << 16
    res |= (float_to_q214(r2)) << 0
    return res


def unpack_cdu_result(val):
    """
    Layout from scopu_pkg.sv:
    typedef struct packed {
      logic                    collision;
      fp16_q214_t              cx;
      fp16_q214_t              cy;
      fp16_q214_t              cz;
    } cdu_result_t;
    Total: 1 + 16 + 16 + 16 = 49 bits.
    """
    collision = (val >> 48) & 1
    # Note: cx, cy, cz are not verified here but can be extracted if needed
    return collision


@cocotb.test()
async def test_cdu_cluster_direct(dut):
    """Test CDU Cluster Top Level directly (No Collector)."""

    clock = Clock(dut.clk, 1, units="ns")
    cocotb.start_soon(clock.start())

    # Detect parameters
    num_cdus = len(dut.cdu_valid_i)
    task_width = 64 # cdu_task_t
    result_width = 49 # cdu_result_t

    # 1. Reset
    dut.rst_n.value = 0
    dut.soft_rst_n_i.value = 0
    dut.cdu_valid_i.value = 0
    dut.cdu_task_i.value = 0
    dut.result_ready_i.value = 0
    dut.cfg_we_i.value = 0
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1
    await RisingEdge(dut.clk)

    # 2. Config Phase
    dut._log.info("Generating Octree Map...")
    
    # Detect DEM configuration from hardware signals
    dem_large = (len(dut.cfg_addr_i) == 10)
    dut._log.info(f"Detected dem_large = {dem_large} (ADDR_W={len(dut.cfg_addr_i)})")

    # Define explicit obstacles
    example_obstacles = [
        ((0.4, 0.4, -0.4), (0.1, 0.1, 0.1)),       # For Core 0 collision
        ((-0.45, -0.45, 0.45), (0.1, 0.1, 0.1))    # For Core 2 collision
    ]
    
    octree_hex_strings = generate_octree_data(example_obstacles, dem_large=dem_large)
    octree_data = [int(x, 16) for x in octree_hex_strings]
    
    await configure_dem_via_port(dut, dut.clk, octree_data)

    # 3. Dispatch Tasks
    # We assign tasks to the first 4 cores
    tasks = [
        (0.4, 0.4, -0.4, 0.0025),  # Coll 1
        (0.0, 0.0, 0.0, 0.0025),   # Safe
        (-0.45, -0.45, 0.45, 0.0025),  # Coll 2
        (0.8, 0.8, 0.8, 0.0025),   # Safe
    ]

    full_payload = 0
    valid_mask = 0
    for i, t in enumerate(tasks):
        if i < num_cdus:
            payload = pack_cdu_task(t[0], t[1], t[2], t[3])
            full_payload |= (payload << (i * task_width))
            valid_mask |= (1 << i)

    dut.cdu_task_i.value = full_payload
    dut.cdu_valid_i.value = valid_mask
    dut.result_ready_i.value = (1 << num_cdus) - 1 # Always ready to accept results
    await RisingEdge(dut.clk)
    dut.cdu_valid_i.value = 0

    # 4. Monitor Results
    dut._log.info("Waiting for results...")

    results_received = [False] * len(tasks)
    final_collisions = [0] * len(tasks)

    timeout = 2000
    for _ in range(timeout):
        await RisingEdge(dut.clk)

        # Check result_valid_o
        v_mask = dut.result_valid_o.value.to_unsigned()
        if v_mask == 0:
            continue

        # Extract results
        res_data = dut.result_data_o.value.to_unsigned()

        for i in range(len(tasks)):
            if (v_mask >> i) & 1:
                if not results_received[i]:
                    core_val = (res_data >> (i * result_width)) & ((1 << result_width) - 1)
                    coll = unpack_cdu_result(core_val)

                    dut._log.info(
                        f"Received result from Core {i}: Coll={coll}"
                    )
                    results_received[i] = True
                    final_collisions[i] = coll

        if all(results_received):
            break

    assert all(results_received), "Timed out waiting for results"

    # 5. Verify Logic
    assert final_collisions[0] == 1, "Core 0 should collide"
    assert final_collisions[1] == 0, "Core 1 should be safe"
    assert final_collisions[2] == 1, "Core 2 should collide"
    assert final_collisions[3] == 0, "Core 3 should be safe"

    dut._log.info("Direct Cluster Verification Passed!")
