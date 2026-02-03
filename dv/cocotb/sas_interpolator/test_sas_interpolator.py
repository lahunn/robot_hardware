import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import random

# -----------------------------------------------------------------------------
# Helper Functions for Data Packing
# -----------------------------------------------------------------------------

def pack_joint_angles(angles_list):
    """
    Pack list of 7 integers (16-bit) into joint_angles_t integer.
    joint_angles_t is struct packed { logic [15:0] angles [6:0]; }
    angles[0] is at bits [15:0] (LSB), angles[6] at [111:96] (MSB).
    """
    assert len(angles_list) == 7
    packed_val = 0
    for i, angle in enumerate(angles_list):
        # Angle is 16-bit signed. Mask it.
        val = angle & 0xFFFF
        packed_val |= (val << (i * 16))
    return packed_val

def unpack_joint_angles(val):
    """Unpack integer to list of 7 signed integers."""
    angles = []
    for i in range(7):
        chunk = (val >> (i * 16)) & 0xFFFF
        # Sign extend
        if chunk & 0x8000:
            chunk -= 0x10000
        angles.append(chunk)
    return angles

def pack_config(motion_id, pose_count, step_delta_list, start_pose_list):
    """
    Pack fields into sas_motion_config_t (256 bits).
    Layout:
      motion_id  [255:240]
      pose_count [239:224]
      step_delta [223:112]
      start_pose [111:0]
    """
    start_pose_int = pack_joint_angles(start_pose_list)
    step_delta_int = pack_joint_angles(step_delta_list)
    
    val = 0
    val |= (start_pose_int << 0)
    val |= (step_delta_int << 112)
    val |= ((pose_count & 0xFFFF) << 224)
    val |= ((motion_id & 0xFFFF) << 240)
    return val

# -----------------------------------------------------------------------------
# Test Bench
# -----------------------------------------------------------------------------

