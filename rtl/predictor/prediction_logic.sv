// Implementation Stage: Functional
// =============================================================================
// File: prediction_logic.sv
// Description: Decides whether to generate a CDU task based on CHT lookup.
// =============================================================================

`timescale 1ns / 1ps

module prediction_logic
  import scopu_pkg::*;
(
  input sphere_geo_t        sphere_i,
  input logic               cht_valid_i,
  input logic        [31:0] cht_data_i,   // Bitmask or Candidate ID from CHT

  output logic      task_valid_o,
  output cdu_task_t task_o
);

  // -------------------------------------------------------------------------
  // Decision Logic
  // -------------------------------------------------------------------------
  // Skeleton Policy:
  // 1. Sphere must be valid.
  // 2. CHT lookup must be valid.
  // 3. CHT data must indicate potential collision (non-zero).

  logic is_potential_collision;
  assign is_potential_collision = (cht_data_i != 32'd0);

  always_comb begin
    task_valid_o = sphere_i.valid && cht_valid_i && is_potential_collision;

    task_o       = '0;
    if (task_valid_o) begin
      task_o.valid      = 1'b1;
      task_o.link_id    = sphere_i.link_id;
      task_o.sphere_idx = sphere_i.sphere_idx;
      task_o.cx         = sphere_i.cx;
      task_o.cy         = sphere_i.cy;
      task_o.cz         = sphere_i.cz;
      task_o.radius_sq  = sphere_i.radius_sq;
      // Use padding to store candidate info (e.g., lower 5 bits of CHT data)
      // This assumes CDU knows how to interpret this.
      task_o._padding   = cht_data_i[4:0];
    end
  end

endmodule
