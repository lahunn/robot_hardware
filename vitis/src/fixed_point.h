#ifndef FIXED_POINT_H
#define FIXED_POINT_H

#include <stdint.h>

/**
 * Converts float to signed 16-bit Q2.14 format (fp16_q214_t).
 * Range: [-2.0, 2.0)
 */
uint16_t float_to_q2_14(float val);

/**
 * Converts float to signed 16-bit Q3.13 format (fp16_q313_t).
 * Range: [-4.0, 4.0)
 */
uint16_t float_to_q3_13(float val);

/**
 * Packs sas_motion_config_t (256-bit / 8 words):
 * [255:240] motion_id
 * [239:224] pose_count
 * [223:112] step_delta (7x16-bit)
 * [111:0]   start_pose (7x16-bit)
 * 
 * words: Output array of at least 8 uint32_t.
 */
void pack_sas_motion_config(uint16_t motion_id, uint16_t pose_count, 
                            const float* start_pose, const float* step_delta,
                            uint32_t* words);

/**
 * Packs llut_entry_t: {count, start_row}.
 */
uint32_t pack_llut_entry(uint8_t count, uint8_t start_row);

/**
 * Packs link_param_t (64-bit / 2 words).
 */
void pack_link_params(uint8_t rot_id, float tx, float ty, float tz,
                      uint8_t active, uint8_t is_last, uint8_t axis_type,
                      uint8_t joint_idx, uint8_t invert_axis,
                      uint32_t* words);

#endif // FIXED_POINT_H
