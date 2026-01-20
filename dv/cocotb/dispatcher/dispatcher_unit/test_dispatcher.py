import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
from cocotb.result import TestFailure

# -----------------------------------------------------------------------------
# Constants & Helpers
# -----------------------------------------------------------------------------
TASK_WIDTH = 80
PARALLELISM = 4
NUM_CDUS = 4


def pack_task(valid=1, link_id=0, sphere_idx=0, cx=0, cy=0, cz=0, r2=0):
    """Packs fields into the 80-bit cdu_task_t format."""
    val = 0
    val |= (valid & 0x1) << 79
    val |= (link_id & 0xF) << 75
    val |= (sphere_idx & 0x3F) << 69
    val |= (int(cx) & 0xFFFF) << 53
    val |= (int(cy) & 0xFFFF) << 37
    val |= (int(cz) & 0xFFFF) << 21
    val |= (int(r2) & 0xFFFF) << 5
    # Bits 0-4 are padding
    return val


def unpack_task(val):
    """Unpacks integer into dictionary."""
    valid = (val >> 79) & 0x1
    link_id = (val >> 75) & 0xF
    sphere_idx = (val >> 69) & 0x3F
    cx = (val >> 53) & 0xFFFF
    cy = (val >> 37) & 0xFFFF
    cz = (val >> 21) & 0xFFFF
    r2 = (val >> 5) & 0xFFFF
    return {
        "valid": valid,
        "link_id": link_id,
        "sphere_idx": sphere_idx,
        "cx": cx,
        "cy": cy,
        "cz": cz,
        "r2": r2,
    }


async def setup_dut(dut):
    """Resets the DUT and starts the clock."""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    dut.rst_n.value = 0
    dut.soft_rst_n_i.value = 0
    dut.all_preds_done_i.value = 0
    dut.predictor_idle_i.value = 0
    dut.q_coll_we_i.value = 0
    dut.q_coll_wdata_i.value = 0
    dut.q_noncoll_we_i.value = 0
    dut.q_noncoll_wdata_i.value = 0
    dut.cdu_ready_i.value = 0

    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    dut.soft_rst_n_i.value = 1
    await RisingEdge(dut.clk)


async def drive_coll_task(dut, task_val):
    """Drives a single task into the collision queue."""
    dut.q_coll_wdata_i.value = task_val
    dut.q_coll_we_i.value = 1
    await RisingEdge(dut.clk)
    await Timer(1, "ns")
    dut.q_coll_we_i.value = 0


async def drive_noncoll_tasks(dut, tasks):
    """
    Drives up to PARALLELISM tasks into the non-collision queue.
    'tasks' is a list of integers.
    """
    packed_val = 0
    for i in range(PARALLELISM):
        t = tasks[i] if i < len(tasks) else 0
        packed_val |= t << (i * TASK_WIDTH)

    dut.q_noncoll_wdata_i.value = packed_val
    dut.q_noncoll_we_i.value = 1
    await RisingEdge(dut.clk)
    await Timer(1, "ns")
    dut.q_noncoll_we_i.value = 0


def log_status(dut, msg=""):
    dut._log.info(
        f"[{msg}] "
        f"Q_Coll_Empty: {dut.q_coll_empty.value} | "
        f"Q_NonColl_Empty: {dut.q_noncoll_empty.value} | "
        f"Pipe_Valid: {dut.pipe_valid_q.value} | "
        f"Skid_Valid: {dut.skid_valid_q.value} | "
        f"CDU_Valid: {dut.cdu_valid_o.value} | "
        f"Issue_RE: {dut.issue_re.value}"
    )


# -----------------------------------------------------------------------------
# Tests
# -----------------------------------------------------------------------------


@cocotb.test()
async def test_01_reset(dut):
    """Test that reset clears internal state and outputs."""
    await setup_dut(dut)

    assert dut.cdu_valid_o.value == 0, "CDU valid should be 0 after reset"
    assert dut.idle_o.value == 0, "Idle should be 0"

    dut.all_preds_done_i.value = 1
    dut.predictor_idle_i.value = 1
    await Timer(1, units="ns")
    assert dut.idle_o.value == 1, "Should be idle when empty and flags set"