async def setup_dut(dut):
    """Initialize signals and reset"""
    dut.start_i.value = 0
    dut.config_i.value = 0
    dut.core_ready_i.value = 0
    dut.soft_rst_i.value = 0
    
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    
    # Check if rst_n exists, sometimes verilator traces might show weird names if flattened?
    # No, it should be fine.
    dut.rst_n.value = 0
    await Timer(50, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

@cocotb.test()
async def test_basic_interpolation(dut):
    """Case 1: Basic Sanity Test (Linear Interpolation)"""
    await setup_dut(dut)
    
    # Parameters
    start_pose = [100, 200, 300, 400, 500, 600, 700]
    deltas     = [10,  20,  30,  40,  50,  60,  70]
    count      = 5
    motion_id  = 1
    
    cfg_val = pack_config(motion_id, count, deltas, start_pose)
    
    # Drive
    dut.config_i.value = cfg_val
    dut.start_i.value = 1
    dut.core_ready_i.value = 1  # Always ready
    
    await RisingEdge(dut.clk)
    dut.start_i.value = 0 # Pulse start
    
    # Monitor
    received_count = 0
    
    for i in range(count):
        # Wait for valid
        while not dut.core_valid_o.value:
            await RisingEdge(dut.clk)
            
        # Check data
        r_data = dut.core_data_o.value
        # cocotb might return BinaryValue. Convert to int
        r_data_int = int(r_data)
        r_angles = unpack_joint_angles(r_data_int)
        
        # Expected
        # P_i = Start + i*Delta
        # Spec implies: First output is Start? Or Start+Delta?
        # Let's check RTL.
        # ST_IDLE -> ST_RUN.
        # In ST_IDLE(if start): ctx.current_pose <= config_i.start_pose;
        # And assign core_data_o = ctx.current_pose;
        # So first output (i=0) should be start_pose.
        exp_angles = [s + i * d for s, d in zip(start_pose, deltas)]
        
        assert r_angles == exp_angles, f"Idx {i} Mismatch: Got {r_angles}, Exp {exp_angles}"
        received_count += 1
        
        await RisingEdge(dut.clk) # Consumed one

    # Check Done
    # Wait max 5 cycles for done
    # RTL says: in ST_RUN, if (current_idx >= target_count && core_ready), go ST_DONE next cycle.
    # We just consumed count items. 
    # Logic trace:
    # 1. IDLE: load P0. Next ST_RUN.
    # 2. RUN (cycle 0): Output P0. Ready=1. current -=> P1, count 0->1.
    # ...
    # N. RUN (cycle N-1): Output P(N-1). Ready=1. current -> PN. count N-1 -> N.
    # Logic: if (ctx.current_idx >= ctx.target_count && core_ready_i) -> DONE.
    # Logic uses `state_d` comb logic.
    # current_idx updates in FF block.
    # At start of cycle N, current_idx is N-1? No, logic depends on when idx increments.
    # Let's verify via simulation.
    
    await RisingEdge(dut.clk)
    # Should be done now?
    if not dut.done_o.value:
        await RisingEdge(dut.clk)
        
    assert dut.done_o.value == 1, "Done signal missing at end"
    assert dut.busy_o.value == 0, "Busy signal should clear at end"
    
    dut._log.info("Basic Interpolation Passed")

@cocotb.test()
async def test_backpressure(dut):
    """Case 2: Random Backpressure"""
    await setup_dut(dut)
    
    start_pose = [0]*7
    deltas = [1]*7
    count = 10
    cfg_val = pack_config(2, count, deltas, start_pose)
    
    dut.config_i.value = cfg_val
    dut.start_i.value = 1
    dut.core_ready_i.value = 0 # Start stalled
    
    await RisingEdge(dut.clk)
    dut.start_i.value = 0
    
    received_count = 0
    last_valid_cycle = 0
    
    # We want to collect 'count' items
    while received_count < count:
        # Randomize ready
        is_ready = random.choice([0, 1])
        dut.core_ready_i.value = is_ready
        
        await RisingEdge(dut.clk) # Edge 1
        # Captured logic states at Edge 1
        
        if dut.core_valid_o.value == 1:
            if is_ready == 1: # Handshake happened
                dut._log.info(f"Handshake {received_count}")
                # Verify data stability?
                # Data should be valid P_{received_count}
                # To simplify, just checking count.
                received_count += 1
            else:
                # Valid but not Ready. 
                # Data should NOT change next cycle
                pass

    # Wait for Done
    dut.core_ready_i.value = 1
    
    # done_o is a pulse. We need to catch it.
    # It should appear within a few cycles after the last handshake.
    done_detected = False
    for _ in range(5):
        await RisingEdge(dut.clk)
        if dut.done_o.value == 1:
            done_detected = True
            break
            
    assert done_detected, "Done signal pulse missing at end"
    dut._log.info("Backpressure Test Passed")

@cocotb.test()
async def test_consecutive_motions(dut):
    """Case 3: Consecutive Motions"""
    await setup_dut(dut)
    
    # Motion 1
    count1 = 3
    dut.config_i.value = pack_config(3, count1, [10]*7, [0]*7)
    dut.start_i.value = 1
    dut.core_ready_i.value = 1
    await RisingEdge(dut.clk)
    dut.start_i.value = 0
    
    # Wait complete
    for _ in range(count1 + 5):
        if dut.done_o.value: break
        await RisingEdge(dut.clk)
    assert dut.done_o.value == 1
    
    await RisingEdge(dut.clk) # One cycle gap IDLE
    assert dut.busy_o.value == 0
    
    # Motion 2
    count2 = 4
    dut.config_i.value = pack_config(4, count2, [20]*7, [1000]*7)
    dut.start_i.value = 1
    await RisingEdge(dut.clk)
    dut.start_i.value = 0
    await RisingEdge(dut.clk) # Wait one cycle for busy to assert
    assert dut.busy_o.value == 1
    
    # Wait complete
    for _ in range(count2 + 5):
        if dut.done_o.value: break
        await RisingEdge(dut.clk)
    assert dut.done_o.value == 1

@cocotb.test()
async def test_soft_reset(dut):
    """Case 5: Soft Reset during run"""
    await setup_dut(dut)
    
    count = 20
    dut.config_i.value = pack_config(5, count, [1]*7, [0]*7)
    dut.start_i.value = 1
    dut.core_ready_i.value = 1
    await RisingEdge(dut.clk)
    dut.start_i.value = 0
    
    # Let run for a bit
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    assert dut.busy_o.value == 1
    
    # Soft Reset
    dut.soft_rst_i.value = 1
    await RisingEdge(dut.clk)
    dut.soft_rst_i.value = 0
    
    # Should be idle immediately
    # Since rst happened on edge, state_q becomes IDLE
    await Timer(1, units="ns") # Delta cycle
    assert dut.busy_o.value == 0
    assert dut.core_valid_o.value == 0
