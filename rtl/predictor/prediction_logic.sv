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
  input  logic [1:0]        cfg_shift_i,  // Ratio parameter S (0, 1, 2, 3)
  input  sphere_geo_t       sphere_i,     // Current sphere geometry
  input  logic [7:0]        cht_data_i,   // [7:4] coll_cnt, [3:0] noncoll_cnt
  
  output logic              is_potential_coll_o,
  output cdu_task_t         task_o
);

  // -------------------------------------------------------------------------
  // 1. Ratio Comparison
  // -------------------------------------------------------------------------
  logic [3:0] cnt_coll;
  logic [3:0] cnt_noncoll;
  logic [3:0] threshold;

  assign cnt_coll    = cht_data_i[7:4];
  assign cnt_noncoll = cht_data_i[3:0];

  // Threshold = cnt_noncoll * S (where S = 1 >> cfg_shift_i)
  assign threshold   = cnt_noncoll >> cfg_shift_i;

  always_comb begin
    // Decision: Ratio-based check
    // If collisions > (non-collisions / 2^S), we predict a potential collision.
    // This allows high-confidence safe history to suppress rare collision noise.
    is_potential_coll_o = (cnt_coll > threshold);
  end

  // -------------------------------------------------------------------------
  // 2. Task Construction (Spec 5.3.2)
  // -------------------------------------------------------------------------
  always_comb begin
    task_o = '0;
    // Map sphere geometry to CDU task format
    task_o.cx         = sphere_i.cx;
    task_o.cy         = sphere_i.cy;
    task_o.cz         = sphere_i.cz;
    task_o.radius_sq  = sphere_i.radius_sq;
    task_o.sphere_idx = sphere_i.sphere_idx;
    task_o.link_id    = sphere_i.link_id;
    // The valid bit is handled by the Packer/Serializer in the subsystem
    task_o.valid      = sphere_i.valid; 
  end

endmodule
