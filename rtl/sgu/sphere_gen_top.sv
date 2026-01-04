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
  input  logic                          ready_i,
  output sphere_geo_t [PARALLELISM-1:0] sphere_data_o
);

  // -------------------------------------------------------------------------
  // Internal Signals
  // -------------------------------------------------------------------------

  // FK Engine Interface
  logic                     fk_pose_valid;
  logic                     fk_pose_ready;
  pose_t                    fk_pose_data;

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
  logic  [             6:0] remaining;  // Signed/wider to be safe

  // -------------------------------------------------------------------------
  // 1. FK Engine Instance
  // -------------------------------------------------------------------------
  fk_engine u_fk_engine (
    .clk         (clk),
    .rst_n       (rst_n),
    .valid_i     (angles_valid_i),
    .ready_o     (angles_ready_o),
    .angles_i    (angles_data_i),
    .pose_valid_o(fk_pose_valid),
    .pose_ready_i(fk_pose_ready),
    .pose_data_o (fk_pose_data)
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
  // State Machine to iterate through rows of spheres for each link

  typedef enum logic [1:0] {
    IDLE,
    FETCH,
    WAIT_PIPELINE
  } state_t;

  state_t state, next_state;
  logic [             5:0] current_row;
  logic [             5:0] spheres_processed;
  logic [SPHERE_IDX_W-1:0] global_sphere_cnt;  // Tracks global index for this robot

  // Combinatorial Logic for Next State & Outputs
  always_comb begin
    next_state     = state;
    fk_pose_ready  = 1'b0;
    sram_read_req  = 1'b0;
    sram_link_id   = fk_pose_data.link_id;
    sram_row_idx   = current_row;

    // Pipeline inputs (default)
    pt_valid_in    = sram_req_d1;
    pt_pose_in     = pose_d1;
    pt_spheres_in  = sram_rdata;
    pt_mask_in     = mask_d1;
    pt_base_idx_in = base_idx_d1;

    case (state)
      IDLE: begin
        if (fk_pose_valid) begin
          // Start fetching if there are spheres on this link
          // Note: sram_count is available combinatorially from sram_link_id
          if (sram_count > 0) begin
            next_state    = FETCH;
            sram_read_req = 1'b1;  // Request first row immediately
          end else begin
            // No spheres on this link, skip
            fk_pose_ready = 1'b1;
          end
        end
      end

      FETCH: begin
        // Continue fetching rows
        // We assume downstream is always ready for now (no backpressure from PT yet)
        // If we need backpressure, we check ready_i (but PT has 1 cycle latency)

        // Calculate if this is the last row
        // spheres_processed tracks how many we HAVE processed (initially 0)
        // In this cycle we are requesting 'current_row'

        // Logic:
        // We request one row per cycle.
        // We stop when all spheres are requested.

        sram_read_req = 1'b1;

        // Check if we are done requesting
        // Each row has 4 spheres.
        // If (current_row + 1) * 4 >= sram_count, this is the last request.

        if (((current_row + 1) << 2) >= sram_count) begin
          // Done requesting for this link
          fk_pose_ready = 1'b1;  // Consume the pose
          next_state    = IDLE;
        end else begin
          // More rows needed
          next_state = FETCH;
        end
      end

      default: next_state = IDLE;
    endcase
  end

  // Sequential Logic
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state             <= IDLE;
      current_row       <= '0;
      spheres_processed <= '0;
      global_sphere_cnt <= '0;  // Reset per robot? Or per frame? 
                                // Ideally reset per frame (angles_valid_i start)
                                // For now, let's assume it resets when angles_valid_i comes?
                                // Actually, fk_engine handles the frame. 
                                // We need to know when a new frame starts to reset global_sphere_cnt.
                                // Let's assume link_id == 0 means new frame for now.
    end else begin
      state <= next_state;

      if (fk_pose_valid && fk_pose_data.link_id == 0 && state == IDLE) begin
        global_sphere_cnt <= '0;
      end

      case (state)
        IDLE: begin
          current_row       <= '0;
          spheres_processed <= '0;
          if (fk_pose_valid && sram_count > 0) begin
            // Transitioning to FETCH, we requested row 0.
            current_row       <= 1;
            spheres_processed <= 4;  // We just requested 4 (or less)
          end
        end

        FETCH: begin
          if (sram_read_req) begin
            current_row       <= current_row + 1;
            spheres_processed <= spheres_processed + 4;
            global_sphere_cnt <= global_sphere_cnt + 4;  // Increment base index
          end
        end
      endcase
    end
  end

  // Pipeline Stage 1 Logic (SRAM Latency Compensation)
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sram_req_d1 <= 1'b0;
      pose_d1     <= '0;
      mask_d1     <= '0;
      base_idx_d1 <= '0;
    end else begin
      sram_req_d1 <= sram_read_req;
      if (sram_read_req) begin
        pose_d1     <= fk_pose_data;
        base_idx_d1 <= global_sphere_cnt;  // Base index for this batch

        // Calculate Valid Mask
        // Total spheres on link: sram_count
        // Spheres processed so far (before this batch): spheres_processed (in FETCH state logic, this is updated next cycle)
        // Wait, 'spheres_processed' in the state machine is updated for the NEXT cycle.
        // In the current cycle, we need to know how many are left.
        // Let's use a temporary variable.

        // Logic:
        // remaining = sram_count - (current_row * 4)
        // if remaining >= 4, mask = 1111
        // else mask = (1 << remaining) - 1

        remaining = sram_count - (current_row << 2);

        if (remaining >= 4) mask_d1 <= 4'b1111;
        else if (remaining == 3) mask_d1 <= 4'b0111;
        else if (remaining == 2) mask_d1 <= 4'b0011;
        else if (remaining == 1) mask_d1 <= 4'b0001;
        else mask_d1 <= 4'b0000;  // Should not happen if logic is correct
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
