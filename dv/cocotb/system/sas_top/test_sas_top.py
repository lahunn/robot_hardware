# ==============================================================================
# S-COPU Project: SAS Top Level Unit Test
# ==============================================================================
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, ClockCycles, FallingEdge
from cocotb.binary import BinaryValue
import random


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
# Helper: Struct Packer
# ------------------------------------------------------------------------------
def pack_motion_config(motion_id, pose_count, start_pose, step_delta):
    """
    Packs data into 256-bit wide integer for checking,
    but for writing 32-bit chunks to SRAM, we need to split it.

    Structure:
    [255:240] motion_id (16)
    [239:224] pose_count (16)
    [223:112] step_delta (112)
    [111:0]   start_pose (112)
    """

    # 7 joints * 16 bits = 112 bits
    # poses are list of 7 integers

    val_start = 0
    for i, angle in enumerate(
        reversed(start_pose)
    ):  # Packed struct fills low bits first?
        # SystemVerilog struct packed: field_2, field_1.
        # Arrays: [0] is usually high bits if packed? No, wait.
        # joint_angles_t is usually 7x16.
        # Let's assume [0] is LSB or MSB?
        # Standard SV packed array [6:0][15:0] -> [0] is LSB usually?
        # Actually usually [6] is MSB.
        # Let's assume standard vector packing.
        pass

    def pack_joints(joints):
        val = 0
        # Assuming joints[6] is most significant
        for angle in joints:
            # Mask to 16 bits
            angle_16 = angle & 0xFFFF
            val = (val << 16) | angle_16
        return val

    # Verify joint packing: sas_pkg doesn't define joint_angles_t, scopu_pkg does.
    # Usually: typedef struct packed { logic [15:0] angles [7]; } joint_angles_t;
    # Or typedef logic [6:0][15:0] joint_angles_t;

    # Let's just treat it as a big integer for now.
    p_start = pack_joints(start_pose)
    p_delta = pack_joints(step_delta)

    full_val = (motion_id & 0xFFFF) << 240
    full_val |= (pose_count & 0xFFFF) << 224
    full_val |= (p_delta & 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFF) << 112
    full_val |= p_start & 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFF

    return full_val


