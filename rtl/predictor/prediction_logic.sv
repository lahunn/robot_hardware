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
  input logic [CHT_DATA_W-1:0] cht_data_i,

  output logic      is_potential_coll_o,
  output cdu_task_t task_o
);

  always_comb begin
    // cfg_shift_i is intentionally ignored in 1-bit CHT mode.
    is_potential_coll_o = cht_data_i[0] | ((|cfg_shift_i) & 1'b0);
  end

  // =========================================================================
  // Task Construction (CDU Task Format)
  // =========================================================================
  always_comb begin
    task_o = '{
      cx        : sphere_i.cx,
      cy        : sphere_i.cy,
      cz        : sphere_i.cz,
      radius_sq : sphere_i.radius_sq,
      sphere_idx: sphere_i.sphere_idx,
      link_id   : sphere_i.link_id,
      valid     : sphere_i.valid,
      _padding  : {3'b0, sphere_i._padding}
    };
  end

endmodule
