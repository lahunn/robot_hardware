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
  // FK Engine Interface
  logic                           fk_pose_valid;
  logic                           fk_pose_ready;
  pose_t                          fk_pose_data;
  pose_t                          pose_q;  // Latched pose to align with SRAM read latency
  logic        [             3:0] fk_link_id;
  logic                           fk_last_link;
  logic                           fk_is_idle;

  // Local Geometry SRAM Interface
  logic                           sram_read_req;
  logic        [             3:0] sram_link_id;
  logic        [             5:0] sram_row_idx;
  logic        [           255:0] sram_rdata;
  logic        [             5:0] sram_count;
  logic                           sram_req_q;
  logic        [             3:0] mask_q;
  logic        [SPHERE_IDX_W-1:0] base_idx_q;
  // logic                           last_link_q;

  // Flow Control
  logic        [             5:0] current_row;
  logic        [SPHERE_IDX_W-1:0] global_sphere_cnt;
  logic                           ack_pending;
  logic                           ptrans_ready;

  // Parallel Transform Engine Outputs
  logic                           pt_valid_o;
  sphere_geo_t [ PARALLELISM-1:0] pt_spheres_o;

  // -------------------------------------------------------------------------
  // 1. Sub-modules
  // -------------------------------------------------------------------------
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

  // -------------------------------------------------------------------------
  // 2. Flow Control State Machine (Simplified for Throughput)
  // -------------------------------------------------------------------------

  // Combinational Control Logic
  always_comb begin
    fk_pose_ready = 1'b0;
    sram_read_req = 1'b0;
    sram_link_id  = fk_link_id;
    sram_row_idx  = current_row;

    // Direct Ready Generation Logic
    if (ptrans_ready) begin
      if (ack_pending) begin
        // Delayed Ack
        fk_pose_ready = 1'b1;
      end else if (fk_pose_valid) begin
        if (sram_count == 0) begin
          fk_pose_ready = 1'b1;
        end else begin
          sram_read_req = 1'b1;
        end
      end
    end
  end

  // current_row
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      current_row <= '0;
    end else if (!soft_rst_n_i) begin
      current_row <= '0;
    end else if (ptrans_ready) begin
      if (ack_pending) begin
        current_row <= '0;
      end else if (sram_read_req) begin
        if (current_row != ((sram_count - 6'd1) >> 2)) begin
          current_row <= current_row + 6'd1;
        end
      end else if (fk_pose_valid && fk_pose_ready) begin
        current_row <= '0;
      end
    end
  end

  // ack_pending
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ack_pending <= 1'b0;
    end else if (!soft_rst_n_i) begin
      ack_pending <= 1'b0;
    end else if (ptrans_ready) begin
      if (ack_pending) begin
        ack_pending <= 1'b0;
      end else if (sram_read_req && (current_row == ((sram_count - 6'd1) >> 2))) begin
        ack_pending <= 1'b1;
      end
    end
  end

  // global sphere ID and base index
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      global_sphere_cnt <= '0;
      base_idx_q        <= '0;
    end else if (!soft_rst_n_i) begin
      global_sphere_cnt <= '0;
      base_idx_q        <= '0;
    end else if (ptrans_ready) begin
      if ((sram_read_req && fk_link_id == 4'd0 && current_row == '0) ||
          (fk_pose_valid && fk_pose_ready && fk_link_id == 4'd0 && sram_count == 0)) begin
        if (sram_read_req) begin
          base_idx_q        <= '0;
          global_sphere_cnt <= SPHERE_IDX_W'(4);
        end else begin
          global_sphere_cnt <= '0;
        end
      end else if (sram_read_req) begin
        base_idx_q        <= global_sphere_cnt;
        global_sphere_cnt <= global_sphere_cnt + SPHERE_IDX_W'(4);
      end
    end
  end

  // sram_req_q
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sram_req_q <= 1'b0;
    end else if (!soft_rst_n_i) begin
      sram_req_q <= 1'b0;
    end else if (ptrans_ready) begin
      sram_req_q <= sram_read_req;
    end
  end

  // pose latch
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      pose_q <= '0;
    end else if (!soft_rst_n_i) begin
      pose_q <= '0;
    end else if (ptrans_ready && sram_read_req) begin
      pose_q <= fk_pose_data;
      // $display("[SGU_TOP] T=%0t LATCH_POSE link=%0d | R=[%04h %04h %04h] T=(%04h,%04h,%04h)", $time,
      //          fk_pose_data.link_id, fk_pose_data.r00, fk_pose_data.r01, fk_pose_data.r02, fk_pose_data.tx,
      //          fk_pose_data.ty, fk_pose_data.tz);
    end
  end

  // // last_link flag
  // always_ff @(posedge clk or negedge rst_n) begin
  //   if (!rst_n) begin
  //     last_link_q <= 1'b0;
  //   end else if (!soft_rst_n_i) begin
  //     last_link_q <= 1'b0;
  //   end else if (ptrans_ready) begin
  //     last_link_q <= (sram_read_req && (current_row == ((sram_count - 6'd1) >> 2)) && fk_last_link)
  //                    || (fk_pose_ready && fk_last_link && (sram_count == 0));
  //   end
  // end

  // mask generation
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      mask_q <= '0;
    end else if (!soft_rst_n_i) begin
      mask_q <= '0;
    end else if (ptrans_ready && sram_read_req) begin
      logic [6:0] rem;
      rem = 7'(sram_count) - 7'(current_row << 2);
      if (rem >= 7'd4) mask_q <= 4'b1111;
      else if (rem == 7'd3) mask_q <= 4'b0111;
      else if (rem == 7'd2) mask_q <= 4'b0011;
      else if (rem == 7'd1) mask_q <= 4'b0001;
      else mask_q <= 4'b0000;
    end
  end

  // debug tracing
  // always_ff @(posedge clk) begin
  //   if (ptrans_ready && sram_read_req) begin
  //     $display("[SGU_TOP] T=%0t READ  link=%0d row=%0d/%0d mask=%b base=%0d last_row=%0b", $time, fk_link_id,
  //              current_row, ((sram_count - 6'd1) >> 2), mask_q, base_idx_q,
  //              (current_row == ((sram_count - 6'd1) >> 2)));
  //   end
  //   if (ptrans_ready && last_link_q) $display("[SGU_TOP] T=%0t LAST  link=%0d (issued last row)", $time, fk_link_id);
  //   if (ptrans_ready && fk_pose_ready)
  //     $display("[SGU_TOP] T=%0t ACK   link=%0d empty=%0b", $time, fk_link_id, (sram_count == 0));
  // end

  // -------------------------------------------------------------------------
  // 3. Parallel Transform Engine & EOF Pipeline
  // -------------------------------------------------------------------------

  parallel_transform_engine u_parallel_transform_engine (
    .clk              (clk),
    .rst_n            (rst_n),
    .soft_rst_n_i     (soft_rst_n_i),
    .valid_i          (sram_req_q),
    .ready_i          (ready_i),       // Downstream ready
    .ready_o          (ptrans_ready),  // New Upstream ready
    .pose_i           (pose_q),        // Latched pose aligned with SRAM data
    .local_spheres_i  (sram_rdata),
    .valid_mask_i     (mask_q),
    .base_sphere_idx_i(base_idx_q),
    .valid_o          (pt_valid_o),
    .spheres_o        (pt_spheres_o)
  );

  assign sphere_valid_o = pt_valid_o;
  assign sphere_data_o  = pt_spheres_o;

  // Global Idle: FK empty + No SRAM reads + No Output
  assign is_idle_o      = fk_is_idle && !sram_read_req && !sram_req_q && !pt_valid_o;

endmodule
