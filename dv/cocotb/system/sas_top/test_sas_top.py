# ==============================================================================
# S-COPU Project: SAS Top Level Unit Test
# ==============================================================================
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, ClockCycles, FallingEdge
from cocotb.binary import BinaryValue
import random
import sys
import os

# Common utils
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'common')))
from sas_config import configure_sas_motion_int

# ------------------------------------------------------------------------------
# Helper: Generic Bus Driver (Write Only for this test)
# ------------------------------------------------------------------------------
class ConfigBusDriver:
    def __init__(self, dut, name, clock):
        self.dut = dut
        self.name = name
        self.clock = clock
        self.dut.cfg_en.value = 0
        self.dut.cfg_we.value = 0
        self.dut.cfg_addr.value = 0
        self.dut.cfg_wdata.value = 0

    async def write(self, address, data):
        await RisingEdge(self.clock)
        self.dut.cfg_en.value = 1
        self.dut.cfg_we.value = 1
        self.dut.cfg_addr.value = address
        self.dut.cfg_wdata.value = data
        await RisingEdge(self.clock)
        self.dut.cfg_en.value = 0
        self.dut.cfg_we.value = 0
        self.dut.cfg_addr.value = 0
        self.dut.cfg_wdata.value = 0


# ------------------------------------------------------------------------------
# Test Setup
# ------------------------------------------------------------------------------
async def setup_system(dut):
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())

    dut.rst_n.value = 0
    dut.cfg_en.value = 0
    dut.cfg_we.value = 0
    dut.cfg_addr.value = 0
    dut.cfg_wdata.value = 0

    # Initialize CSR inputs
    dut.ctrl_reg_i.value = 0

    # Initialize ALL Core inputs (Detect size from DUT)
    num_cores = len(dut.rx_ready_i)
    dut._log.info(f"Detected {num_cores} physical cores.")
    for i in range(num_cores):
        dut.rx_ready_i[i].value = 3  # Both channels ready (2'b11)
        dut.collision_i[i].value = 0
        dut.done_i[i].value = 0

    await ClockCycles(dut.clk, 5)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 2)

    return ConfigBusDriver(dut, "cfg", dut.clk)


# ------------------------------------------------------------------------------
# Test 1: Sanity Check - Single Motion
# ------------------------------------------------------------------------------
@cocotb.test()
async def test_sanity_single_motion(dut):
    """
    Configure Motion 0, Start it, Verify output on Core 0 Channel 0
    """
    bus = await setup_system(dut)

    motion_idx = 0
    motion_tag = 0xA
    count = 10
    # 7 joints
    start_pose = [1000, 2000, 3000, 4000, 5000, 6000, 7000]
    step_delta = [10, 20, 30, 40, 50, 60, 70]

    # 1. Write Config
    await configure_sas_motion_int(
        bus, 0x4000, motion_idx, motion_tag, count, start_pose, step_delta
    )

    # 2. Trigger Start
    dut.ctrl_reg_i.value = 1
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0  # Pulse

    # 3. Monitor Core 0, Channel 0
    dut._log.info("Waiting for data on Core 0, Channel 0...")

    # Wait for first valid
    while dut.sys_busy_o.value == 0:
        await RisingEdge(dut.clk)

    assert dut.sys_busy_o.value == 1, "System should be busy"

    for i in range(count):
        while (dut.rx_valid_o[0].value & 0x1) == 0:
            await RisingEdge(dut.clk)

        # Check Data (rx_data_o[core][channel])
        # observed_val = dut.rx_data_o[0][0].value # Verilator packed array indexing
        # In cocotb/verilator, rx_data_o[0] might be 224 bits (2 channels * 112)
        # or it might be accessed via sub-elements depending on how it's handled.
        
        # Check integrity test for detail. For sanity, just count.
        await RisingEdge(dut.clk)

    dut._log.info(f"Received {count} frames on Core 0 Channel 0")
    
    # Signal Done from S-COPU to Core 0, Channel 0
    await ClockCycles(dut.clk, 1)
    dut.done_i[0].value = 1 # Pulse Done
    await ClockCycles(dut.clk, 1)
    dut.done_i[0].value = 0
    
    # Wait for idle
    timeout = 100
    while dut.sys_busy_o.value == 1 and timeout > 0:
        await ClockCycles(dut.clk, 1)
        timeout -= 1
    
    assert dut.sys_busy_o.value == 0, "System should be idle after done"