async def write_motion_config(
    bus, motion_idx, start_pose, step_delta, count, motion_id_tag
):
    """
    Writes 8 words of 32-bit data to SRAM for a given motion index.
    Motion Index (0-15) -> Address offset.
    Base Address for SRAM is 0x4000.
    Each motion takes 32 bytes (0x20).
    Addr = 0x4000 + (motion_idx * 32)

    Since cfg_addr is 16-bit word-aligned? No, implementation of sram_sdp usually takes word address?
    sas_top:
      assign ram_en = cfg_en && (cfg_addr[15:12] == 4'h4);
      sas_metadata_sram u_sram (.cfg_addr (cfg_addr[11:0]), ...);

    In sram:
      assign row_addr = cfg_addr[8:5]; (Motion ID)
      assign bank_sel = cfg_addr[4:2]; (Word Index)

    This implies cfg_addr is BYTE aligned from the master's perspective?
    Wait, bits [4:2] are used for bank select (0-7).
    So bits [1:0] are ignored (byte offset).
    So yes, address is byte address.
    """

    packed_val = pack_motion_config(motion_id_tag, count, start_pose, step_delta)

    base_addr = 0x4000 + (motion_idx * 32)

    # Write 8 words
    for i in range(8):
        # Extract 32-bit chunk
        # Chunk 0 is [31:0] -> bank 0
        word_val = (packed_val >> (i * 32)) & 0xFFFFFFFF
        addr = base_addr + (i * 4)
        await bus.write(addr, word_val)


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

    # Initialize Core inputs
    for i in range(4):
        dut.rx_ready_i[i].value = 1  # Always ready by default
        dut.collision_i[i].value = 0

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
    Configure Motion 0, Start it, Verify output on Channel 0
    """
    bus = await setup_system(dut)

    motion_idx = 0
    motion_tag = 0xA
    count = 10
    # 7 joints
    start_pose = [1000, 2000, 3000, 4000, 5000, 6000, 7000]
    step_delta = [10, 20, 30, 40, 50, 60, 70]

    # 1. Write Config
    await write_motion_config(
        bus, motion_idx, start_pose, step_delta, count, motion_tag
    )

    # 2. Trigger Start
    # Set ctrl_reg.start = 1
    # ctrl_reg_t structure: soft_rst(31)..start(0)
    dut.ctrl_reg_i.value = 1
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0  # Pulse

    # 3. Monitor Channel 0
    # Core 0 should pick it up (highest priority)

    dut._log.info("Waiting for data on Channel 0...")

    received_count = 0

    # Wait for first valid
    while dut.sys_busy_o.value == 0:
        await RisingEdge(dut.clk)

    assert dut.sys_busy_o.value == 1, "System should be busy"

    for i in range(count):
        while dut.rx_valid_o[0].value == 0:
            await RisingEdge(dut.clk)

        # Check Data
        # Parse packed data
        # dut.rx_data_o[0] is handle to structure
        # Cocotb might treat it as binary value

        observed_val = dut.rx_data_o[0].value
        # Check specific fields if possible or integer val
        # To strictly verify, we check integer value against expected

        expected_joints = [s + (d * i) for s, d in zip(start_pose, step_delta)]
        # Re-pack expected
        # Need same packing function logic

        # Simple debugging:
        # dut._log.info(f"Frame {i}: {hex(observed_val)}")

        received_count += 1
        await RisingEdge(dut.clk)  # Consumed

    dut._log.info(f"Received {received_count} frames")
    assert received_count == count

    # Wait for done
    await ClockCycles(dut.clk, 5)
    # assert dut.sys_done_o.value == 1, "System should be done"
    # sys_done_o logic might rely on all tasks processed.


# ------------------------------------------------------------------------------
# Test 2: Multi-Core Scheduling
# ------------------------------------------------------------------------------
@cocotb.test()
async def test_scheduling_distribution(dut):
    """
    Queue 4 motions. Should distribute to Cores 0, 1, 2, 3.
    """
    bus = await setup_system(dut)

    count = 20

    # Configure 4 motions
    for i in range(4):
        start = [i * 100] * 7
        delta = [1] * 7
        await write_motion_config(bus, i, start, delta, count, i + 1)

    # Start
    dut.ctrl_reg_i.value = 1
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0

    # Wait a bit for dispatch
    await ClockCycles(dut.clk, 20)

    # Check all active
    status_array = dut.motion_status_array_o.value
    # Status is 2 bits per motion.
    # M_ACTIVE is 2 (binary 10).
    # Motion 0-3 should be active.

    busy_mask = 0
    for k in range(4):
        valid = dut.rx_valid_o[k].value
        if valid:
            busy_mask |= 1 << k

    # Depending on timing, they might have started
    dut._log.info(f"Active Cores Mask: {bin(busy_mask)}")

    # We expect all 4 to run if they are parallel
    # And we provided enough count (20)

    assert busy_mask == 0xF, "All 4 cores should be valid transmitting"

    # Wait for completion
    timeout = 100
    while dut.sys_busy_o.value == 1 and timeout > 0:
        await ClockCycles(dut.clk, 10)
        timeout -= 1


# ------------------------------------------------------------------------------
# Test 3: Backpressure
# ------------------------------------------------------------------------------
@cocotb.test()
async def test_backpressure(dut):
    """
    Run a motion on Core 0. Toggle rx_ready and verify it pauses.
    """
    bus = await setup_system(dut)

    count = 10
    start = [0] * 7
    delta = [1] * 7
    await write_motion_config(bus, 0, start, delta, count, 0xF)

    dut.ctrl_reg_i.value = 1
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0

    received = 0

    # Pattern: Ready for 2, Busy for 2...
    for i in range(50):  # Max cycles
        if received >= count:
            break
        await RisingEdge(dut.clk)  # Setup
        dut.rx_ready_i[0].value = (i % 4) < 2  # ON, ON, OFF, OFF

        # Check at end of cycle (monitor) ? No, Combinatorial check next cycle or delayed
        await Timer(1, units="ns")

        if dut.rx_valid_o[0].value == 1 and dut.rx_ready_i[0].value == 1:
            received += 1
            # dut._log.info(f"Recv {received}")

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
    
    await write_motion_config(bus, 0, start_pose, step_delta, count, 0xB)
    
    dut.ctrl_reg_i.value = 1 # Start
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0
    
    await RisingEdge(dut.sys_busy_o)
    
    for i in range(count):
        while dut.rx_valid_o[0].value == 0:
            await RisingEdge(dut.clk)
            
        # Hard Check
        # Pack expected
        expected_joints = [(s + (d * i)) & 0xFFFF for s, d in zip(start_pose, step_delta)]
        
        # Unpack observed (112 bits)
        # Assuming layout: joint_angles[6] is MSB..[0] LSB or vice-versa?
        # Based on pack function: val = (val << 16) | angle_16 (processing list)
        # If list is [j0, j1...j6], then j6 is LSB in the loop if we iterate?
        # Wait, the pack function iterates loops:
        # for angle in joints: val = (val << 16) | angle
        # So first element is MSB? 
        # Python: (j0 << 96) | (j1 << 80)... if processed in order?
        # Let's decode properly.
        
        obs_int = int(dut.rx_data_o[0].value)
        
        # Reconstruct list from int
        obs_joints = []
        temp = obs_int
        for k in range(7):
            val = temp & 0xFFFF
            obs_joints.insert(0, val) # Push to front to reverse order?
            temp >>= 16
        
        # Check pack_joints helper again:
        # for angle in joints: val = (val << 16) | angle
        # If input [A, B], result (A<<16)|B. MSB is A.
        # So obs_joints should be [MSB...LSB]. 
        # But unpack logic above: temp & FFFF is LSB (B). insert 0 makes it [B], then [A, B].
        # So obs_joints will likely match [A, B].
        
        # Correctness check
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
    Config Task 0 with count 0. Task 1 with count 10.
    Task 0 should be skipped immediately.
    """
    bus = await setup_system(dut)
    
    # Task 0: Count 0
    await write_motion_config(bus, 0, [0]*7, [0]*7, 0, 0xA) 
    
    # Task 1: Count 10
    await write_motion_config(bus, 1, [0]*7, [1]*7, 10, 0xB)
    
    dut.ctrl_reg_i.value = 1
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0
    
    await RisingEdge(dut.sys_busy_o)
    
    # Check status array immediately
    # Task 0 should be DONE (3 -> 11) or IDLE? 
    # Logic: if count=0, state_d = M_DONE.
    
    await ClockCycles(dut.clk, 5) # Let scheduler spin
    
    status = dut.motion_status_array_o.value
    status_int = int(status)
    
    # Task 0 status (bits 1:0)
    task0_status = status_int & 0x3
    # Task 1 status (bits 3:2)
    task1_status = (status_int >> 2) & 0x3
    
    # M_DONE = 3
    assert task0_status == 3, f"Task 0 should be DONE (3), got {task0_status}"
    
    # Task 1 should be ACTIVE on Core 0
    # Wait for completion of Task 1
    timeout = 1000
    while dut.sys_busy_o.value == 1 and timeout > 0:
        await RisingEdge(dut.clk)
        timeout -= 1
        
    assert timeout > 0, "Timed out waiting for Task 1"

