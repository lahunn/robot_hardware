// Implementation Stage: Functional
// =============================================================================
// File: robot_params_pkg.sv
// Description: Fixed URDF parameters for the FK engine.
// =============================================================================

`timescale 1ns / 1ps

package robot_params_pkg;

  import scopu_pkg::*;

  localparam int FIXED_LINK_COUNT = 8;

  localparam link_param_t FIXED_LINK_PARAMS[FIXED_LINK_COUNT] = '{
    // Link 0 (Joint 1)
    '{_padding: 3'd0, rot_id: 5'd0,  tx: 16'sh0000, ty: 16'sh0000, tz: 16'sh099a, active: 1'b1, is_last: 1'b0, axis_type: AXIS_Z,     joint_idx: 3'd0, invert_axis: 1'b0},
    // Link 1 (Joint 2)
    '{_padding: 3'd0, rot_id: 5'd12, tx: 16'sh0000, ty: 16'sh0000, tz: 16'sh0c29, active: 1'b1, is_last: 1'b0, axis_type: AXIS_Z,     joint_idx: 3'd1, invert_axis: 1'b0},
    // Link 2 (Joint 3)
    '{_padding: 3'd0, rot_id: 5'd12, tx: 16'sh0000, ty: 16'sh0d71, tz: 16'sh0000, active: 1'b1, is_last: 1'b0, axis_type: AXIS_Z,     joint_idx: 3'd2, invert_axis: 1'b0},
    // Link 3 (Joint 4)
    '{_padding: 3'd0, rot_id: 5'd1,  tx: 16'sh0000, ty: 16'sh0000, tz: 16'sh0c29, active: 1'b1, is_last: 1'b0, axis_type: AXIS_Z,     joint_idx: 3'd3, invert_axis: 1'b0},
    // Link 4 (Joint 5)
    '{_padding: 3'd0, rot_id: 5'd12, tx: 16'sh0000, ty: 16'sh0d71, tz: 16'sh0000, active: 1'b1, is_last: 1'b0, axis_type: AXIS_Z,     joint_idx: 3'd4, invert_axis: 1'b0},
    // Link 5 (Joint 6)
    '{_padding: 3'd0, rot_id: 5'd1,  tx: 16'sh0000, ty: 16'sh03e3, tz: 16'sh0c29, active: 1'b1, is_last: 1'b0, axis_type: AXIS_Z,     joint_idx: 3'd5, invert_axis: 1'b0},
    // Link 6 (Joint 7)
    '{_padding: 3'd0, rot_id: 5'd12, tx: 16'sh0000, ty: 16'sh052f, tz: 16'sh03e3, active: 1'b1, is_last: 1'b1, axis_type: AXIS_Z,     joint_idx: 3'd6, invert_axis: 1'b0},
    // Padding 7
    '{_padding: 3'd0, rot_id: 5'd0,  tx: '0,         ty: '0,         tz: '0,         active: 1'b0, is_last: 1'b0, axis_type: AXIS_FIXED, joint_idx: '0,       invert_axis: 1'b0}
  };

endpackage
