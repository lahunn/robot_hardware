// Implementation Stage: Functional
// =============================================================================
// File: robot_params_pkg.sv
// Description: Fixed URDF parameters for the FK engine.
// =============================================================================

`timescale 1ns / 1ps

package robot_params_pkg;

  import scopu_pkg::*;

  localparam int FIXED_LINK_COUNT = 8;

  localparam llut_entry_t FIXED_LLUT[FIXED_LINK_COUNT] = '{
      '{count: 5'd3, start_row: 3'd0},  // Hardware Link 0 (Pose 0 = Link 1): 3 spheres
      '{count: 5'd4, start_row: 3'd1},  // Hardware Link 1 (Pose 1 = Link 2): 4 spheres
      '{count: 5'd3, start_row: 3'd2},  // Hardware Link 2 (Pose 2 = Link 3): 3 spheres
      '{count: 5'd5, start_row: 3'd3},  // Hardware Link 3 (Pose 3 = Link 4): 5 spheres (Row 3, 4)
      '{count: 5'd3, start_row: 3'd5},  // Hardware Link 4 (Pose 4 = Link 5): 3 spheres
      '{count: 5'd4, start_row: 3'd6},  // Hardware Link 5 (Pose 5 = Link 6): 4 spheres
      '{count: 5'd0, start_row: 3'd0},  // Hardware Link 6 (Pose 6 = Link 7): 0 spheres
      '{count: 5'd0, start_row: 3'd0}   // Padding
  };

  localparam int FIXED_GEOM_ROW_COUNT = 7;
  localparam logic [255:0] FIXED_GEOM_DATA[FIXED_GEOM_ROW_COUNT] = '{
      // Row 0 (Link 1: 3 spheres)
      {64'd0, 16'sh0076, 16'sh0b85, 16'shff33, 16'sh0000, 16'sh005c, 16'sh0666, 16'shff33, 16'sh0000, 16'sh0076, 16'sh0000, 16'sh0000, 16'sh0000},
      // Row 1 (Link 2: 4 spheres)
      {16'sh0076, 16'sh0000, 16'sh0b85, 16'sh0000, 16'sh005c, 16'sh01ec, 16'sh0666, 16'sh0000, 16'sh005c, 16'sh03d7, 16'sh0147, 16'sh0000, 16'sh0076, 16'sh0000, 16'sh0000, 16'sh0000},
      // Row 2 (Link 3: 3 spheres)
      {64'd0, 16'sh005c, 16'sh0e14, 16'sh0333, 16'sh0000, 16'sh005c, 16'sh0a3d, 16'sh03d7, 16'sh0000, 16'sh0076, 16'sh051e, 16'sh0000, 16'sh0000},
      // Row 3 (Link 4: Spheres 0-3)
      {16'sh0045, 16'sh01ec, 16'sh070a, 16'sh0000, 16'sh0045, 16'sh0333, 16'sh047a, 16'sh0000, 16'sh005c, 16'sh0333, 16'sh0000, 16'sh0000, 16'sh0076, 16'sh0000, 16'sh0000, 16'sh0000},
      // Row 4 (Link 4: Sphere 4)
      {192'd0, 16'sh005c, 16'sh0041, 16'sh0999, 16'sh0000},
      // Row 5 (Link 5: 3 spheres)
      {64'd0, 16'sh0032, 16'sh0851, 16'sh051e, 16'sh0000, 16'sh0045, 16'sh047a, 16'sh01eb, 16'sh0000, 16'sh0076, 16'sh0147, 16'sh0000, 16'sh0000},
      // Row 6 (Link 6: Spheres 0-3)
      {16'sh0050, 16'sh03d7, 16'sh051e, 16'sh0000, 16'sh0045, 16'sh04cc, 16'shfd70, 16'sh0000, 16'sh0076, 16'sh0333, 16'sh0000, 16'sh0000, 16'sh0045, 16'sh0000, 16'sh0000, 16'sh0000}
  };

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