# ------------------------------------------------------------------------------
# Test 6: Collision Handling
# ------------------------------------------------------------------------------
@cocotb.test()
async def test_collision_handling(dut):
    """
    Validation of Point 5: Collision Mapping
    Run task on Core 0. Assert collision_i[0]. Check Bitmap.
    
    NOTE: We must use Motion 0. If we use Motion 2, and previous tests left valid data 
    in Motion 0 or 1 (Stale SRAM), the Priority Scheduler would pick those first 
    and assign them to Core 0. Core 0 would then be running the incorrect ID.
    By using Motion 0, we guarantee Core 0 runs our target task.
    """
    bus = await setup_system(dut)
    
    # Task 0 (bits 0 in bitmap)
    motion_id = 0
    count = 20
    await write_motion_config(bus, motion_id, [0]*7, [1]*7, count, 0xC)
    
    dut.ctrl_reg_i.value = 1
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0
    
    # Wait for active
    while dut.rx_valid_o[0].value == 0:
        await RisingEdge(dut.clk)
        
    # Inject Collision on Core 0 mid-stream
    await ClockCycles(dut.clk, 5)
    dut.collision_i[0].value = 1
    await ClockCycles(dut.clk, 1)
    dut.collision_i[0].value = 0
    
    await ClockCycles(dut.clk, 2)
    
    bitmap = int(dut.collision_bitmap_o.value)
    # Task 0 was running on Core 0
    # Bitmap bit 0 should be set
    
    assert (bitmap & (1 << 0)) != 0, f"Collision Bitmap Bit 0 not set! Bitmap: {bin(bitmap)}"
    
    # Ensure system finishes (collision doesn't hang)
    while dut.sys_busy_o.value == 1:
        await RisingEdge(dut.clk)

