// Implementation Stage: Functional
// =============================================================================
// File: sphere_gen_top.sv
// Description: Sphere Generation Unit Top Level (FK + Parallel Transform)
//              Integrates FK Engine, Local Geom SRAM, and Parallel Transform Engine.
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
  input  logic                          ready_i, // Back-pressure from Predictor
  output sphere_geo_t [PARALLELISM-1:0] sphere_data_o,
  output logic                          all_preds_done_o
);

  // -------------------------------------------------------------------------
  // Internal Signals
  // -------------------------------------------------------------------------

  // FK Engine Interface
  logic                     fk_pose_valid;
  logic                     fk_pose_ready;
  pose_t                    fk_pose_data;
  logic [3:0]               fk_link_id;
  logic                     fk_last_link;

  // SRAM Interface
  logic                     sram_read_req;
  logic  [             3:0] sram_link_id;
  logic  [             5:0] sram_row_idx;
  logic  [           255:0] sram_rdata;
  logic  [             5:0] sram_count;

  // Parallel Transform Interface
  logic                     pt_valid_in;
  pose_t                    pt_pose_in;
  logic  [           255:0] pt_spheres_in;
  logic  [             3:0] pt_mask_in;
  logic  [SPHERE_IDX_W-1:0] pt_base_idx_in;

  // Pipeline Registers for SRAM Latency Compensation
  // Stage 1: Request -> Data Available
  logic                     sram_req_d1;
  pose_t                    pose_d1;
  logic  [             3:0] mask_d1;
  logic  [SPHERE_IDX_W-1:0] base_idx_d1;

  // -------------------------------------------------------------------------
  // 1. FK Engine Instance
  // -------------------------------------------------------------------------
  fk_engine u_fk_engine (
    .clk     (clk),
    .rst_n   (rst_n),
    .valid_i (angles_valid_i),
    .ready_o (angles_ready_o),
    .angles_i(angles_data_i),

    // Config Interface
    .cfg_we_i   (cfg_we_i),
    .cfg_addr_i (cfg_addr_i),
    .cfg_wdata_i(cfg_wdata_i),

    .pose_valid_o(fk_pose_valid),
    .pose_ready_i(fk_pose_ready),
    .pose_data_o (fk_pose_data),
    .link_id_o   (fk_link_id),
    .last_link_o (fk_last_link)
  );

  // -------------------------------------------------------------------------
  // 2. Local Geometry SRAM Instance
  // -------------------------------------------------------------------------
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
  // 3. Control Logic (SRAM Fetch Controller)
  // -------------------------------------------------------------------------
  typedef enum logic [1:0] {
    IDLE,
    FETCH,
    DONE_LINK
  } state_t;

  state_t state, next_state;
  logic [             5:0] current_row;
  logic [SPHERE_IDX_W-1:0] global_sphere_cnt;
  logic                    row_requested; // Tracks if current row request is sent

  // Combinatorial Logic for Next State & Outputs
  always_comb begin
    next_state     = state;
    fk_pose_ready  = 1'b0;
    sram_read_req  = 1'b0;
    sram_link_id   = fk_link_id;
    sram_row_idx   = current_row;

    // Pipeline inputs
    pt_valid_in    = sram_req_d1;
    pt_pose_in     = pose_d1;
    pt_spheres_in  = sram_rdata;
    pt_mask_in     = mask_d1;
    pt_base_idx_in = base_idx_d1;

    case (state)
      IDLE: begin
        if (fk_pose_valid) begin
          if (sram_count > 0) begin
            next_state = FETCH;
          end else begin
            fk_pose_ready = 1'b1;
            next_state    = IDLE;
          end
        end
      end

      FETCH: begin
        // Only issue request if not already done for this row and downstream is ready
        if (!row_requested && ready_i) begin
          sram_read_req = 1'b1;
          
          if (((current_row + 6'd1) << 2) >= sram_count) begin
            next_state = DONE_LINK;
          end else begin
            next_state = FETCH;
          end
        end
      end

      DONE_LINK: begin
        // Wait for FK to acknowledge we are finished with this pose
        fk_pose_ready = 1'b1;
        next_state    = IDLE;
      end

      default: next_state = IDLE;
    endcase
  end

  // Sequential Logic
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state             <= IDLE;
      current_row       <= '0;
      global_sphere_cnt <= '0;
      row_requested     <= 1'b0;
    end else begin
      state <= next_state;

      // Reset global counter at robot start
      if (fk_pose_valid && fk_link_id == 4'd0 && state == IDLE) begin
        global_sphere_cnt <= '0;
      end

      case (state)
        IDLE: begin
          current_row   <= '0;
          row_requested <= 1'b0;
        end

        FETCH: begin
          if (sram_read_req) begin
            // Move to next row
            current_row       <= current_row + 6'd1;
            global_sphere_cnt <= global_sphere_cnt + SPHERE_IDX_W'(4);
            row_requested     <= 1'b0; // Redundant but safe
          end
        end
        
        DONE_LINK: begin
            row_requested <= 1'b0;
            if (next_state == IDLE) begin
                $display("[SGU] Finished Link %0d", fk_link_id);
            end
        end
        default: ;
      endcase
    end
  end

  // Pipeline Stage 1 Logic
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sram_req_d1     <= 1'b0;
      pose_d1         <= '0;
      mask_d1         <= '0;
      base_idx_d1     <= '0;
    end else begin
      if (ready_i) begin
        sram_req_d1 <= sram_read_req;
        if (sram_read_req) begin
          logic [6:0] remaining; 
          pose_d1         <= fk_pose_data;
          base_idx_d1     <= global_sphere_cnt;

          remaining = 7'(sram_count) - 7'(current_row << 2);

          if (remaining >= 7'd4)   mask_d1 <= 4'b1111;
          else if (remaining == 7'd3) mask_d1 <= 4'b0111;
          else if (remaining == 7'd2) mask_d1 <= 4'b0011;
          else if (remaining == 7'd1) mask_d1 <= 4'b0001;
          else                     mask_d1 <= 4'b0000;
        end else begin
          sram_req_d1 <= 1'b0;
        end
      end
    end
  end

  // EOF Detection Logic
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) all_preds_done_o <= 1'b0;
    else begin
        all_preds_done_o <= fk_pose_ready && fk_last_link;
        if (fk_pose_ready && fk_last_link) begin
            $display("[SGU] ALL PREDICTIONS DONE (EOF) at Link %0d", fk_link_id);
        end
    end
  end

  // -------------------------------------------------------------------------
  // 4. Parallel Transform Engine Instance
  // -------------------------------------------------------------------------
  parallel_transform_engine u_parallel_transform_engine (
    .clk              (clk),
    .rst_n            (rst_n),
    .valid_i          (pt_valid_in),
    .pose_i           (pt_pose_in),
    .local_spheres_i  (pt_spheres_in),
    .valid_mask_i     (pt_mask_in),
    .base_sphere_idx_i(pt_base_idx_in),
    .valid_o          (sphere_valid_o),
    .spheres_o        (sphere_data_o)
  );

endmodule