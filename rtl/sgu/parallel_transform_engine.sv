// Implementation Stage: Optimized 3-Stage Pipeline
// =============================================================================
// File: parallel_transform_engine.sv
// Description: 4-lane SIMD transformation engine (P_world = R * P_local + t)
//              Features 3 pipeline stages for 800MHz timing closure.
//              Fully stallable using ready_i.
// =============================================================================

`timescale 1ns / 1ps

module parallel_transform_engine
  import scopu_pkg::*, fixed_point_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_n_i,

  // Input Interface
  input  logic                       valid_i,
  input  logic                       ready_i,
  output logic                       ready_o,           // Upstream backpressure
  input  pose_t                      pose_i,
  input  logic  [PARALLELISM*64-1:0] local_spheres_i,   // 4x 64-bit {r2, cz, cy, cx}
  input  logic  [   PARALLELISM-1:0] valid_mask_i,
  input  logic  [  SPHERE_IDX_W-1:0] base_sphere_idx_i,

  // Output Interface
  output logic                          valid_o,
  output sphere_geo_t [PARALLELISM-1:0] spheres_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  sgu_local_sphere_t [ PARALLELISM-1:0] local_spheres;

  // Pipeline Stage 1
  logic signed       [            31:0] mul_x         [PARALLELISM-1:0] [2:0];
  logic signed       [            31:0] mul_y         [PARALLELISM-1:0] [2:0];
  logic signed       [            31:0] mul_z         [PARALLELISM-1:0] [2:0];
  logic              [ PARALLELISM-1:0] v_s1;
  logic              [SPHERE_IDX_W-1:0] base_idx_s1;
  pose_min_t                            pose_s1;
  fp16_q214_t        [ PARALLELISM-1:0] r2_s1;

  // Pipeline Stage 2
  logic signed       [            31:0] rot_x_s2      [PARALLELISM-1:0];
  logic signed       [            31:0] rot_y_s2      [PARALLELISM-1:0];
  logic signed       [            31:0] rot_z_s2      [PARALLELISM-1:0];
  logic              [ PARALLELISM-1:0] v_s2;
  logic              [SPHERE_IDX_W-1:0] base_idx_s2;
  pose_min_t                            pose_s2;
  fp16_q214_t        [ PARALLELISM-1:0] r2_s2;

  // Intermediate for Stage 3
  logic signed       [            15:0] res_x         [PARALLELISM-1:0];
  logic signed       [            15:0] res_y         [PARALLELISM-1:0];
  logic signed       [            15:0] res_z         [PARALLELISM-1:0];

  // =========================================================================
  // Combinational Assignments
  // =========================================================================
  always_comb begin
    ready_o = ready_i;
  end

  always_comb begin
    local_spheres = local_spheres_i;
  end

  // --- Intermediate Component Calculation ---
  always_comb begin
    for (int i = 0; i < PARALLELISM; i++) begin
      res_x[i] = 16'((rot_x_s2[i] >>> 14)) + pose_s2.tx;
    end
  end

  always_comb begin
    for (int i = 0; i < PARALLELISM; i++) begin
      res_y[i] = 16'((rot_y_s2[i] >>> 14)) + pose_s2.ty;
    end
  end

  always_comb begin
    for (int i = 0; i < PARALLELISM; i++) begin
      res_z[i] = 16'((rot_z_s2[i] >>> 14)) + pose_s2.tz;
    end
  end

  // =========================================================================
  // Stage 1: Multiplication
  // =========================================================================

  // --- v_s1 ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) v_s1 <= '0;
    else if (!soft_rst_n_i) v_s1 <= '0;
    else if (ready_i) v_s1 <= valid_mask_i & {PARALLELISM{valid_i}};
  end

  // --- base_idx_s1 ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) base_idx_s1 <= '0;
    else if (!soft_rst_n_i) base_idx_s1 <= '0;
    else if (ready_i) base_idx_s1 <= base_sphere_idx_i;
  end

  // --- pose_s1 ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) pose_s1 <= '{default: '0};
    else if (!soft_rst_n_i) pose_s1 <= '{default: '0};
    else if (ready_i) pose_s1 <= '{tx: pose_i.tx, ty: pose_i.ty, tz: pose_i.tz, link_id: pose_i.link_id};
  end

  // --- mul_x, mul_y, mul_z, r2_s1 ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      r2_s1 <= '{default: '0};
      for (int i = 0; i < PARALLELISM; i++)
      for (int j = 0; j < 3; j++) begin
        mul_x[i][j] <= '0;
        mul_y[i][j] <= '0;
        mul_z[i][j] <= '0;
      end
    end else if (!soft_rst_n_i) begin
      r2_s1 <= '{default: '0};
      for (int i = 0; i < PARALLELISM; i++)
      for (int j = 0; j < 3; j++) begin
        mul_x[i][j] <= '0;
        mul_y[i][j] <= '0;
        mul_z[i][j] <= '0;
      end
    end else if (ready_i) begin
      for (int i = 0; i < PARALLELISM; i++) begin
        r2_s1[i]    <= local_spheres[i].r2;
        mul_x[i][0] <= pose_i.r00 * local_spheres[i].cx;
        mul_x[i][1] <= pose_i.r01 * local_spheres[i].cy;
        mul_x[i][2] <= pose_i.r02 * local_spheres[i].cz;
        mul_y[i][0] <= pose_i.r10 * local_spheres[i].cx;
        mul_y[i][1] <= pose_i.r11 * local_spheres[i].cy;
        mul_y[i][2] <= pose_i.r12 * local_spheres[i].cz;
        mul_z[i][0] <= pose_i.r20 * local_spheres[i].cx;
        mul_z[i][1] <= pose_i.r21 * local_spheres[i].cy;
        mul_z[i][2] <= pose_i.r22 * local_spheres[i].cz;
      end
    end
  end

  // =========================================================================
  // Stage 2: Summation
  // =========================================================================

  // --- v_s2 ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) v_s2 <= '0;
    else if (!soft_rst_n_i) v_s2 <= '0;
    else if (ready_i) v_s2 <= v_s1;
  end

  // --- base_idx_s2 ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) base_idx_s2 <= '0;
    else if (!soft_rst_n_i) base_idx_s2 <= '0;
    else if (ready_i) base_idx_s2 <= base_idx_s1;
  end

  // --- pose_s2 ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) pose_s2 <= '{default: '0};
    else if (!soft_rst_n_i) pose_s2 <= '{default: '0};
    else if (ready_i) pose_s2 <= pose_s1;
  end

  // --- r2_s2 ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) r2_s2 <= '{default: '0};
    else if (!soft_rst_n_i) r2_s2 <= '{default: '0};
    else if (ready_i) r2_s2 <= r2_s1;
  end

  // --- rot_x_s2, rot_y_s2, rot_z_s2 ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int i = 0; i < PARALLELISM; i++) begin
        rot_x_s2[i] <= '0;
        rot_y_s2[i] <= '0;
        rot_z_s2[i] <= '0;
      end
    end else if (!soft_rst_n_i) begin
      for (int i = 0; i < PARALLELISM; i++) begin
        rot_x_s2[i] <= '0;
        rot_y_s2[i] <= '0;
        rot_z_s2[i] <= '0;
      end
    end else if (ready_i) begin
      for (int i = 0; i < PARALLELISM; i++) begin
        rot_x_s2[i] <= mul_x[i][0] + mul_x[i][1] + mul_x[i][2];
        rot_y_s2[i] <= mul_y[i][0] + mul_y[i][1] + mul_y[i][2];
        rot_z_s2[i] <= mul_z[i][0] + mul_z[i][1] + mul_z[i][2];
      end
    end
  end

  // =========================================================================
  // Stage 3: Translation & Rounding
  // =========================================================================

  // --- valid_o ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) valid_o <= 1'b0;
    else if (!soft_rst_n_i) valid_o <= 1'b0;
    else if (ready_i) valid_o <= |v_s2;
  end

  // --- spheres_o ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      spheres_o <= '{default: '0};
    end else if (!soft_rst_n_i) begin
      spheres_o <= '{default: '0};
    end else if (ready_i) begin
      for (int i = 0; i < PARALLELISM; i++) begin
        if (v_s2[i]) begin
          spheres_o[i].cx         <= res_x[i];
          spheres_o[i].cy         <= res_y[i];
          spheres_o[i].cz         <= res_z[i];
          spheres_o[i].radius_sq  <= r2_s2[i];
          spheres_o[i].sphere_idx <= base_idx_s2 + SPHERE_IDX_W'(i);
          spheres_o[i].link_id    <= pose_s2.link_id;
          spheres_o[i].valid      <= 1'b1;
        end else begin
          spheres_o[i] <= '{default: '0};
        end
      end
    end
  end

endmodule