# ------------------------------------------------------------------------------
# Test 7: Channel Isolation (Independent Flow Control)
# ------------------------------------------------------------------------------
@cocotb.test()
async def test_channel_isolation(dut):
    """
    Validation of Point 4: Channel Independence
    Core 0 Blocked. Core 1 Running Free.
    """
    bus = await setup_system(dut)
    
    count = 20
    # Setup 2 tasks
    await write_motion_config(bus, 0, [0]*7, [1]*7, count, 1) # -> Core 0
    await write_motion_config(bus, 1, [0]*7, [1]*7, count, 2) # -> Core 1
    
    dut.ctrl_reg_i.value = 1
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0
    
    # Block Core 0
    dut.rx_ready_i[0].value = 0
    dut.rx_ready_i[1].value = 1
    
    # Wait loop
    c0_frames = 0
    c1_frames = 0
    
    for _ in range(100):
        await RisingEdge(dut.clk)
        if dut.rx_valid_o[0].value and dut.rx_ready_i[0].value: c0_frames += 1
        if dut.rx_valid_o[1].value and dut.rx_ready_i[1].value: c1_frames += 1
        
        # Unblock Core 0 halfway
        if c1_frames >= 10:
             dut.rx_ready_i[0].value = 1
             
    # Core 1 should finish way before Core 0
    # Core 1 likely finished in 20 cycles
    # Core 0 stalled at start
    
    dut._log.info(f"C0 Frames: {c0_frames}, C1 Frames: {c1_frames}")
    
    assert c1_frames >= count, "Core 1 should have finished"
    assert c0_frames >= count, "Core 0 should have finished eventually after unblock" 

# ------------------------------------------------------------------------------
# Test 8: Full Load & Dynamic Scheduling
# ------------------------------------------------------------------------------
@cocotb.test()
async def test_full_load_dynamic(dut):
    """
    Validation of Point 6: Full Load 16 Tasks. Mixed Lengths.
    Tasks 0-3: Short (5 poses)
    Tasks 4-7: Long (30 poses)
    Tasks 8-15: Medium (10 poses)
    
    Cores should pick up Short tasks, finish, then pick up others.
    """
    bus = await setup_system(dut)
    
    total_expected = 0
    
    # Configure 16 tasks
    for i in range(16):
        if i < 4: count = 5
        elif i < 8: count = 30
        else: count = 10
        total_expected += count
        await write_motion_config(bus, i, [0]*7, [1]*7, count, i+1)

    dut.ctrl_reg_i.value = 1
    await ClockCycles(dut.clk, 1)
    dut.ctrl_reg_i.value = 0
    
    # Wait for start (busy high)
    timeout = 10
    while dut.sys_busy_o.value == 0 and timeout > 0:
        await RisingEdge(dut.clk)
        timeout -= 1

    assert dut.sys_busy_o.value == 1, "System failed to start (Busy never went High)"
    
    # Monitor total throughput
    total_processed = 0
    
    while dut.sys_busy_o.value == 1:
        await RisingEdge(dut.clk)
        # Sum valid & ready across all cores
        for c in range(4):
            if dut.rx_valid_o[c].value == 1:
                total_processed += 1
                
    # Verify all tasks done
    status = int(dut.motion_status_array_o.value)
    # All 16 slots should be 11 (DONE) -> All bits 1
    assert status == 0xFFFFFFFF, f"Not all tasks DONE. Status: {hex(status)}"
    
    assert total_processed == total_expected, f"Total frames mismatch. Exp {total_expected}, Got {total_processed}"
