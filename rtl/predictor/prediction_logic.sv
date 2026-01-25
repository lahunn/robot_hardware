// Implementation Stage: Functional
// =============================================================================
// File: prediction_logic.sv
// Description: Implements ratio-based collision prediction.
//              Follows Spec 5.2.5.
// =============================================================================

`timescale 1ns / 1ps

module prediction_logic
  import scopu_pkg::*;
(
  input logic        [1:0] cfg_shift_i,
  input sphere_geo_t       sphere_i,
  input logic        [7:0] cht_data_i,

  output logic      is_potential_coll_o,
  output cdu_task_t task_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  localparam int CNT_WIDTH = 4;

  logic [CNT_WIDTH-1:0] cnt_coll;
  logic [CNT_WIDTH-1:0] cnt_noncoll;
  logic [CNT_WIDTH-1:0] threshold;

  // =========================================================================
  // Ratio-Based Collision Prediction Logic
  // =========================================================================

  always_comb begin
    cnt_coll = cht_data_i[2*CNT_WIDTH-1:CNT_WIDTH];
  end

  always_comb begin
    cnt_noncoll = cht_data_i[CNT_WIDTH-1:0];
  end

  always_comb begin
    threshold = cnt_noncoll >> cfg_shift_i;
  end

  always_comb begin
    is_potential_coll_o = (cnt_coll > threshold);
  end

  // =========================================================================
  // Task Construction (CDU Task Format)
  // =========================================================================
  always_comb begin
    task_o            = '0;
    task_o.cx         = sphere_i.cx;
    task_o.cy         = sphere_i.cy;
    task_o.cz         = sphere_i.cz;
    task_o.radius_sq  = sphere_i.radius_sq;
    task_o.sphere_idx = sphere_i.sphere_idx;
    task_o.link_id    = sphere_i.link_id;
    task_o.valid      = sphere_i.valid;
  end

endmodule
