import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer

def pack_cdu_task(valid, link_id, sphere_idx, cx, cy, cz, radius_sq):
    # cdu_task_t (80 bits):
    # [79] valid (1)
    # [78:75] link_id (4)
    # [74:69] sphere_idx (6)
    # [68:53] cx (16)
    # [52:37] cy (16)
    # [36:21] cz (16)
    # [20:5] radius_sq (16)
    # [4:0] padding (5)
    
    val = 0
    val |= (valid & 0x1) << 79
    val |= (link_id & 0xF) << 75
    val |= (sphere_idx & 0x3F) << 69
    val |= (cx & 0xFFFF) << 53
    val |= (cy & 0xFFFF) << 37
    val |= (cz & 0xFFFF) << 21
    val |= (radius_sq & 0xFFFF) << 5
    # padding is 0
    return val

@cocotb.test()
async def test_cdu_basic(dut):
    """Test CDU cluster with basic tasks"""
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())

    dut.rst_n.value = 0
    dut.global_stop.value = 0
    dut.cfg_write_en.value = 0
    dut.task_valid_i.value = 0
    
    # Initialize task data to 0
    dut.task_data_i.value = 0
    
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

    # Send a task to Lane 0
    dut.task_valid_i.value = 1 # Lane 0 only (0001)
    
    # Construct task data for Lane 0
    task0 = pack_cdu_task(
        valid=1,
        link_id=0,
        sphere_idx=5,
        cx=100,
        cy=200,
        cz=300,
        radius_sq=50
    )
    
    # task_data_i is [3:0][79:0] = 320 bits
    # task_data_i[0] is bits [79:0]
    dut.task_data_i.value = task0

    await RisingEdge(dut.clk)
    
    # After one cycle, task_ready_o[0] should go low because busy becomes 1
    await RisingEdge(dut.clk)
    ready = dut.task_ready_o.value
    assert (ready & 1) == 0, f"Lane 0 should be busy, ready_o={ready:b}"
    
    dut.task_valid_i.value = 0
    
    # Wait for result
    result_seen = False
    for _ in range(10):
        await RisingEdge(dut.clk)
        if dut.result_valid_o.value & 1:
            result_seen = True
            break
            
    assert result_seen, "Result should be valid"
    assert (dut.result_collision_o.value & 1) == 0, "Should be no collision"
    
    # Check sphere ID. result_sphere_id_o is also likely a flattened array or list
    # Let's see how it's exposed. It's 'output logic [SPHERE_IDX_W-1:0] result_sphere_id_o[NUM_CDUS-1:0]'
    # Unpacked arrays are usually exposed as lists in cocotb.
    
    sphere_id = dut.result_sphere_id_o[0].value
    assert sphere_id == 5, f"Sphere ID mismatch, got {sphere_id}"
    
    dut._log.info("CDU Basic Test Passed")

@cocotb.test()
async def test_cdu_multi_lane(dut):
    """Test CDU cluster with tasks on multiple lanes"""
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())

    dut.rst_n.value = 0
    dut.global_stop.value = 0
    dut.cfg_write_en.value = 0
    dut.task_valid_i.value = 0
    dut.task_data_i.value = 0
    
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

    # Send tasks to all 4 lanes
    # Lane 0: sphere 10
    # Lane 1: sphere 20
    # Lane 2: sphere 30
    # Lane 3: sphere 40
    
    tasks = [
        pack_cdu_task(valid=1, link_id=1, sphere_idx=10, cx=10, cy=10, cz=10, radius_sq=100),
        pack_cdu_task(valid=1, link_id=2, sphere_idx=20, cx=20, cy=20, cz=20, radius_sq=200),
        pack_cdu_task(valid=1, link_id=3, sphere_idx=30, cx=30, cy=30, cz=30, radius_sq=300),
        pack_cdu_task(valid=1, link_id=4, sphere_idx=40, cx=40, cy=40, cz=40, radius_sq=400)
    ]
    
    # task_data_i is [3:0][79:0]
    total_val = 0
    for i in range(4):
        total_val |= (tasks[i] << (i * 80))
        
    dut.task_data_i.value = total_val
    dut.task_valid_i.value = 0xF
    
    await RisingEdge(dut.clk)
    dut.task_valid_i.value = 0
    
    # Wait for results
    results_found = [False] * 4
    expected_sphere_ids = [10, 20, 30, 40]
    
    for _ in range(20):
        await RisingEdge(dut.clk)
        val_valid = dut.result_valid_o.value
        for i in range(4):
            if (val_valid >> i) & 1:
                results_found[i] = True
                sphere_id = dut.result_sphere_id_o[i].value
                assert sphere_id == expected_sphere_ids[i], f"Lane {i} sphere ID mismatch: got {sphere_id}, exp {expected_sphere_ids[i]}"
        
        if all(results_found):
            break
            
    assert all(results_found), f"Not all results found: {results_found}"
    dut._log.info("CDU Multi-Lane Test Passed")