@cocotb.test()
async def test_02_priority_collision(dut):
    """Verify that Collision Queue tasks have strict priority over Non-Collision."""
    await setup_dut(dut)

    t_noncoll = pack_task(valid=1, sphere_idx=10)
    t_coll = pack_task(valid=1, sphere_idx=35)

    # 1. Write Non-Coll first
    await drive_noncoll_tasks(dut, [t_noncoll] * 4)
    # 2. Write Coll
    await drive_coll_task(dut, t_coll)

    log_status(dut, "Before Enable")
    if dut.q_coll_empty.value == 1:
        dut._log.error("Collision Queue is empty! Write failed.")

    # 3. Now enable all_preds_done and CDUs
    dut.all_preds_done_i.value = 1
    dut.cdu_ready_i.value = 0xF

    # 4. Wait for first dispatch
    # Cycle 1: Issue Coll
    # Cycle 2: Dispatch Coll, Issue Non-Coll 1
    await RisingEdge(dut.clk)  # Edge 1
    log_status(dut, "Cycle after enabling")

    await RisingEdge(dut.clk)  # Edge 2 (Dispatch should happen here)
    log_status(dut, "Dispatch cycle")

    valid_map = dut.cdu_valid_o.value.integer
    assert valid_map > 0, "Should have dispatched a task"

    # Find which CDU got it
    found_coll = False
    for i in range(NUM_CDUS):
        if (valid_map >> i) & 1:
            task_int = (dut.cdu_task_o.value.integer >> (i * TASK_WIDTH)) & (
                (1 << TASK_WIDTH) - 1
            )
            unpacked = unpack_task(task_int)
            dut._log.info(f"Dispatched Sphere ID: {unpacked['sphere_idx']}")
            if unpacked["sphere_idx"] == 35:
                found_coll = True
                break

    assert found_coll, "Collision task (ID 35) was not dispatched first"


@cocotb.test()
async def test_03_lazy_scheduling(dut):
    """Verify Non-Coll tasks wait for prog_full or all_preds_done."""
    await setup_dut(dut)

    t1 = pack_task(valid=1, sphere_idx=5)
    await drive_noncoll_tasks(dut, [t1])

    dut.cdu_ready_i.value = 0xF

    for _ in range(5):
        await RisingEdge(dut.clk)
    assert dut.cdu_valid_o.value.integer == 0, (
        "Should not dispatch Non-Coll task yet (Lazy)"
    )

    dut.all_preds_done_i.value = 1
    # Wait for pipe
    await RisingEdge(dut.clk)  # Issue
    await RisingEdge(dut.clk)  # Dispatch

    assert dut.cdu_valid_o.value.integer != 0, "Should dispatch after all_preds_done"


@cocotb.test()
async def test_04_bubble_filtering(dut):
    """Verify invalid tasks (bubbles) in Non-Coll stream are dropped."""
    await setup_dut(dut)
    dut.all_preds_done_i.value = 1
    dut.cdu_ready_i.value = 0xF

    t_valid_1 = pack_task(valid=1, sphere_idx=10)
    t_invalid = pack_task(valid=0, sphere_idx=0)
    t_valid_2 = pack_task(valid=1, sphere_idx=11)

    await drive_noncoll_tasks(dut, [t_valid_1, t_invalid, t_valid_2, t_invalid])

    # Expected sequence of cdu_valid_o after pipe fill: 1, 0, 1, 0
    await RisingEdge(dut.clk)  # Issue t_v1

    # Monitor for 4 cycles
    results = []
    for _ in range(4):
        await RisingEdge(dut.clk)
        results.append(1 if dut.cdu_valid_o.value.integer != 0 else 0)

    assert results == [1, 0, 1, 0], f"Bubble filtering failed: {results}"


@cocotb.test()
async def test_05_backpressure_skid(dut):
    """Verify skid buffer holds data when CDUs are busy."""
    await setup_dut(dut)
    dut.all_preds_done_i.value = 1

    t1 = pack_task(valid=1, sphere_idx=50)
    t2 = pack_task(valid=1, sphere_idx=51)

    await drive_noncoll_tasks(dut, [t1, t2, 0, 0])

    dut.cdu_ready_i.value = 0
    await RisingEdge(dut.clk)  # Issue t1
    await RisingEdge(dut.clk)  # t1 to Skid, Issue t2
    await RisingEdge(dut.clk)  # Hold

    assert dut.cdu_valid_o.value.integer == 0

    dut.cdu_ready_i.value = 1  # CDU 0 ready

    # Cycle 4: Dispatch t1
    await RisingEdge(dut.clk)
    assert (dut.cdu_valid_o.value.integer & 1) != 0
    assert (dut.cdu_task_o.value.integer & ((1 << TASK_WIDTH) - 1)) == t1

    # Cycle 5: Dispatch t2
    await RisingEdge(dut.clk)
    assert (dut.cdu_valid_o.value.integer & 1) != 0
    assert (dut.cdu_task_o.value.integer & ((1 << TASK_WIDTH) - 1)) == t2


@cocotb.test()
async def test_06_throughput(dut):
    """Verify continuous throughput."""
    await setup_dut(dut)

    tasks = [pack_task(valid=1, sphere_idx=i) for i in range(20)]
    for i in range(0, 20, 4):
        await drive_noncoll_tasks(dut, tasks[i : i + 4])

    dut.all_preds_done_i.value = 1
    dut.cdu_ready_i.value = 0xF

    await RisingEdge(dut.clk)  # Pipe fill

    dispatched_count = 0
    for _ in range(30):
        await RisingEdge(dut.clk)
        v = dut.cdu_valid_o.value.integer
        for i in range(NUM_CDUS):
            if (v >> i) & 1:
                dispatched_count += 1

    assert dispatched_count == 20, f"Expected 20 tasks, got {dispatched_count}"
