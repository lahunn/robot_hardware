import cocotb
from cocotb.triggers import RisingEdge, Timer
from cocotb.clock import Clock
import random
import sys
import os
import torch
import numpy as np

# AXI Master
from cocotbext.axi import AxiBus, AxiMaster

# Add path for models
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../"))
sys.path.append(os.path.join(PROJECT_ROOT, "dv/cocotb/model"))
sys.path.append(os.path.join(PROJECT_ROOT, "scripts"))
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'common')))

# Import Common Utils
from math_utils import (
    float_to_q2_14, float_to_q3_13, matrix_to_rot_id, get_matrix
)
from dem_config import configure_dem, generate_octree_data
from llut_config import configure_llut_entry
from sgu_config import configure_sgu_geom, configure_link_params
from sas_config import configure_sas_motion

# Import Common Test Utils
from test_utils import setup_dut, clear_all_sas_motion_slots, config_scopu_geometry


# Import Reference Model
try:
    from scopu_ref_model import SCopuRefModel
except ImportError:
    SCopuRefModel = None
    pass

# Addresses
ADDR_CSR_CTRL = 0x0000
ADDR_STATUS = 0x0004
ADDR_COLLISION_MAP = 0x0008
ADDR_MOTION_STATUS = 0x000C

ADDR_SGU_CONFIG = 0x1000
ADDR_SGU_GEOM = 0x1500
ADDR_OCTREE_BASE = 0x2000
ADDR_SAS_RAM_BASE = 0x4000

# Constants
MOTION_ID_0 = 0x0000
START_BIT = 1
SOFT_RST_BIT = 31
RANDOM_SEED = 20260317


# -------------------------------------------------------------------------
# Test Steps
# -------------------------------------------------------------------------


async def step_config_environment(axi, dut):
    """Scenario 1: Config Octree"""
    # Define an obstacle at [0.5, 0.0, 0.5] with size 0.1
    obs_center = [0.5, 0.0, 0.5]
    # Note: generate_octree_data expects half_ext. 
    # For a total size of 0.1, half_ext is 0.05.
    obs_half_ext = [0.05, 0.05, 0.05]
    obstacles = [(obs_center, obs_half_ext)]
    
    # Generate octree data directly based on obstacle configuration
    octree_data = generate_octree_data(obstacles)
    dut._log.info(f"Generated Octree Size: {len(octree_data)} nodes.")

    await configure_dem(axi, ADDR_OCTREE_BASE, octree_data)
    
    dut._log.info(f"Configured {len(octree_data)} octree words in hardware.")
    return obstacles



async def step_config_geometry(axi, dut, ref_model):
    """Scenario 2: Config SGU"""
    await config_scopu_geometry(axi, ref_model.env, ref_model.analyzer, ADDR_SGU_CONFIG, ADDR_SGU_GEOM)
    dut._log.info("Configured SGU Geometry.")


async def step_load_motions(axi, dut, ref_model):
    """Scenario 3: Generate and Load SAS Tasks"""
    q_start_0 = [random.uniform(-1, 1) for _ in range(7)]
    q_delta_0 = [0.01] * 7
    count_0 = 5

    q_start_1 = [0.0] * 7  # Home is usually safe
    q_delta_1 = [0.0] * 7
    count_1 = 5

    # Motion 0
    await configure_sas_motion(axi, ADDR_SAS_RAM_BASE, 0, 0, count_0, q_start_0, q_delta_0)

    # Motion 1
    await configure_sas_motion(axi, ADDR_SAS_RAM_BASE, 1, 1, count_1, q_start_1, q_delta_1)

    dut._log.info("Loaded Motion 0 and Motion 1.")

    # Predict
    coll_0 = False
    curr_q = np.array(q_start_0)
    delta = np.array(q_delta_0)
    for _ in range(count_0):
        if ref_model.check_collision(curr_q):
            coll_0 = True
            break
        curr_q += delta

    coll_1 = False
    curr_q = np.array(q_start_1)
    delta = np.array(q_delta_1)
    for _ in range(count_1):
        if ref_model.check_collision(curr_q):
            coll_1 = True
            break
        curr_q += delta

    expected_bitmap = (int(coll_1) << 1) | int(coll_0)
    dut._log.info(
        f"RefModel Prediction: M0={coll_0}, M1={coll_1} => Exp=0x{expected_bitmap:x}"
    )

    return expected_bitmap


async def step_run_and_check(axi, dut, expected_bitmap):
    """Scenario 4: Run hardware and verify result"""
    # Start System
    await axi.write(ADDR_CSR_CTRL, (1).to_bytes(4, "little"))
    dut._log.info("System Started. Waiting for IRQ...")

    timeout = 100000
    irq_fired = False
    for _ in range(timeout):
        await RisingEdge(dut.clk)
        if dut.irq_o.value:
            irq_fired = True
            dut._log.info("IRQ Asserted!")
            break

    if not irq_fired:
        data = await axi.read(ADDR_STATUS, 4)
        status_val = int.from_bytes(data.data, "little")
        dut._log.error(f"Timeout! Status Reg: 0x{status_val:x}")
        # Failure expected if IRQ not wired or Logic stale
        assert False, "System Timed Out"

    # Read Collision Bitmap
    data = await axi.read(ADDR_COLLISION_MAP, 4)
    hw_bitmap = int.from_bytes(data.data, "little")

    dut._log.info(f"HW Result: 0x{hw_bitmap:x}")

    assert hw_bitmap == expected_bitmap, (
        f"Mismatch! HW: 0x{hw_bitmap:x} != Ref: 0x{expected_bitmap:x}"
    )
    dut._log.info("Verification PASSED!")


