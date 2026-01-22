import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
from cocotb.utils import get_sim_time

# ------------------------------------------------------------------------------
# Constants
# ------------------------------------------------------------------------------
CLK_PERIOD_NS = 10
NUM_CORES = 4
NUM_MOTIONS = 16

# Motion States
M_IDLE = 0
M_PENDING = 1
M_ACTIVE = 2
M_DONE = 3


# ------------------------------------------------------------------------------
# Helper Functions
# ------------------------------------------------------------------------------
def pack_motion_config(motion_id, pose_count, step_delta, start_pose):
    """
    Packs the sas_motion_config_t struct.
    struct packed {
        logic [15:0]   motion_id;   // [255:240]
        logic [15:0]   pose_count;  // [239:224]
        joint_angles_t step_delta;  // [223:112] (7 * 16 = 112 bits)
        joint_angles_t start_pose;  // [111:0]   (7 * 16 = 112 bits)
    } sas_motion_config_t;
    Total: 256 bits
    """
    val = 0
    val = (val << 16) | (motion_id & 0xFFFF)
    val = (val << 16) | (pose_count & 0xFFFF)

    # Pack step_delta (7 words)
    # Assumes step_delta is a list of 7 integers
    for i in range(6, -1, -1):
        v = step_delta[i] & 0xFFFF
        val = (val << 16) | v

    # Pack start_pose (7 words)
    for i in range(6, -1, -1):
        v = start_pose[i] & 0xFFFF
        val = (val << 16) | v

    return val


def pack_channel_ctx(active, logical_id):
    """
    Packs minimal fields needed for callback:
    typedef struct packed {
        logic                        active;
        logic [SAS_MOTION_IDX_W-1:0] logical_id;
        logic [15:0]                 current_idx;
        logic [15:0]                 target_count;
        joint_angles_t               current_pose;
        joint_angles_t               step_delta;
    } sas_channel_ctx_t;
    Total Width = 1 + 4 + 16 + 16 + 112 + 112 = 261 bits
    We only care about active(MSB) and logical_id.
    """
    val = 0
    val = (val << 1) | (active & 0x1)
    val = (val << 4) | (logical_id & 0xF)
    val = val << 256  # Padding remaining fields
    return val


async def setup_dut(dut):
    """Sets up clock and reset"""
    dut.rst_n.value = 0
    dut.ctrl_reg_i.value = 0
    dut.channel_busy_i.value = 0
    dut.channel_done_i.value = 0
    dut.channel_ctx_i.value = [
        0
    ] * NUM_CORES  # Flat array assignment might fail if verileator struct
    # In cocotb-verilator, packed arrays of packed structs can be tricky.
    # Usually treated as big integer vector if flattened, or logic list.
    # We will handle channel_ctx_i carefully.
    # Try initializing to 0 integer - if flattened.
    try:
        dut.channel_ctx_i.value = 0
    except:
        # If it's exposed as array of signals
        for i in range(NUM_CORES):
            dut.channel_ctx_i[i].value = 0

    dut.core_collision_i.value = 0
    dut.mem_data_i.value = 0

    cocotb.start_soon(Clock(dut.clk, CLK_PERIOD_NS, units="ns").start())

    await Timer(20, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)


async def read_memory_emu(dut, mem_map):
    """
    Emulates the single-cycle RAM latency.
    Watches mem_addr_o and drives mem_data_i in next cycle.
    """
    while True:
        await RisingEdge(dut.clk)
        addr = int(dut.mem_addr_o.value)
        # Drive data for NEXT cycle (simulating sync read)
        # However, DUT logic ST_FETCH_WAIT -> ST_ISSUE is 1 cycle.
        # So data must be ready at next edge.
        if addr in mem_map:
            dut.mem_data_i.value = mem_map[addr]
        else:
            dut.mem_data_i.value = 0


@cocotb.test()
async def test_single_task_dispatch(dut):
    """
    Test 1: Single Task Dispatch
    - Start with 1 valid task in memory slot 0.
    - Check if Scheduler issues it to Core 0.
    - Simulate Core 0 finishing.
    - Check Scheduler moves to IDLE (after processing other empty slots).
    """
    await setup_dut(dut)

    # 1. Setup Memory
    # Motion 0: valid task
    # Motion 1-15: empty (count=0)
    # Using simple dummy data
    motion0 = pack_motion_config(0, 100, [0] * 7, [0] * 7)
    mem_map = {0: motion0}
    cocotb.start_soon(read_memory_emu(dut, mem_map))

    # 2. Trigger Start via CSR
    # struct packed { soft_rst, rsvd, step, mode, start } -> bit 0 is start
    dut.ctrl_reg_i.value = 1
    await RisingEdge(dut.clk)
    dut.ctrl_reg_i.value = 0  # Pulse start

    # 3. Wait for Issue
    # Expect channel_start_o[0] == 1 quickly
    timeout = 20
    issued = False
    for _ in range(timeout):
        await RisingEdge(dut.clk)
        if dut.channel_start_o.value & 1:
            issued = True
            break

    assert issued, "Motion 0 was not issued to Core 0!"
    dut._log.info("Motion 0 issued successfully")

    # 4. Simulate Busy Channel
    # After issue, channel becomes busy
    dut.channel_busy_i.value = 1  # Core 0 busy

    # 5. Wait for Done
    await Timer(100, units="ns")

    # Simulate completion
    dut.channel_busy_i.value = 0
    dut.channel_done_i.value = 1
    # Important: Set the Context feedback so Scheduler knows Report is for Motion 0
    # Context: active=1, id=0
    ctx_val = pack_channel_ctx(1, 0)
    try:
        dut.channel_ctx_i[0].value = ctx_val
    except:
        pass

    await RisingEdge(dut.clk)
    dut.channel_done_i.value = 0

    await RisingEdge(dut.clk)

    # Check Status
    # Motion 0 should be DONE (3)
    # motion_status_array_o is [15*2 ... 0*2]
    status_array = int(dut.motion_status_array_o.value)
    m0_status = status_array & 0x3

    assert m0_status == M_DONE, f"Motion 0 Status should be DONE(3), got {m0_status}"

    # The system might still be busy skipping empty tasks (1-15).
    # Wait for IDLE with timeout.
    for _ in range(100):
        if dut.sys_busy_o.value == 0:
            break
        await RisingEdge(dut.clk)

    assert dut.sys_busy_o.value == 0, "System should be IDLE after processing batch"


