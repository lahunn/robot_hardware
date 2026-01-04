// =============================================================================
// File: parallel_transform_engine.sv
// Description: 4-lane parallel sphere position transformation (R*c_local + t)
//              Takes 4 local spheres (64-bit packed) and a Pose, outputs 4 global spheres.
// =============================================================================

`timescale 1ns / 1ps

module parallel_transform_engine
  import scopu_pkg::*, fixed_point_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // Input Interface
  input logic                     valid_i,
  input pose_t                    pose_i,
  input logic  [           255:0] local_spheres_i,   // 4x 64-bit {cx, cy, cz, r2}
  input logic  [             3:0] valid_mask_i,      // Which lanes are valid
  input logic  [SPHERE_IDX_W-1:0] base_sphere_idx_i, // Base index for the first sphere in this batch

  // Output Interface
  output logic                          valid_o,
  output sphere_geo_t [PARALLELISM-1:0] spheres_o
);

  // -------------------------------------------------------------------------
  // Unpack Input
  // -------------------------------------------------------------------------
  typedef struct packed {
    fp16_q214_t cx;
    fp16_q214_t cy;
    fp16_q214_t cz;
    fp16_q214_t radius_sq;
  } local_sphere_t;

  local_sphere_t [3:0] local_spheres;
  assign local_spheres = local_spheres_i;

  // -------------------------------------------------------------------------
  // Pipeline Stage 1: Transform Logic (Placeholder / Simplified)
  // -------------------------------------------------------------------------
  // Real implementation would do matrix multiplication here.
  // For now, we just pass through or do simple add.

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      valid_o   <= 1'b0;
      spheres_o <= '0;
    end else begin
      valid_o <= valid_i;

      for (int i = 0; i < PARALLELISM; i++) begin
        if (valid_mask_i[i]) begin
          // Placeholder Transform: Global = Local + Translation (Ignore Rotation for now)
          // Using sat_add16 from fixed_point_pkg
          spheres_o[i].cx         <= sat_add16(local_spheres[i].cx, pose_i.tx);
          spheres_o[i].cy         <= sat_add16(local_spheres[i].cy, pose_i.ty);
          spheres_o[i].cz         <= sat_add16(local_spheres[i].cz, pose_i.tz);

          spheres_o[i].radius_sq  <= local_spheres[i].radius_sq;
          spheres_o[i].link_id    <= pose_i.link_id;
          spheres_o[i].sphere_idx <= base_sphere_idx_i + i;
          spheres_o[i].valid      <= 1'b1;
        end else begin
          spheres_o[i]       <= '0;  // Clear invalid lanes
          spheres_o[i].valid <= 1'b0;
        end
      end
    end
  end

endmodule