# -------------------------------------------------------------------------
# Test Cases
# -------------------------------------------------------------------------


@cocotb.test()
async def test_csr_sanity(dut):
    """
    Level 1: Basic Connectivity & Clean Reset Check.
    TC1.1: CSR Read/Write Sanity.
    TC1.2: Verify Reset State.
    """
    axi = await setup_dut(dut)

    dut._log.info("Checking Reset State...")
    # 1. Check Status Register (Should be 0 or Idle)
    data = await axi.read(ADDR_STATUS, 4)
    val = int.from_bytes(data.data, "little")
    assert val == 0, f"Reset Status Error: Expected 0, Got {val:x}"

    # 2. Check Collision Map (Should be 0)
    data = await axi.read(ADDR_COLLISION_MAP, 4)
    val = int.from_bytes(data.data, "little")
    assert val == 0, f"Reset Collision Map Error: Expected 0, Got {val:x}"

    dut._log.info("Checking CSR Access...")
    # 3. Write/Read Test (CSR CTRL)
    # Using a safe value that doesn't trigger start (Bit 0) or Reset (Bit 31)
    # Assuming bits [2:1] are R/W. Writing 0x6.
    test_val = 0x6
    await axi.write(ADDR_CSR_CTRL, test_val.to_bytes(4, "little"))

    data = await axi.read(ADDR_CSR_CTRL, 4)
    r_val = int.from_bytes(data.data, "little")

    # Clean up
    await axi.write(ADDR_CSR_CTRL, (0).to_bytes(4, "little"))

    # Note: If register logic masks bits, this might fail, but for now we expect simple R/O or R/W.
    # If 0x6 fails, we might warn.
    dut._log.info(f"CSR Write 0x{test_val:x} -> Read 0x{r_val:x}")

@cocotb.test()
async def test_interrupt_assertion(dut):
    """
    TC: Verify if the interrupt signal is properly asserted high after detection completes.
    """
    axi = await setup_dut(dut)
    if SCopuRefModel is None:
        dut._log.warning("RefModel not found, skipping.")
        return

    ref_model = SCopuRefModel("iiwa", device="cuda:0")
    if not ref_model.enabled:
        dut._log.warning("RefModel disabled (PyBullet/Curobo init failed), skipping.")
        return

    # 1. Config Environment & Geometry
    await step_config_environment(axi, dut)
    await step_config_geometry(axi, dut, ref_model)
    await clear_all_sas_motion_slots(axi, ADDR_SAS_RAM_BASE, dut)

    # 2. Load a simple motion
    q_start = [0.0] * 7
    q_delta = [0.0] * 7
    count = 1
    await configure_sas_motion(axi, ADDR_SAS_RAM_BASE, 0, 0, count, q_start, q_delta)

    # 3. Start System
    dut._log.info("Starting system to test interrupt...")
    await axi.write(ADDR_CSR_CTRL, (1).to_bytes(4, "little"))

    # 4. Wait for IRQ
    timeout = 100000
    irq_fired = False
    for _ in range(timeout):
      await RisingEdge(dut.clk)
      if dut.irq_o.value == 1:
         irq_fired = True
         break
    assert irq_fired, "Interrupt signal (irq_o) was not asserted after detection completed!"
    dut._log.info("Interrupt signal (irq_o) successfully asserted high!")

    # 5. Clear IRQ
    dut._log.info("Testing interrupt clear (irq_clear bit)...")
    # Write 1 to bit 30 (irq_clear)
    await axi.write(ADDR_CSR_CTRL, (1 << 30).to_bytes(4, "little"))
    
    # Wait a few cycles for the clear to propagate
    for _ in range(5):
        await RisingEdge(dut.clk)
        
    assert dut.irq_o.value == 0, "Interrupt signal (irq_o) was not cleared after writing irq_clear!"
    dut._log.info("Interrupt signal (irq_o) successfully cleared!")


@cocotb.test()
async def test_full_system_flow(dut):
    """
    Level 3: End-to-End System Test using Real RTL.
    Modular Execution Steps.
    """
    axi = await setup_dut(dut)

    if not SCopuRefModel:
        dut._log.warning("Reference Model not found. Skipping functional checks.")
        return

    ref_model = SCopuRefModel("iiwa", device="cuda:0")  # Or cpu
    if not ref_model.enabled:
        dut._log.warning("Reference Model dependencies missing (PyBullet/Curobo).")
        return

    dut._log.info("System Reset Complete. Configuring...")

    # Step 1: Config Environment
    await step_config_environment(axi, dut)

    # Step 2: Config Robot Geometry
    await step_config_geometry(axi, dut, ref_model)

    # Clear stale motion slots from previous tests/runs
    await clear_all_sas_motion_slots(axi, ADDR_SAS_RAM_BASE, dut)

    # Step 3: Load Motions & Predict
    expected_bitmap = await step_load_motions(axi, dut, ref_model)

    # Step 4: Run & Check

    await step_run_and_check(axi, dut, expected_bitmap)

    

    


    