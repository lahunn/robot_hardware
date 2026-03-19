// Implementation Stage: High-Performance Seamless Pipelining
// =============================================================================
// File: sphere_gen_top.sv
// Description: S-COPU SGU Top - Optimized for zero-bubble link transitions.
// =============================================================================

`timescale 1ns / 1ps

module sphere_gen_top
  import scopu_pkg::*, fixed_point_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_n_i,

  // Configuration Interface
  input logic        cfg_we_i,
  input logic [11:0] cfg_addr_i,
  input logic [31:0] cfg_wdata_i,

  // Input Stream (Joint Angles)
  input  logic          angles_valid_i,
  output logic          angles_ready_o,
  input  joint_angles_t angles_data_i,

  // Output Stream (Spheres)
  output logic                          sphere_valid_o,
  input  logic                          ready_i,
  output sphere_geo_t [PARALLELISM-1:0] sphere_data_o,
  output logic                          is_idle_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  localparam int SRAM_DATA_W = PARALLELISM * 64;

  // FK Engine Interface
  logic                           fk_pose_valid;
  logic                           fk_pose_ready;
  pose_t                          fk_pose_data;
  pose_t                          pose_q;
  logic        [  LINK_IDX_W-1:0] fk_link_id;
  logic                           fk_last_link;
  logic                           fk_is_idle;

  // Local Geometry SRAM Interface
  logic                           sram_read_req;
  logic        [  LINK_IDX_W-1:0] sram_link_id;
  logic        [ LLUT_ROW_W-1:0] sram_row_idx;
  logic        [ SRAM_DATA_W-1:0] sram_rdata;
  logic        [LLUT_COUNT_W-1:0] sram_count;
  logic                           sram_req_q;
  logic        [ PARALLELISM-1:0] mask_q;
  logic        [SPHERE_IDX_W-1:0] base_idx_q;

  // Flow Control
  logic        [ LLUT_ROW_W-1:0] current_row;
  logic        [SPHERE_IDX_W-1:0] global_sphere_cnt;
  logic                           ack_pending;
  logic                           ptrans_ready;

  // Parallel Transform Engine Outputs
  logic                           pt_valid_o;
  sphere_geo_t [ PARALLELISM-1:0] pt_spheres_o;

  // Temp for mask generation
  logic        [             6:0] mask_rem;

  // =========================================================================
  // Combinational Assignments
  // =========================================================================
  always_comb begin
    fk_pose_ready = 1'b0;
    sram_read_req = 1'b0;
    sram_link_id  = fk_link_id;
    sram_row_idx  = current_row;

    if (ptrans_ready) begin
      if (ack_pending) begin
        fk_pose_ready = 1'b1;
      end else if (fk_pose_valid) begin
        if (sram_count == 0) fk_pose_ready = 1'b1;
        else sram_read_req = 1'b1;
      end
    end
  end

  always_comb begin
    sphere_valid_o = pt_valid_o;
  end

  always_comb begin
    sphere_data_o = pt_spheres_o;
  end

  always_comb begin
    is_idle_o = fk_is_idle && !sram_read_req && !sram_req_q && !pt_valid_o;
  end

  always_comb begin
    mask_rem = 7'(sram_count) - 7'(current_row << $clog2(PARALLELISM));
  end

  // =========================================================================
  // Sequential Logic (One variable per block)
  // =========================================================================

  // --- current_row ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      current_row <= '0;
    end else if (!soft_rst_n_i) begin
      current_row <= '0;
    end else if (ptrans_ready) begin
      if (ack_pending) begin
        current_row <= '0;
      end else if (sram_read_req) begin
        if (current_row != LLUT_ROW_W'((sram_count - LLUT_COUNT_W'(1)) >> $clog2(PARALLELISM))) begin
          current_row <= current_row + LLUT_ROW_W'(1);
        end
      end else if (fk_pose_valid && fk_pose_ready) begin
        current_row <= '0;
      end
    end
  end

  // --- ack_pending ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ack_pending <= 1'b0;
    end else if (!soft_rst_n_i) begin
      ack_pending <= 1'b0;
    end else if (ptrans_ready) begin
      if (ack_pending) begin
        ack_pending <= 1'b0;
      end else if (sram_read_req && (current_row == LLUT_ROW_W'((sram_count - LLUT_COUNT_W'(1)) >> $clog2(PARALLELISM)))) begin
        ack_pending <= 1'b1;
      end
    end
  end

  // --- base_idx_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      base_idx_q <= '0;
    end else if (!soft_rst_n_i) begin
      base_idx_q <= '0;
    end else if (ptrans_ready) begin
      if ((sram_read_req && fk_link_id == 0 && current_row == 0) ||
          (fk_pose_valid && fk_pose_ready && fk_link_id == 0 && sram_count == 0)) begin
        if (sram_read_req) base_idx_q <= 0;
      end else if (sram_read_req) begin
        base_idx_q <= global_sphere_cnt;
      end
    end
  end

  // --- global_sphere_cnt ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      global_sphere_cnt <= '0;
    end else if (!soft_rst_n_i) begin
      global_sphere_cnt <= '0;
    end else if (ptrans_ready) begin
      if ((sram_read_req && fk_link_id == 0 && current_row == 0) ||
          (fk_pose_valid && fk_pose_ready && fk_link_id == 0 && sram_count == 0)) begin
        if (sram_read_req) global_sphere_cnt <= SPHERE_IDX_W'(PARALLELISM);
        else global_sphere_cnt <= 0;
      end else if (sram_read_req) begin
        global_sphere_cnt <= global_sphere_cnt + SPHERE_IDX_W'(PARALLELISM);
      end
    end
  end

  // --- sram_req_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) sram_req_q <= 1'b0;
    else if (!soft_rst_n_i) sram_req_q <= 1'b0;
    else if (ptrans_ready) sram_req_q <= sram_read_req;
  end

  // --- pose_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) pose_q <= '0;
    else if (!soft_rst_n_i) pose_q <= '0;
    else if (ptrans_ready && sram_read_req) pose_q <= fk_pose_data;
  end

  // --- mask_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      mask_q <= '0;
    end else if (!soft_rst_n_i) begin
      mask_q <= '0;
    end else if (ptrans_ready && sram_read_req) begin
      for (int i = 0; i < PARALLELISM; i++) begin
        mask_q[i] <= (i < mask_rem);
      end
    end
  end

  // =========================================================================
  // Sub-module Instantiation
  // =========================================================================
  fk_engine u_fk_engine (
    .clk         (clk),
    .rst_n       (rst_n),
    .soft_rst_n_i(soft_rst_n_i),
    .valid_i     (angles_valid_i),
    .ready_o     (angles_ready_o),
    .angles_i    (angles_data_i),
    .cfg_we_i    (cfg_we_i),
    .cfg_addr_i  (cfg_addr_i),
    .cfg_wdata_i (cfg_wdata_i),
    .pose_valid_o(fk_pose_valid),
    .pose_ready_i(fk_pose_ready),
    .pose_data_o (fk_pose_data),
    .link_id_o   (fk_link_id),
    .last_link_o (fk_last_link),
    .is_idle_o   (fk_is_idle)
  );

  local_geom_sram u_local_geom_sram (
    .clk        (clk),
    .rst_n      (rst_n),
    .cfg_we_i   (cfg_we_i),
    .cfg_addr_i (cfg_addr_i),
    .cfg_wdata_i(cfg_wdata_i),
    .read_req_i (sram_read_req),
    .link_id_i  (sram_link_id),
    .row_idx_i  (sram_row_idx),
    .rdata_o    (sram_rdata),
    .count_o    (sram_count)
  );

  parallel_transform_engine u_parallel_transform_engine (
    .clk              (clk),
    .rst_n            (rst_n),
    .soft_rst_n_i     (soft_rst_n_i),
    .valid_i          (sram_req_q),
    .ready_i          (ready_i),
    .ready_o          (ptrans_ready),
    .pose_i           (pose_q),
    .local_spheres_i  (sram_rdata),
    .valid_mask_i     (mask_q),
    .base_sphere_idx_i(base_idx_q),
    .valid_o          (pt_valid_o),
    .spheres_o        (pt_spheres_o)
  );

endmodule
