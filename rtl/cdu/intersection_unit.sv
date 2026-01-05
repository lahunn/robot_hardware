// Implementation Stage: Placeholder
// =============================================================================
// File: intersection_unit.sv
// Description: Sphere-AABB Intersection Math Pipeline
// Project: S-COPU Hardware Accelerator
// Notes:
// - Computes sphere-box closest point and distance
// - Uses Q2.14 fixed-point for coordinates
// - Imports scopu_pkg (aabb_t, fp16_q214_t) and fixed_point_pkg
// =============================================================================

`timescale 1ns / 1ps

module intersection_unit
  import scopu_pkg::*, fixed_point_pkg::*;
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

  // Placeholder: Always no intersection (Safe)
  // In real implementation, this would calculate the distance from sphere center
  // to the AABB and compare with radius squared.

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      done_o      <= 1'b0;
      intersect_o <= 1'b0;
    end else begin
      done_o      <= start_i;
      intersect_o <= 1'b0;  // Always safe for now
    end
  end

endmodule