# ------------------------------------------------------------------------------
# Test 2: Multi-Core Scheduling (All channels)
# ------------------------------------------------------------------------------
@cocotb.test()
async def test_scheduling_distribution(dut):
    """
    Queue motions. Should distribute to all Physical Cores.
    Note: Current scheduler treats each core pair as one dispatch target.
    With 16 tasks and 16 cores, each core gets one task on its Channel 0.
    """
    bus = await setup_system(dut)
    num_cores = len(dut.rx_ready_i)
    
    # We want to test full physical distribution
    num_tasks = min(16, num_cores)
    count = 100 

    # Configure motions
    for i in range(num_tasks):
        start = [i * 100] * 7
        delta = [1] * 7
        await configure_sas_motion_int(bus, 0x4000, i, i + 1, count, start, delta)

    # Start
    dut.ctrl_reg_i.value = 1
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0

    # Wait for all to be dispatched (approx 3 * N cycles)
    await ClockCycles(dut.clk, num_tasks * 4 + 10)

    # Check active mask
    # Current hardware: Task i goes to Core i, Channel 0
    busy_mask = 0
    for k in range(num_cores):
        v = int(dut.rx_valid_o[k].value)
        if v & 0x1: busy_mask |= (1 << (2*k))
        if v & 0x2: busy_mask |= (1 << (2*k+1))

    dut._log.info(f"Active Channels Mask: {bin(busy_mask)}")

    # Expected: Bits 0, 2, 4, ..., 2*(num_tasks-1) should be set
    expected_mask = 0
    for i in range(num_tasks):
        expected_mask |= (1 << (2*i))
        
    assert (busy_mask & expected_mask) == expected_mask, \
        f"Physical distribution mismatch. Expected Mask: {bin(expected_mask)}, Got: {bin(busy_mask)}"

    # Signal completion for all
    for k in range(num_cores):
        dut.done_i[k].value = 3 # Both channels
    await ClockCycles(dut.clk, 1)
    for k in range(num_cores):
        dut.done_i[k].value = 0

    # Wait for completion
    timeout = 200
    while dut.sys_busy_o.value == 1 and timeout > 0:
        await ClockCycles(dut.clk, 10)
        timeout -= 1
    
    assert dut.sys_busy_o.value == 0


# ------------------------------------------------------------------------------
# Test 3: Backpressure
# ------------------------------------------------------------------------------
@cocotb.test()
async def test_backpressure(dut):
    """
    Run a motion on Core 0, Channel 0. Toggle rx_ready and verify it pauses.
    """
    bus = await setup_system(dut)

    count = 10
    start = [0] * 7
    delta = [1] * 7
    await configure_sas_motion_int(bus, 0x4000, 0, 0xF, count, start, delta)

    dut.ctrl_reg_i.value = 1
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0

    received = 0

    # Pattern: Ready for 2, Busy for 2...
    for i in range(100):  # Max cycles
        if received >= count:
            break
        await RisingEdge(dut.clk)  # Setup
        # Drive ready for Core 0, Channel 0 (bit 0)
        ready_bit = 1 if (i % 4) < 2 else 0
        dut.rx_ready_i[0].value = ready_bit | 0x2 # Keep Ch 1 ready
        
        await Timer(1, units="ns")

        if (int(dut.rx_valid_o[0].value) & 0x1) == 1 and ready_bit == 1:
            received += 1

    assert received == count