@cocotb.test()
async def test_batch_dispatch(dut):
    """
    Test 2: Batch scheduling with limited cores.
    - 4 Cores available.
    - 6 Tasks pending.
    - Should issue 4, wait, then issue remaining 2 as cores free up.
    """
    await setup_dut(dut)

    # 1. Setup Memory with 6 tasks
    mem_map = {}
    for i in range(6):
        mem_map[i] = pack_motion_config(i, 50, [0] * 7, [0] * 7)
    cocotb.start_soon(read_memory_emu(dut, mem_map))

    # 2. Trigger Start
    dut.ctrl_reg_i.value = 1
    await RisingEdge(dut.clk)
    dut.ctrl_reg_i.value = 0

    # 3. Monitor Issues
    # We act as a mock environment that asserts 'busy' when started
    issued_count = 0
    active_mask = 0

    # Loop for simulation cycles
    for cycle in range(100):
        await RisingEdge(dut.clk)

        # Check new starts
        start_vec = int(dut.channel_start_o.value)
        if start_vec > 0:
            for c in range(NUM_CORES):
                if (start_vec >> c) & 1:
                    assert not ((active_mask >> c) & 1), f"Core {c} double dispatched!"
                    active_mask |= 1 << c
                    issued_count += 1
                    dut._log.info(f"Task dispatched to Core {c} at cycle {cycle}")

        # Update Busy signals based on our shadow state `active_mask`
        dut.channel_busy_i.value = active_mask

        # Free up cores periodically to allow progress
        # At cycle 40, free core 0 and 1
        if cycle == 40:
            # Emulate done 0 and 1
            dut.channel_done_i.value = 3  # Cores 0,1 done
            # Need context. Assume Scheduler dispatched:
            # Core 0 -> Motion 0? Core 1 -> Motion 1?
            # Simple FIFO mapping in this FFR.
            dut.channel_ctx_i[0].value = pack_channel_ctx(1, 0)  # motion 0
            dut.channel_ctx_i[1].value = pack_channel_ctx(1, 1)  # motion 1

            active_mask &= ~3  # Clear 0,1

        elif cycle == 41:
            dut.channel_done_i.value = 0

        # At cycle 60, free all
        if cycle == 60:
            dut.channel_done_i.value = 0xF
            # Approximating Contexts...
            # Ideally we track what was assigned to whom.
            # For simpler test, just freeing allows new issues.
            active_mask = 0

        if cycle == 61:
            dut.channel_done_i.value = 0

        # Break early if all 6 issued
        if issued_count >= 6:
            break

    assert issued_count >= 6, f"Expected 6 tasks issued, got {issued_count}"


@cocotb.test()
async def test_invalid_task_skipping(dut):
    """
    Test 3: Invalid Task Skipping
    - Motion 0 Valid
    - Motion 1 Invalid (pose_count=0) -> Should be skipped/MARKED DONE immediately
    - Motion 2 Valid
    """
    await setup_dut(dut)

    mem_map = {
        0: pack_motion_config(0, 50, [0] * 7, [0] * 7),
        1: pack_motion_config(1, 0, [0] * 7, [0] * 7),  # Invalid
        2: pack_motion_config(2, 50, [0] * 7, [0] * 7),
    }
    cocotb.start_soon(read_memory_emu(dut, mem_map))

    dut.ctrl_reg_i.value = 1
    await RisingEdge(dut.clk)
    dut.ctrl_reg_i.value = 0

    # Wait for processing
    # We consume items immediately to let logic proceed
    issued_motions = []

    for _ in range(50):
        await RisingEdge(dut.clk)

        start_vec = int(dut.channel_start_o.value)
        if start_vec > 0:
            # Check address to know which motion was fetched
            # But address updates in FETCH_WAIT, data arrives in ISSUE.
            # We can infer from motion status or assume FFR order 0 -> 1 -> 2
            pass

        # Check Status Array directly
        status_array = int(dut.motion_status_array_o.value)
        m1_status = (status_array >> (1 * 2)) & 0x3

        if m1_status == M_DONE:
            dut._log.info("Motion 1 correctly marked DONE (skipped)")
            break

        # Simulate cores always free to accept
        dut.channel_busy_i.value = 0

    status_array = int(dut.motion_status_array_o.value)
    m1_status = (status_array >> (1 * 2)) & 0x3
    assert m1_status == M_DONE, "Invalid Motion 1 was not marked DONE"
