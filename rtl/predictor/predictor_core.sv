// Implementation Stage: Functional (Robust Handshaking & One-shot Prediction)
// =============================================================================
// File: predictor_subsystem.sv
// Description: Predictor Subsystem Top Level.
//              Implements a 3-stage parallel pipeline for collision prediction.
//              Ensures each batch is processed exactly once using s2_fired flag.
// =============================================================================

`timescale 1ns / 1ps

module predictor_core
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_n_i,

  // 1. Configuration Interface
  input logic [1:0] cfg_shift_i,  // Ratio parameter S

  // 2. CHT Memory Interface (To Top-Level Controller)
  output logic      [PARALLELISM-1:0] lane_req_o,
  output logic [PARALLELISM-1:0][2:0] lane_bank_o,
  output logic [PARALLELISM-1:0][8:0] lane_addr_o,
  input  logic      [PARALLELISM-1:0] lane_grant_i,
  input  logic [PARALLELISM-1:0][CHT_DATA_W-1:0] cht_rdata_i,

  // 3. Input Stream (From SGU)
  input  logic                          sgu_valid_i,
  output logic                          sgu_ready_o,
  input  sphere_geo_t [PARALLELISM-1:0]     sgu_data_i,

  // 4. Output: High-Priority Collision Queue (Narrow)
  output logic      q_coll_we_o,
  output cdu_task_t q_coll_wdata_o,
  input  logic      q_coll_full_i,

  // 5. Output: Low-Priority Safe Queue (Wide)
  output logic            q_noncoll_we_o,
  output cdu_task_t [PARALLELISM-1:0] q_noncoll_wdata_o,
  input  logic            q_noncoll_full_i,

  // 6. Status
  output logic idle_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  typedef enum logic {
    PASS,
    REPLAY
  } state_t;

  logic                   accept_new_batch;
  logic                   all_lanes_done;

  // Stage 1 Signals
  sphere_geo_t [PARALLELISM-1:0]      s1_sphere_reg;
  logic        [PARALLELISM-1:0]      s1_lane_req;
  logic        [PARALLELISM-1:0][2:0] s1_lane_bank;
  logic        [PARALLELISM-1:0][8:0] s1_lane_addr;
  logic        [PARALLELISM-1:0]      lane_done_mask;

  // Stage 2 Signals
  sphere_geo_t [PARALLELISM-1:0]      s2_sphere;
  logic        [PARALLELISM-1:0]      s2_valid;
  logic        [PARALLELISM-1:0][CHT_DATA_W-1:0] s2_cht_data_reg;
  logic                           s2_fired;
  logic        [PARALLELISM-1:0]      lane_grant_q;

  // Stage 3 Signals
  cdu_task_t   [PARALLELISM-1:0]      s3_task;
  logic        [PARALLELISM-1:0]      s3_is_coll;

  // Serializer FSM
  state_t state, next_state;
  logic [PARALLELISM-1:0] remaining_coll_mask, next_remaining_coll_mask;

  // Routing Helpers
  logic [PARALLELISM-1:0] coll_mask_wire;
  logic [PARALLELISM-1:0] safe_mask_wire;
  logic [$clog2(PARALLELISM)-1:0] sel_idx;
  logic       any_coll;
  logic [PARALLELISM-1:0] current_serializer_mask;

  // =========================================================================
  // Combinational Logic
  // =========================================================================
  always_comb begin
    all_lanes_done = &lane_done_mask;
  end

  always_comb begin
    sgu_ready_o = all_lanes_done && s2_fired && (state == PASS) && !q_coll_full_i && !q_noncoll_full_i;
  end

  always_comb begin
    accept_new_batch = sgu_valid_i && sgu_ready_o;
  end

  always_comb begin
    idle_o = sgu_ready_o;
  end

  always_comb begin
    lane_req_o  = s1_lane_req;
  end

  always_comb begin
    lane_bank_o = s1_lane_bank;
  end

  always_comb begin
    lane_addr_o = s1_lane_addr;
  end

  always_comb begin
    coll_mask_wire = s2_valid & s3_is_coll;
  end

  always_comb begin
    safe_mask_wire = s2_valid & ~s3_is_coll;
  end

  always_comb begin
    any_coll = (state == PASS) ? (|coll_mask_wire) : (|remaining_coll_mask);
  end

  always_comb begin
    current_serializer_mask = (state == PASS) ? coll_mask_wire : remaining_coll_mask;
  end

  always_comb begin
    sel_idx = '0;
    for (int k = 0; k < PARALLELISM; k++) begin
      if (current_serializer_mask[k]) begin
        sel_idx = ($clog2(PARALLELISM))'(k);
        break;
      end
    end
  end

  // =========================================================================
  // Stage 1: Hashing & Memory Request
  // =========================================================================

  // --- s1_sphere_reg ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) s1_sphere_reg <= '0;
    else if (!soft_rst_n_i) s1_sphere_reg <= '0;
    else if (accept_new_batch) s1_sphere_reg <= sgu_data_i;
  end

  // --- lane_done_mask ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      lane_done_mask <= {PARALLELISM{1'b1}};
    end else if (!soft_rst_n_i) begin
      lane_done_mask <= {PARALLELISM{1'b1}};
    end else if (accept_new_batch) begin
      for (int k = 0; k < PARALLELISM; k++) lane_done_mask[k] <= !sgu_data_i[k].valid;
    end else begin
      lane_done_mask <= lane_done_mask | lane_grant_i;
    end
  end

  genvar i;
  generate
    for (i = 0; i < PARALLELISM; i++) begin : gen_hashers
      spatial_hasher u_hasher (
        .sphere_i  (s1_sphere_reg[i]),
        .bank_id_o (s1_lane_bank[i]),
        .row_addr_o(s1_lane_addr[i])
      );
      always_comb begin
        s1_lane_req[i] = s1_sphere_reg[i].valid && !lane_done_mask[i];
      end
    end
  endgenerate

  // =========================================================================
  // Stage 2: Prediction Logic (Registers)
  // =========================================================================

  // --- lane_grant_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) lane_grant_q <= '0;
    else if (!soft_rst_n_i) lane_grant_q <= '0;
    else lane_grant_q <= lane_grant_i;
  end

  // --- s2_cht_data_reg ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s2_cht_data_reg <= '0;
    end else if (!soft_rst_n_i) begin
      s2_cht_data_reg <= '0;
    end else begin
      for (int k = 0; k < PARALLELISM; k++) begin
        if (lane_grant_i[k]) s2_cht_data_reg[k] <= cht_rdata_i[k];
      end
    end
  end

  // --- s2_sphere ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s2_sphere <= '0;
    end else if (!soft_rst_n_i) begin
      s2_sphere <= '0;
    end else if (all_lanes_done && !s2_fired && !q_coll_full_i && !q_noncoll_full_i) begin
      s2_sphere <= s1_sphere_reg;
    end
  end

  // --- s2_valid ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s2_valid <= '0;
    end else if (!soft_rst_n_i) begin
      s2_valid <= '0;
    end else if (accept_new_batch) begin
      s2_valid <= '0;
    end else if (all_lanes_done && !s2_fired && !q_coll_full_i && !q_noncoll_full_i) begin
      for (int k = 0; k < PARALLELISM; k++) s2_valid[k] <= s1_sphere_reg[k].valid;
    end else begin
      s2_valid <= '0;
    end
  end

  // --- s2_fired ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s2_fired <= 1'b1;
    end else if (!soft_rst_n_i) begin
      s2_fired <= 1'b1;
    end else if (accept_new_batch) begin
      s2_fired <= 1'b0;
    end else if (all_lanes_done && !s2_fired && !q_coll_full_i && !q_noncoll_full_i) begin
      s2_fired <= 1'b1;
    end
  end

  generate
    for (i = 0; i < PARALLELISM; i++) begin : gen_pred_logic
      prediction_logic u_pred (
        .cfg_shift_i        (cfg_shift_i),
        .sphere_i           (s2_sphere[i]),
        .cht_data_i         (s2_cht_data_reg[i]),
        .is_potential_coll_o(s3_is_coll[i]),
        .task_o             (s3_task[i])
      );
    end
  endgenerate

  // =========================================================================
  // Stage 3: Routing & Serializer FSM
  // =========================================================================

  // =========================================================================
  // Helper Logic
  // =========================================================================

  // Helper function to count set bits (workaround for Vivado $countones bug)
  function automatic logic [3:0] count_ones(input [PARALLELISM-1:0] mask);
    count_ones = '0;
    for (int k = 0; k < PARALLELISM; k++) begin
      if (mask[k]) count_ones = count_ones + 1'b1;
    end
  endfunction

  // --- FSM: 1. State Register ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= PASS;
    end else if (!soft_rst_n_i) begin
      state <= PASS;
    end else begin
      state <= next_state;
    end
  end

  // --- FSM: 2. Next State Logic ---
  always_comb begin
    next_state = state;
    if (!q_coll_full_i) begin
      case (state)
        PASS: begin
          if (count_ones(coll_mask_wire) > 1) next_state = REPLAY;
        end
        REPLAY: begin
          if (count_ones(next_remaining_coll_mask) <= 1) next_state = PASS;
        end
      endcase
    end
  end

  // --- remaining_coll_mask logic ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) remaining_coll_mask <= '0;
    else if (!soft_rst_n_i) remaining_coll_mask <= '0;
    else remaining_coll_mask <= next_remaining_coll_mask;
  end

  always_comb begin
    next_remaining_coll_mask = remaining_coll_mask;
    if (!q_coll_full_i) begin
      case (state)
        PASS: begin
          if (count_ones(coll_mask_wire) > 1) next_remaining_coll_mask = coll_mask_wire & ~(PARALLELISM'(1) << sel_idx);
          else next_remaining_coll_mask = '0;
        end
        REPLAY: begin
          next_remaining_coll_mask = remaining_coll_mask & ~(PARALLELISM'(1) << sel_idx);
        end
      endcase
    end
  end

  // =========================================================================
  // Output Generation
  // =========================================================================

  // --- q_coll ---
  always_comb begin
    q_coll_we_o    = any_coll && !q_coll_full_i;
  end

  always_comb begin
    q_coll_wdata_o = s3_task[sel_idx];
  end

  // --- q_noncoll ---
  always_comb begin
    q_noncoll_we_o = |safe_mask_wire && !q_noncoll_full_i && (state == PASS);
  end

  always_comb begin
    for (int j = 0; j < PARALLELISM; j++) begin
      q_noncoll_wdata_o[j]           = s3_task[j];
      if (!(safe_mask_wire[j] && (state == PASS))) begin
        q_noncoll_wdata_o[j].radius_sq = '0;
      end
    end
  end

endmodule