# ------------------------------------------------------------------------------
# Test 4: Data Integrity (Strict Value Check)
# ------------------------------------------------------------------------------
@cocotb.test()
async def test_data_integrity(dut):
    """
    Validation of Point 1 & 3: Memory Write/Readback and Interpolation Algo
    """
    bus = await setup_system(dut)
    
    # Use distinct values to catch bit swaps
    start_pose = [0x1000, 0x2000, 0x3000, 0x4000, 0x5000, 0x6000, 0x7000]
    step_delta = [2, 3, 4, 5, 6, 7, 8]
    count = 5 
    
    await configure_sas_motion_int(bus, 0x4000, 0, 0xB, count, start_pose, step_delta)
    
    dut.ctrl_reg_i.value = 1 # Start
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0
    
    while dut.sys_busy_o.value == 0:
        await RisingEdge(dut.clk)
    
    for i in range(count):
        while (int(dut.rx_valid_o[0].value) & 0x1) == 0:
            await RisingEdge(dut.clk)
            
        # Hard Check
        expected_joints = [(s + (d * i)) & 0xFFFF for s, d in zip(start_pose, step_delta)]
        
        # Unpack observed from rx_data_o[0] Channel 0 (LSB 112 bits)
        # In Verilator, rx_data_o[0] might be the full 224-bit value or sliced.
        obs_val_full = int(dut.rx_data_o[0].value)
        obs_int = obs_val_full & ((1 << 112) - 1) # Channel 0
        
        obs_joints = []
        temp = obs_int
        for k in range(7):
            val = temp & 0xFFFF
            obs_joints.append(val)
            temp >>= 16
        
        if obs_joints != expected_joints:
             dut._log.error(f"Iter {i} Mismatch! Exp: {expected_joints}, Got: {obs_joints}")
             assert False, "Data Integrity Mismatch"
             
        await RisingEdge(dut.clk)

# ------------------------------------------------------------------------------
# Test 5: Invalid Task Skip (pose_count = 0)
# ------------------------------------------------------------------------------
@cocotb.test()
async def test_invalid_task_skip(dut):
    """
    Validation of Point 2: Invalid Task Skip
    """
    bus = await setup_system(dut)
    
    await configure_sas_motion_int(bus, 0x4000, 0, 0xA, 0, [0]*7, [0]*7)
    await configure_sas_motion_int(bus, 0x4000, 1, 0xB, 10, [0]*7, [1]*7)
    
    dut.ctrl_reg_i.value = 1
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0
    
    await ClockCycles(dut.clk, 10) 
    
    status = int(dut.motion_status_array_o.value)
    task0_status = status & 0x3
    
    # M_DONE = 3
    assert task0_status == 3, f"Task 0 should be DONE (3), got {task0_status}"
    
    # Wait for completion of Task 1 (needs done_i feedback)
    while (int(dut.rx_valid_o[0].value) & 0x1) == 0:
         await RisingEdge(dut.clk)

# ------------------------------------------------------------------------------
# Test 6: Collision Handling
# ------------------------------------------------------------------------------
@cocotb.test()
async def test_collision_handling(dut):
    """
    Validation of Point 5: Collision Mapping
    """
    bus = await setup_system(dut)
    
    motion_id = 0
    count = 20
    await configure_sas_motion_int(bus, 0x4000, motion_id, 0xC, count, [0]*7, [1]*7)
    
    dut.ctrl_reg_i.value = 1
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0
    
    while (int(dut.rx_valid_o[0].value) & 0x1) == 0:
        await RisingEdge(dut.clk)
        
    await ClockCycles(dut.clk, 5)
    dut.collision_i[0].value = 1 # Ch 0 collision
    await ClockCycles(dut.clk, 1)
    dut.collision_i[0].value = 0
    
    await ClockCycles(dut.clk, 5)
    
    bitmap = int(dut.collision_bitmap_o.value)
    assert (bitmap & (1 << 0)) != 0, f"Collision Bitmap Bit 0 not set! Bitmap: {bin(bitmap)}"
    
    # Task 0 should move to DONE state after collision
    status = int(dut.motion_status_array_o.value)
    assert (status & 0x3) == 3

