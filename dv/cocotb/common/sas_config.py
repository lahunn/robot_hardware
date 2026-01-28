from math_utils import float_to_q3_13

def pack_sas_motion_config_int(motion_id, pose_count, start_pose_int, step_delta_int):
    """
    Packs SAS motion configuration from pre-converted fixed-point integers.
    
    Struct sas_motion_config_t (256 bits):
       [255:240] motion_id
       [239:224] pose_count
       [223:112] step_delta[6:0] * 16 (112 bits)
       [111:0]   start_pose[6:0] * 16 (112 bits)
       
    Args:
        motion_id (int): 16-bit
        pose_count (int): 16-bit
        start_pose_int (list): 7 integers (Q3.13)
        step_delta_int (list): 7 integers (Q3.13)
    """
    
    # Helper to pack 7x16-bit array into 112-bit integer
    # Assumes array index 0 is LSB side in the bitstream if packed {val[6], ... val[0]}?
    # Wait, SystemVerilog `joint_angles_t step_delta` usually packs as:
    # bit [111:0] step_delta;
    # step_delta[0] is bits [15:0] if mapped to array?
    # Actually, standard packing for `logic [6:0][15:0] val` puts index 6 at MSB.
    # So we iterate reversed.
    
    def pack_joints(joints):
        val = 0
        for angle in reversed(joints):
            val = (val << 16) | (angle & 0xFFFF)
        return val

    p_start = pack_joints(start_pose_int)
    p_delta = pack_joints(step_delta_int)

    full_val = (motion_id & 0xFFFF) << 240
    full_val |= (pose_count & 0xFFFF) << 224
    full_val |= (p_delta & ((1<<112)-1)) << 112
    full_val |= (p_start & ((1<<112)-1))

    return full_val

def pack_sas_motion_config_float(motion_id, pose_count, start_pose_float, step_delta_float):
    """
    Packs SAS motion configuration from floats (auto-converted to Q3.13).
    """
    start_int = [float_to_q3_13(x) for x in start_pose_float]
    delta_int = [float_to_q3_13(x) for x in step_delta_float]
    return pack_sas_motion_config_int(motion_id, pose_count, start_int, delta_int)

async def configure_sas_motion(bus, base_addr, motion_idx, motion_id_tag, pose_count, start_pose_float, step_delta_float):
    """
    Configures a SAS Motion slot via AXI/Generic Bus using FLOAT inputs.
    
    Args:
        bus: Bus driver instance
        base_addr: Base address of SAS RAM (e.g. 0x4000)
        motion_idx: Index of the motion slot (0-15)
        motion_id_tag: The 16-bit ID tag for the motion
        pose_count: Number of poses
        start_pose_float: List of 7 floats
        step_delta_float: List of 7 floats
    """
    packed_val = pack_sas_motion_config_float(motion_id_tag, pose_count, start_pose_float, step_delta_float)
    
    # Calculate byte address for this slot
    # Each slot is 32 bytes (256 bits)
    slot_addr = base_addr + (motion_idx * 32)
    
    # Write 8 words (32-bit each)
    for i in range(8):
        word_val = (packed_val >> (i * 32)) & 0xFFFFFFFF
        addr = slot_addr + (i * 4)
        
        try:
            await bus.write(addr, word_val.to_bytes(4, "little"))
        except TypeError:
            await bus.write(addr, word_val)

async def configure_sas_motion_int(bus, base_addr, motion_idx, motion_id_tag, pose_count, start_pose_int, step_delta_int):
    """
    Configures a SAS Motion slot via AXI/Generic Bus using RAW INTEGER inputs.
    
    Args:
        bus: Bus driver instance
        base_addr: Base address of SAS RAM (e.g. 0x4000)
        motion_idx: Index of the motion slot (0-15)
        motion_id_tag: The 16-bit ID tag for the motion
        pose_count: Number of poses
        start_pose_int: List of 7 integers (raw fixed point)
        step_delta_int: List of 7 integers (raw fixed point)
    """
    packed_val = pack_sas_motion_config_int(motion_id_tag, pose_count, start_pose_int, step_delta_int)
    
    # Calculate byte address for this slot
    # Each slot is 32 bytes (256 bits)
    slot_addr = base_addr + (motion_idx * 32)
    
    # Write 8 words (32-bit each)
    for i in range(8):
        word_val = (packed_val >> (i * 32)) & 0xFFFFFFFF
        addr = slot_addr + (i * 4)
        
        try:
            await bus.write(addr, word_val.to_bytes(4, "little"))
        except TypeError:
            await bus.write(addr, word_val)
