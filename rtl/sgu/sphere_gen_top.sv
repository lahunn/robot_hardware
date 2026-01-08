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
  output logic                          all_preds_done_o
);

  // -------------------------------------------------------------------------
  // Internal Signals
  // -------------------------------------------------------------------------
  logic                     fk_pose_valid;
  logic                     fk_pose_ready;
  pose_t                    fk_pose_data;
  logic [3:0]               fk_link_id;
  logic                     fk_last_link;

  logic                     sram_read_req;
  logic  [             3:0] sram_link_id;
  logic  [             5:0] sram_row_idx;
  logic  [           255:0] sram_rdata;
  logic  [             5:0] sram_count;

  logic                     sram_req_q;
  pose_t                    pose_q;
  logic  [             3:0] mask_q;
  logic  [SPHERE_IDX_W-1:0] base_idx_q;
  logic                     last_link_q;

  // -------------------------------------------------------------------------
  // 1. Sub-modules
  // -------------------------------------------------------------------------
  fk_engine u_fk_engine (
    .clk(clk), .rst_n(rst_n),
    .valid_i(angles_valid_i), .ready_o(angles_ready_o), .angles_i(angles_data_i),
    .cfg_we_i(cfg_we_i), .cfg_addr_i(cfg_addr_i), .cfg_wdata_i(cfg_wdata_i),
    .pose_valid_o(fk_pose_valid), .pose_ready_i(fk_pose_ready), .pose_data_o(fk_pose_data),
    .link_id_o(fk_link_id), .last_link_o(fk_last_link)
  );

  local_geom_sram u_local_geom_sram (
    .clk(clk), .rst_n(rst_n),
    .cfg_we_i(cfg_we_i), .cfg_addr_i(cfg_addr_i), .cfg_wdata_i(cfg_wdata_i),
    .read_req_i(sram_read_req), .link_id_i(sram_link_id), .row_idx_i(sram_row_idx),
    .rdata_o(sram_rdata), .count_o(sram_count)
  );

  // -------------------------------------------------------------------------
  // 2. Flow Control State Machine (Simplified for Throughput)
  // -------------------------------------------------------------------------
  typedef enum logic { IDLE, RUN } state_t;
  state_t state, next_state;
  logic [5:0] current_row;
  logic [SPHERE_IDX_W-1:0] global_sphere_cnt;

  always_comb begin
    next_state    = state;
    fk_pose_ready = 1'b0;
    sram_read_req = 1'b0;
    sram_link_id  = fk_link_id;
    sram_row_idx  = current_row;

    case (state)
      IDLE: begin
        if (fk_pose_valid && ready_i) next_state = RUN;
      end

      RUN: begin
        if (ready_i) begin
          if (sram_count == 0) begin
            fk_pose_ready = 1'b1;
            if (!fk_pose_valid) next_state = IDLE;
          end else begin
            sram_read_req = 1'b1;
            if (((current_row + 6'd1) << 2) >= sram_count) begin
              fk_pose_ready = 1'b1;
              if (!fk_pose_valid) next_state = IDLE;
            end
          end
        end
      end
      default: next_state = IDLE;
    endcase
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state             <= IDLE;
      current_row       <= '0;
      global_sphere_cnt <= '0;
      sram_req_q        <= 1'b0;
      pose_q            <= '0;
      mask_q            <= '0;
      base_idx_q        <= '0;
      last_link_q       <= 1'b0;
    end else if (ready_i) begin
      state <= next_state;
      
      if (state == IDLE && next_state == RUN && fk_link_id == 4'd0) begin
        global_sphere_cnt <= '0;
      end

      sram_req_q <= sram_read_req;
      last_link_q <= fk_pose_ready && fk_last_link;

      if (sram_read_req) begin
        logic [6:0] rem;
        pose_q      <= fk_pose_data;
        base_idx_q  <= global_sphere_cnt;
        rem = 7'(sram_count) - 7'(current_row << 2);
        if      (rem >= 7'd4) mask_q <= 4'b1111;
        else if (rem == 7'd3) mask_q <= 4'b0111;
        else if (rem == 7'd2) mask_q <= 4'b0011;
        else if (rem == 7'd1) mask_q <= 4'b0001;
        else                  mask_q <= 4'b0000;

        // Counter updates
        global_sphere_cnt <= global_sphere_cnt + SPHERE_IDX_W'(4);
        if (fk_pose_ready) current_row <= '0;
        else               current_row <= current_row + 6'd1;
      end else begin
        sram_req_q <= 1'b0;
        if (fk_pose_ready) current_row <= '0;
      end
    end
  end

  // -------------------------------------------------------------------------
  // 3. Parallel Transform Engine & EOF Pipeline
  // -------------------------------------------------------------------------
  logic pt_valid_o;
  sphere_geo_t [PARALLELISM-1:0] pt_spheres_o;

  parallel_transform_engine u_parallel_transform_engine (
    .clk(clk), .rst_n(rst_n),
    .valid_i(sram_req_q), .ready_i(ready_i), .pose_i(pose_q), .local_spheres_i(sram_rdata),
    .valid_mask_i(mask_q), .base_sphere_idx_i(base_idx_q),
    .valid_o(pt_valid_o), .spheres_o(pt_spheres_o)
  );

  assign sphere_valid_o = pt_valid_o;
  assign sphere_data_o  = pt_spheres_o;

  logic [2:0] eof_pipe;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      eof_pipe <= '0;
      all_preds_done_o <= 1'b0;
    end else if (ready_i) begin
      eof_pipe <= {eof_pipe[1:0], last_link_q};
      all_preds_done_o <= eof_pipe[2];
    end
  end

endmodule