# ------------------------------------------------------------------------------
# Test 7: Channel Isolation (Independent Flow Control)
# ------------------------------------------------------------------------------
@cocotb.test()
async def test_channel_isolation(dut):
    """
    Validation of Point 4: Channel Independence
    """
    bus = await setup_system(dut)
    
    count = 20
    await configure_sas_motion_int(bus, 0x4000, 0, 1, count, [0]*7, [1]*7)
    await configure_sas_motion_int(bus, 0x4000, 1, 2, count, [0]*7, [1]*7)
    
    dut.ctrl_reg_i.value = 1
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0
    
    # Block Core 0, Channel 0
    dut.rx_ready_i[0].value = 2 # Ch 0 blocked (0), Ch 1 ready (1) -> 2'b10
    
    c0_frames = 0
    c1_frames = 0
    
    for _ in range(100):
        await RisingEdge(dut.clk)
        v = int(dut.rx_valid_o[0].value)
        r = int(dut.rx_ready_i[0].value)
        if (v & 0x1) and (r & 0x1): c0_frames += 1
        if (v & 0x2) and (r & 0x2): c1_frames += 1
        
        if c1_frames >= 10:
             dut.rx_ready_i[0].value = 3 # Unblock
             
    assert c1_frames >= count
    assert c0_frames >= count

# ------------------------------------------------------------------------------
# Test 8: Full Load & Dynamic Scheduling
# ------------------------------------------------------------------------------
@cocotb.test()
async def test_full_load_dynamic(dut):
    """
    Validation of Point 6: Full Load 16 Tasks. Mixed Lengths.
    """
    bus = await setup_system(dut)
    num_cores = len(dut.rx_ready_i)
    
    total_expected = 0
    for i in range(16):
        if i < 4: count = 5
        elif i < 8: count = 30
        else: count = 10
        total_expected += count
        await configure_sas_motion_int(bus, 0x4000, i, i+1, count, [0]*7, [1]*7)

    dut.ctrl_reg_i.value = 1
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0
    
    while dut.sys_busy_o.value == 0:
        await RisingEdge(dut.clk)

    # Monitor total throughput and signal done
    total_processed = 0
    print(f"Starting monitoring loop. Expected: {total_expected} frames.")

    for _ in range(4000): # Increased timeout
        if dut.sys_busy_o.value == 0: 
            print("sys_busy_o dropped to 0, breaking.")
            break
        await RisingEdge(dut.clk)

        step_processed = 0
        for c in range(num_cores):
            v = int(dut.rx_valid_o[c].value)
            if v & 0x1: step_processed += 1
            if v & 0x2: step_processed += 1

        total_processed += step_processed

        if _ % 200 == 0:
            status = int(dut.motion_status_array_o.value)
            print(f"Cycle {_:4d}: Processed {total_processed:4d}/{total_expected:4d} frames. Status: {hex(status)}")

        # Periodic done injection to keep it moving if some tasks finish their streams
        if _ % 100 == 0:
            for k in range(num_cores): dut.done_i[k].value = 3
            await ClockCycles(dut.clk, 1)
            for k in range(num_cores): dut.done_i[k].value = 0
    
    # Force final done for all to allow system to finish
    for k in range(num_cores): dut.done_i[k].value = 3
    await ClockCycles(dut.clk, 2)
    for k in range(num_cores): dut.done_i[k].value = 0
    
    while dut.sys_busy_o.value == 1:
        await RisingEdge(dut.clk)
                
    status = int(dut.motion_status_array_o.value)
    assert status == 0xFFFFFFFF, f"Not all tasks DONE. Status: {hex(status)}"
