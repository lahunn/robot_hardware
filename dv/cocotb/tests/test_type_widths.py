import cocotb
from cocotb.triggers import Timer

@cocotb.test()
async def verify_type_widths(dut):
    """
    Verify the bit widths of SystemVerilog structs defined in scopu_pkg.
    """
    
    # Define expected widths
    expected_widths = {
        "sig_joint_angles": 112,
        "sig_pose": 200,          # 196 + 4 padding
        "sig_sphere_geo": 75,     # 75 (no padding requested in prompt, but let's check)
        "sig_pred_packet": 76,    # 75 + 1
        "sig_cdu_task": 80,       # 75 + 5 padding
        "sig_result": 32,
        "sig_octree_node": 24,
        "sig_aabb": 96
    }

    dut._log.info("Starting Type Width Verification...")
    
    failures = []

    for signal_name, expected_width in expected_widths.items():
        if not hasattr(dut, signal_name):
            dut._log.error(f"Signal {signal_name} not found in DUT")
            failures.append(f"{signal_name}: Not found")
            continue
            
        handle = getattr(dut, signal_name)
        actual_width = len(handle)
        
        if actual_width == expected_width:
            dut._log.info(f"[PASS] {signal_name}: {actual_width} bits")
        else:
            msg = f"[FAIL] {signal_name}: Expected {expected_width}, got {actual_width}"
            dut._log.error(msg)
            failures.append(msg)

    if failures:
        raise cocotb.result.TestFailure(f"Width verification failed: {', '.join(failures)}")
    else:
        dut._log.info("All type widths verified successfully!")
