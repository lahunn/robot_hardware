#include "fixed_point.h"
#include <math.h>

uint16_t float_to_q2_14(float val) {
    float limit = 2.0f;
    float resolution = 1.0f / (1 << 14);
    if (val < -limit) val = -limit;
    if (val > limit - resolution) val = limit - resolution;
    
    int16_t int_val = (int16_t)(val * (1 << 14));
    return (uint16_t)int_val;
}

uint16_t float_to_q3_13(float val) {
    float limit = 4.0f;
    float resolution = 1.0f / (1 << 13);
    if (val < -limit) val = -limit;
    if (val > limit - resolution) val = limit - resolution;
    
    int16_t int_val = (int16_t)(val * (1 << 13));
    return (uint16_t)int_val;
}

void pack_sas_motion_config(uint16_t motion_id, uint16_t pose_count, 
                            const float* start_pose, const float* step_delta,
                            uint32_t* words) {
    // 256 bits total. We'll build words carefully.
    // 7x16 bits = 112 bits for start_pose and step_delta each.
    
    uint16_t q_start[7];
    uint16_t q_delta[7];
    for (int i = 0; i < 7; i++) {
        q_start[i] = float_to_q3_13(start_pose[i]);
        q_delta[i] = float_to_q3_13(step_delta[i]);
    }

    // word 0: start[1:0] (32 bits)
    words[0] = (uint32_t)q_start[0] | ((uint32_t)q_start[1] << 16);
    // word 1: start[3:2]
    words[1] = (uint32_t)q_start[2] | ((uint32_t)q_start[3] << 16);
    // word 2: start[5:4]
    words[2] = (uint32_t)q_start[4] | ((uint32_t)q_start[5] << 16);
    // word 3: delta[0] (low 16) | start[6] (high 16)
    words[3] = (uint32_t)q_start[6] | ((uint32_t)q_delta[0] << 16);
    // word 4: delta[2:1]
    words[4] = (uint32_t)q_delta[1] | ((uint32_t)q_delta[2] << 16);
    // word 5: delta[4:3]
    words[5] = (uint32_t)q_delta[3] | ((uint32_t)q_delta[4] << 16);
    // word 6: delta[6:5]
    words[6] = (uint32_t)q_delta[5] | ((uint32_t)q_delta[6] << 16);
    // word 7: pose_count (low 16) | motion_id (high 16)
    words[7] = (uint32_t)pose_count | ((uint32_t)motion_id << 16);
}

uint32_t pack_llut_entry(uint8_t count, uint8_t start_row) {
    // LLUT_COUNT_W=5, LLUT_ROW_W=3 (from config.py)
    return (((uint32_t)count & 0x1F) << 3) | ((uint32_t)start_row & 0x07);
}

void pack_link_params(uint8_t rot_id, float tx, float ty, float tz,
                      uint8_t active, uint8_t is_last, uint8_t axis_type,
                      uint8_t joint_idx, uint8_t invert_axis,
                      uint32_t* words) {
    uint16_t qtx = float_to_q2_14(tx);
    uint16_t qty = float_to_q2_14(ty);
    uint16_t qtz = float_to_q2_14(tz);

    // [60:56] rot_id
    // [55:40] tx
    // [39:24] ty
    // [23:8]  tz
    // [7] active, [6] is_last, [5:4] axis_type, [3:1] joint_idx, [0] invert_axis
    
    uint64_t raw = 0;
    raw |= (uint64_t)(invert_axis & 0x1);
    raw |= (uint64_t)(joint_idx & 0x7) << 1;
    raw |= (uint64_t)(axis_type & 0x3) << 4;
    raw |= (uint64_t)(is_last & 0x1) << 6;
    raw |= (uint64_t)(active & 0x1) << 7;
    raw |= (uint64_t)qtz << 8;
    raw |= (uint64_t)qty << 24;
    raw |= (uint64_t)qtx << 40;
    raw |= (uint64_t)(rot_id & 0x1F) << 56;

    words[0] = (uint32_t)(raw & 0xFFFFFFFF);
    words[1] = (uint32_t)(raw >> 32);
}
