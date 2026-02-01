// Implementation Stage: Functional
// =============================================================================
// File: prediction_subsystem.sv
// Description: Double-Buffered Prediction Subsystem (Top Level)
//              - Instantiates 2x SGU + 2x Predictor Core + 2x Queue Sets.
//              - EXPLICIT Dual-Channel Interface (SAS sees 2 independent channels).
//              - Arbiter selects which channel feeds the shared Dispatcher/CDU.
// =============================================================================

`timescale 1ns / 1ps

module prediction_subsystem
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_n_i, // Global Soft Reset

  // -------------------------------------------------------------------------
  // 1. Upstream Interface (From SAS) - DUAL CHANNEL
  // -------------------------------------------------------------------------
  input  logic          [1:0] sas_valid_i,
  input  joint_angles_t [1:0] sas_angles_i,
  output logic          [1:0] sas_ready_o,

  // -------------------------------------------------------------------------
  // 2. Downstream Interface (To Shared Dispatcher)
  // -------------------------------------------------------------------------
  // Connects the CURRENTLY ACTIVE channel to Dispatcher
  output logic      disp_q_coll_empty_o,
  output cdu_task_t disp_q_coll_rdata_o,
  input  logic      disp_q_coll_re_i,

  output logic      disp_q_noncoll_empty_o,
  output cdu_task_t disp_q_noncoll_rdata_o,
  input  logic      disp_q_noncoll_re_i,

  // -------------------------------------------------------------------------
  // 3. CHT Memory Interface (To CHT Subsystem)
  // -------------------------------------------------------------------------
  // Channel 0 Port (High Prio if Active)
  output logic                  [PARALLELISM-1:0] active_req_o,
  output logic [PARALLELISM-1:0][            2:0] active_bank_o,
  output logic [PARALLELISM-1:0][            8:0] active_addr_o,
  input  logic                  [PARALLELISM-1:0] active_grant_i,
  input  logic [PARALLELISM-1:0][            7:0] active_rdata_i,
  input  logic                                    active_stall_i,

  // Channel 1 Port (Low Prio if Shadow)
  output logic                  [PARALLELISM-1:0] shadow_req_o,
  output logic [PARALLELISM-1:0][            2:0] shadow_bank_o,
  output logic [PARALLELISM-1:0][            8:0] shadow_addr_o,
  input  logic                  [PARALLELISM-1:0] shadow_grant_i,
  input  logic [PARALLELISM-1:0][            7:0] shadow_rdata_i,
  input  logic                                    shadow_stall_i,

  // -------------------------------------------------------------------------
  // 4. Configuration (SGU)
  // -------------------------------------------------------------------------
  input logic        cfg_we_i,
  input logic [11:0] cfg_addr_i,
  input logic [31:0] cfg_wdata_i,
  input logic [ 1:0] cfg_shift_i,

  // -------------------------------------------------------------------------
  // 5. Control & Feedback
  // -------------------------------------------------------------------------
  input logic cdu_collision_found_i,  // From Result Collector
  input logic cdu_idle_i,             // From Result Collector

  output logic       active_channel_o,  // Tells Top-Level who is running
  output logic [1:0] predictor_idle_o,  // Individual Idle status
  output logic       new_batch_start_o  // Pulse when a new batch becomes active
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================

  // Channel Signals [Channel ID]
  logic        [1:0]                       ch_rst_n;  // Combined soft_rst + flush

  // SGU Signals
  logic        [1:0]                       sgu_angles_ready;

  logic        [1:0]                       sgu_sphere_valid;
  logic        [1:0]                       sgu_sphere_ready;
  sphere_geo_t [1:0][PARALLELISM-1:0]      sgu_spheres;
  logic        [1:0]                       sgu_idle;

  // Predictor Signals
  logic        [1:0][PARALLELISM-1:0]      pred_lane_req;
  logic        [1:0][PARALLELISM-1:0][2:0] pred_lane_bank;
  logic        [1:0][PARALLELISM-1:0][8:0] pred_lane_addr;
  logic        [1:0][PARALLELISM-1:0]      pred_lane_grant;
  logic        [1:0][PARALLELISM-1:0][7:0] pred_lane_rdata;
  logic        [1:0]                       pred_idle;

  // Queue Write Signals
  logic        [1:0]                       q_coll_we;
  cdu_task_t   [1:0]                       q_coll_wdata;
  logic        [1:0]                       q_coll_full;

  logic        [1:0]                       q_noncoll_we;
  cdu_task_t   [1:0][PARALLELISM-1:0]      q_noncoll_wdata;
  logic        [1:0]                       q_noncoll_full;

  // Queue Read Signals
  logic        [1:0]                       q_coll_re;
  cdu_task_t   [1:0]                       q_coll_rdata;
  logic        [1:0]                       q_coll_empty;

  logic        [1:0]                       q_noncoll_re;
  cdu_task_t   [1:0]                       q_noncoll_rdata;
  logic        [1:0]                       q_noncoll_empty;

  // Internal Status
  logic        [1:0]                       channel_has_data;
  logic        [1:0]                       flush_req;
  logic        [1:0]                       pred_pipeline_done;

  // Execution Arbiter State

  typedef enum logic [1:0] {
    ARB_IDLE,
    ARB_ACTIVE
  } arb_state_t;

  arb_state_t arb_state, arb_state_next;
  logic active_idx;  // 0 or 1



  // =========================================================================
  // 1. Channel Instantiation (SGU + Predictor + Queues)
  // =========================================================================


  genvar k;
  generate
    for (k = 0; k < 2; k++) begin : gen_channels
      // Flush Logic: Only flush if global reset OR specific flush
      assign ch_rst_n[k] = soft_rst_n_i && !flush_req[k];
      // SGU
      sphere_gen_top u_sgu (
        .clk           (clk),
        .rst_n         (rst_n),
        .soft_rst_n_i  (ch_rst_n[k]),
        .cfg_we_i      (cfg_we_i),             // Config broadcast to both
        .cfg_addr_i    (cfg_addr_i),
        .cfg_wdata_i   (cfg_wdata_i),
        .angles_valid_i(sas_valid_i[k]),
        .angles_ready_o(sgu_angles_ready[k]),
        .angles_data_i (sas_angles_i[k]),
        .sphere_valid_o(sgu_sphere_valid[k]),
        .ready_i       (sgu_sphere_ready[k]),
        .sphere_data_o (sgu_spheres[k]),
        .is_idle_o     (sgu_idle[k])
      );

      // Predictor
      predictor_core u_pred (
        .clk              (clk),
        .rst_n            (rst_n),
        .soft_rst_n_i     (ch_rst_n[k]),
        .cfg_shift_i      (cfg_shift_i),
        .lane_req_o       (pred_lane_req[k]),
        .lane_bank_o      (pred_lane_bank[k]),
        .lane_addr_o      (pred_lane_addr[k]),
        .lane_grant_i     (pred_lane_grant[k]),
        .cht_rdata_i      (pred_lane_rdata[k]),
        .sgu_valid_i      (sgu_sphere_valid[k]),
        .sgu_ready_o      (sgu_sphere_ready[k]),
        .sgu_data_i       (sgu_spheres[k]),
        .q_coll_we_o      (q_coll_we[k]),
        .q_coll_wdata_o   (q_coll_wdata[k]),
        .q_coll_full_i    (q_coll_full[k]),
        .q_noncoll_we_o   (q_noncoll_we[k]),
        .q_noncoll_wdata_o(q_noncoll_wdata[k]),
        .q_noncoll_full_i (q_noncoll_full[k]),
        .idle_o           (pred_idle[k])
      );

      assign pred_pipeline_done[k] = sgu_idle[k] && pred_idle[k];
      assign channel_has_data[k]   = !q_coll_empty[k] || !q_noncoll_empty[k];

      // Queues
      // Q_COLL
      fifo #(
        .DATA_WIDTH($bits(cdu_task_t)),
        .FIFO_DEPTH(DISP_COLL_Q_DEPTH)
      ) u_q_coll (
        .clk  (clk),
        .rst_n(rst_n),
        .flush(~ch_rst_n[k]),
        .wr_en(q_coll_we[k]),
        .din  (q_coll_wdata[k]),
        .full (q_coll_full[k]),
        .rd_en(q_coll_re[k]),
        .dout (q_coll_rdata[k]),
        .empty(q_coll_empty[k])
      );

      // Q_NONCOLL
      logic      asym_rvalid;
      cdu_task_t asym_rdata;

      sram_asymmetric_fifo #(
        .INPUT_WIDTH(PARALLELISM),
        .DATA_WIDTH ($bits(cdu_task_t)),
        .DEPTH      (DISP_NONCOLL_Q_DEPTH)
      ) u_q_noncoll (
        .clk        (clk),
        .rst_n      (rst_n),
        .flush_i    (~ch_rst_n[k]),
        .we_i       (q_noncoll_we[k]),
        .wdata_i    (q_noncoll_wdata[k]),
        .full_o     (q_noncoll_full[k]),
        .prog_full_o(),
        .re_i       (q_noncoll_re[k]),
        .rdata_o    (asym_rdata),
        .empty_o    (q_noncoll_empty[k]),
        .rvalid_o   (asym_rvalid)
      );

      assign q_noncoll_rdata[k] = asym_rdata;
    end
  endgenerate

  assign sas_ready_o      = sgu_angles_ready;
  assign predictor_idle_o = pred_pipeline_done;

  // =========================================================================

  // 2. Execution Arbiter (Who owns the CDU?)

  // =========================================================================


  // arb_state
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) arb_state <= ARB_IDLE;
    else if (!soft_rst_n_i) arb_state <= ARB_IDLE;
    else arb_state <= arb_state_next;
  end

  // arb_state_next
  always_comb begin
    arb_state_next = arb_state;
    case (arb_state)
      ARB_IDLE: begin
        if (channel_has_data[0] || channel_has_data[1]) begin
          arb_state_next = ARB_ACTIVE;
        end
      end
      ARB_ACTIVE: begin
        if (cdu_collision_found_i) begin
          arb_state_next = ARB_IDLE;
        end else if (!channel_has_data[active_idx] && pred_pipeline_done[active_idx] && cdu_idle_i) begin
          arb_state_next = ARB_IDLE;
        end
      end
      default: arb_state_next = ARB_IDLE;
    endcase
  end

  // active_idx
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) active_idx <= 1'b0;
    else if (!soft_rst_n_i) active_idx <= 1'b0;
    else if (arb_state == ARB_IDLE) begin
      if (channel_has_data[0]) active_idx <= 1'b0;
      else if (channel_has_data[1]) active_idx <= 1'b1;
    end
  end


  // new_batch_start_o
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) new_batch_start_o <= 1'b0;
    else if (!soft_rst_n_i) new_batch_start_o <= 1'b0;
    else begin
      new_batch_start_o <= 1'b0;
      if (arb_state == ARB_IDLE && (channel_has_data[0] || channel_has_data[1])) begin
        new_batch_start_o <= 1'b1;
      end
    end
  end



  // =========================================================================
  // 3. Flush Logic
  // =========================================================================
  always_comb begin
    flush_req = 2'b00;
    if (arb_state == ARB_ACTIVE && cdu_collision_found_i) begin
      // Flush the CURRENT active channel
      flush_req[active_idx] = 1'b1;
    end
  end

  assign active_channel_o = active_idx;

  // =========================================================================
  // 4. Downstream Routing (Queues -> Dispatcher)
  // =========================================================================

  // disp_q_coll_empty_o
  always_comb begin
    disp_q_coll_empty_o = q_coll_empty[active_idx];
  end

  // disp_q_coll_rdata_o
  always_comb begin
    disp_q_coll_rdata_o = q_coll_rdata[active_idx];
  end

  // disp_q_noncoll_empty_o
  always_comb begin
    disp_q_noncoll_empty_o = q_noncoll_empty[active_idx];
  end

  // disp_q_noncoll_rdata_o
  always_comb begin
    disp_q_noncoll_rdata_o = q_noncoll_rdata[active_idx];
  end

  // q_coll_re
  always_comb begin
    q_coll_re[0] = (active_idx == 0) && disp_q_coll_re_i;
    q_coll_re[1] = (active_idx == 1) && disp_q_coll_re_i;
  end

  // q_noncoll_re
  always_comb begin
    q_noncoll_re[0] = (active_idx == 0) && disp_q_noncoll_re_i;
    q_noncoll_re[1] = (active_idx == 1) && disp_q_noncoll_re_i;
  end

  // =========================================================================
  // 5. CHT Routing (Predictor -> External CHT Ports)
  // =========================================================================
  // Route Active Channel -> Active Port (High Prio)
  // Route Shadow Channel -> Shadow Port (Low Prio)

  // active_* output signals
  always_comb begin
    if (active_idx == 0) begin
      active_req_o  = pred_lane_req[0];
      active_bank_o = pred_lane_bank[0];
      active_addr_o = pred_lane_addr[0];
    end else begin
      active_req_o  = pred_lane_req[1];
      active_bank_o = pred_lane_bank[1];
      active_addr_o = pred_lane_addr[1];
    end
  end

  // shadow_* output signals
  always_comb begin
    if (active_idx == 0) begin
      shadow_req_o  = pred_lane_req[1];
      shadow_bank_o = pred_lane_bank[1];
      shadow_addr_o = pred_lane_addr[1];
    end else begin
      shadow_req_o  = pred_lane_req[0];
      shadow_bank_o = pred_lane_bank[0];
      shadow_addr_o = pred_lane_addr[0];
    end
  end

  // pred_lane_grant[0] and pred_lane_rdata[0]
  always_comb begin
    if (active_idx == 0) begin
      pred_lane_grant[0] = active_grant_i;
      pred_lane_rdata[0] = active_rdata_i;
    end else begin
      pred_lane_grant[0] = shadow_grant_i;
      pred_lane_rdata[0] = shadow_rdata_i;
    end
  end

  // pred_lane_grant[1] and pred_lane_rdata[1]
  always_comb begin
    if (active_idx == 0) begin
      pred_lane_grant[1] = shadow_grant_i;
      pred_lane_rdata[1] = shadow_rdata_i;
    end else begin
      pred_lane_grant[1] = active_grant_i;
      pred_lane_rdata[1] = active_rdata_i;
    end
  end

endmodule
