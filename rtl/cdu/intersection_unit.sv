// Implementation Stage: Functional
// =============================================================================
// File: intersection_unit.sv
// Description: Sphere-AABB Intersection Math Pipeline (3-Stage)
// Project: S-COPU Hardware Accelerator
// Notes:
// - Computes sphere-box closest point and distance squared.
// - Uses Q2.14 fixed-point for coordinates.
// - Follows Arvo's Algorithm (closest point on AABB).
// - Latency: 3 Cycles.
// =============================================================================

`timescale 1ns / 1ps

module intersection_unit
  import scopu_pkg::*;
(
  input  logic       clk,
  input  logic       rst_n,
  input  logic       start_i,
  input  fp16_q214_t sphere_cx,
  input  fp16_q214_t sphere_cy,
  input  fp16_q214_t sphere_cz,
  input  fp16_q214_t sphere_r2,
  input  aabb_t      aabb_i,
  output logic       done_o,
  output logic       intersect_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================

  // Pipeline Stage 1: Clamping & Delta Calculation
  fp16_q214_t s1_dx, s1_dy, s1_dz;
  fp16_q214_t s1_r2;
  logic       s1_valid;

  // Pipeline Stage 2: Squaring
  logic signed [33:0] s2_dx2, s2_dy2, s2_dz2;
  logic signed [33:0] s2_r2_ext;
  logic               s2_valid;

  // Pipeline Stage 3: Summation & Comparison
  logic signed [33:0] s3_dist_sq;
  logic signed [33:0] s3_r2_ext;
  logic               s3_valid;

  // =========================================================================
  // Helper Functions
  // =========================================================================
  function automatic fp16_q214_t clamp_dist(input fp16_q214_t c, input fp16_q214_t min_v, input fp16_q214_t max_v);
    fp16_q214_t p;
    if (c < min_v) p = min_v;
    else if (c > max_v) p = max_v;
    else p = c;
    return c - p;
  endfunction

  // =========================================================================
  // Stage 1: Clamping & Delta Calculation
  // =========================================================================

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s1_dx    <= '0;
      s1_dy    <= '0;
      s1_dz    <= '0;
      s1_r2    <= '0;
      s1_valid <= 1'b0;
    end else begin
      s1_dx    <= clamp_dist(sphere_cx, aabb_i.min_x, aabb_i.max_x);
      s1_dy    <= clamp_dist(sphere_cy, aabb_i.min_y, aabb_i.max_y);
      s1_dz    <= clamp_dist(sphere_cz, aabb_i.min_z, aabb_i.max_z);
      s1_r2    <= sphere_r2;
      s1_valid <= start_i;
    end
  end

  // =========================================================================
  // Stage 2: Squaring
  // =========================================================================

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s2_dx2    <= '0;
      s2_dy2    <= '0;
      s2_dz2    <= '0;
      s2_r2_ext <= '0;
      s2_valid  <= 1'b0;
    end else begin
      s2_dx2    <= s1_dx * s1_dx;
      s2_dy2    <= s1_dy * s1_dy;
      s2_dz2    <= s1_dz * s1_dz;
      s2_r2_ext <= 34'($signed(s1_r2)) <<< 14;
      s2_valid  <= s1_valid;
    end
  end

  // =========================================================================
  // Stage 3: Summation & Comparison
  // =========================================================================

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      done_o      <= 1'b0;
      intersect_o <= 1'b0;
    end else begin
      done_o      <= s2_valid;
      intersect_o <= s2_valid && ((s2_dx2 + s2_dy2 + s2_dz2) <= s2_r2_ext);
    end
  end

endmodule
