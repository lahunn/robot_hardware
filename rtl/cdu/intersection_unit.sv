// Implementation Stage: Functional
// =============================================================================
// File: intersection_unit.sv
// Description: Sphere-AABB Intersection Math Pipeline (2-Stage)
// Project: S-COPU Hardware Accelerator
// Notes:
// - Computes sphere-box closest point and distance squared.
// - Uses Q2.14 fixed-point for coordinates.
// - Follows Arvo's Algorithm (closest point on AABB).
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

  // Pipeline Stage 2: Squared Distance & Comparison
  logic signed [33:0] dx2, dy2, dz2;
  logic signed [33:0] dist_sq;
  logic signed [33:0] r2_ext;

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
  // Combinational Assignments
  // =========================================================================
  always_comb begin
    dx2 = s1_dx * s1_dx;
  end

  always_comb begin
    dy2 = s1_dy * s1_dy;
  end

  always_comb begin
    dz2 = s1_dz * s1_dz;
  end

  always_comb begin
    dist_sq = dx2 + dy2 + dz2;
  end

  always_comb begin
    r2_ext = 34'($signed(s1_r2)) <<< 14;
  end

  // =========================================================================
  // Stage 1: Clamping & Delta Calculation
  // =========================================================================

  // --- s1_dx ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) s1_dx <= '0;
    else s1_dx <= clamp_dist(sphere_cx, aabb_i.min_x, aabb_i.max_x);
  end

  // --- s1_dy ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) s1_dy <= '0;
    else s1_dy <= clamp_dist(sphere_cy, aabb_i.min_y, aabb_i.max_y);
  end

  // --- s1_dz ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) s1_dz <= '0;
    else s1_dz <= clamp_dist(sphere_cz, aabb_i.min_z, aabb_i.max_z);
  end

  // --- s1_r2 ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) s1_r2 <= '0;
    else s1_r2 <= sphere_r2;
  end

  // --- s1_valid ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) s1_valid <= 1'b0;
    else s1_valid <= start_i;
  end

  // =========================================================================
  // Stage 2: Output Comparison & Result
  // =========================================================================

  // --- done_o ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) done_o <= 1'b0;
    else done_o <= s1_valid;
  end

  // --- intersect_o ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) intersect_o <= 1'b0;
    else intersect_o <= s1_valid && (dist_sq <= r2_ext);
  end

endmodule
