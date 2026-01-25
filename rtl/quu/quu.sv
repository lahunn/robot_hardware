// Project: S-COPU Hardware Accelerator
// =============================================================================

`timescale 1ns / 1ps

module quu
  import scopu_pkg::*;
#(
  parameter int N_LANES = PARALLELISM,
  parameter int UPDATE_Q_DEPTH = 4
) (
  input logic clk,
  input logic rst_n,

  // From CDU Cluster (N Lanes)
  input logic        [N_LANES-1:0] lane_valid_i,
  input cdu_result_t [N_LANES-1:0] cdu_result_i,

  // Configuration
  input logic [15:0] cfg_prob_thresh_i,
  input logic        soft_rst_n_i,

  // To CHT Memory Controller (RMW Port)
  output logic       cht_req_o,
  output logic       cht_we_o,
  output logic [2:0] cht_bank_o,
  output logic [8:0] cht_addr_o,
  output logic [7:0] cht_wdata_o,
  input  logic [7:0] cht_rdata_i,
  input  logic       cht_grant_i,

  // Status
  output logic [N_LANES-1:0] lane_ready_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  typedef enum logic [1:0] {
    ST_IDLE,
    ST_READ,
    ST_WAIT_DATA,
    ST_WRITE
  } state_t;

  state_t state, next_state;

  // LFSR & Lane processing
  logic            [15:0]      lfsr;
  logic            [N_LANES-1:0][2:0] lane_bank_calc;
  logic            [N_LANES-1:0][8:0] lane_addr_calc;
  logic            [N_LANES-1:0]      lane_write_en;

  // Per-Lane FIFOs
  quu_update_req_t [N_LANES-1:0]      fifo_wdata;
  quu_update_req_t [N_LANES-1:0]      fifo_rdata;
  logic            [N_LANES-1:0]      fifo_we;
  logic            [N_LANES-1:0]      fifo_re;
  logic            [N_LANES-1:0]      fifo_full;
  logic            [N_LANES-1:0]      fifo_empty;

  // Arbiter
  localparam int RR_WIDTH = $clog2(N_LANES);
  logic            [RR_WIDTH-1:0] rr_ptr;
  logic            [RR_WIDTH-1:0] grant_idx;
  logic                           grant_valid;
  logic                           fsm_ready_for_next;
  quu_update_req_t                active_req_in;

  // Datapath registers
  quu_update_req_t             current_op;
  logic            [ 7:0]      old_cnts;

  // Counter logic
  logic            [ 3:0]      next_coll_cnt;
  logic            [ 3:0]      next_noncoll_cnt;

  // =========================================================================
  // Combinational Assignments
  // =========================================================================

  always_comb begin
    next_coll_cnt = old_cnts[7:4];
    if (state == ST_WRITE && current_op.collision && (next_coll_cnt < 4'd15)) begin
      next_coll_cnt = old_cnts[7:4] + 4'd1;
    end
  end

  always_comb begin
    next_noncoll_cnt = old_cnts[3:0];
    if (state == ST_WRITE && !current_op.collision && (next_noncoll_cnt < 4'd15)) begin
      next_noncoll_cnt = old_cnts[3:0] + 4'd1;
    end
  end

  always_comb begin
    active_req_in = fifo_rdata[grant_idx];
  end

  // =========================================================================
  // 1. Input Processing: LFSR & Filter
  // =========================================================================

  // --- lfsr ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) lfsr <= 16'hACE1;
    else lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
  end

  genvar i;
  generate
    for (i = 0; i < N_LANES; i++) begin : gen_lane_proc
      sphere_geo_t hasher_sphere_i;

      always_comb begin
        hasher_sphere_i            = '0;
        hasher_sphere_i.cx         = cdu_result_i[i].cx;
        hasher_sphere_i.cy         = cdu_result_i[i].cy;
        hasher_sphere_i.cz         = cdu_result_i[i].cz;
        hasher_sphere_i.radius_sq  = '0;
        hasher_sphere_i.sphere_idx = '0;
        hasher_sphere_i.link_id    = '0;
        hasher_sphere_i.valid      = 1'b1;
      end

      spatial_hasher u_hasher (
        .sphere_i(hasher_sphere_i),
        .bank_id_o(lane_bank_calc[i]),
        .row_addr_o(lane_addr_calc[i])
      );
      always_comb begin
        lane_write_en[i] = lane_valid_i[i] && 
                           (cdu_result_i[i].collision || ((lfsr ^ (i * 16'h4321)) < cfg_prob_thresh_i));
      end
    end
  endgenerate

  // =========================================================================
  // 2. Per-Lane Buffers
  // =========================================================================

  generate
    for (i = 0; i < N_LANES; i++) begin : gen_lane_fifo
      always_comb begin
        fifo_wdata[i] = '{collision: cdu_result_i[i].collision, bank: lane_bank_calc[i], addr: lane_addr_calc[i]};
      end
      always_comb begin
        fifo_we[i] = lane_write_en[i] && !fifo_full[i];
      end
      always_comb begin
        lane_ready_o[i] = !fifo_full[i];
      end
      sync_fifo #(
        .WIDTH($bits(quu_update_req_t)),
        .DEPTH(UPDATE_Q_DEPTH)
      ) u_lane_buffer (
        .clk         (clk),
        .rst_n       (rst_n),
        .flush       (~soft_rst_n_i),
        .we          (fifo_we[i]),
        .wdata       (fifo_wdata[i]),
        .full        (fifo_full[i]),
        .re          (fifo_re[i]),
        .rdata       (fifo_rdata[i]),
        .empty       (fifo_empty[i]),
        .almost_empty()
      );
    end
  endgenerate

  // =========================================================================
  // 3. Round-Robin Arbiter
  // =========================================================================

  // --- grant logic ---
  always_comb begin
    grant_valid = 1'b0;
    grant_idx   = '0;
    for (int k = 0; k < N_LANES; k++) begin
      logic [RR_WIDTH-1:0] check_idx;
      check_idx = rr_ptr + RR_WIDTH'(k);
      if (!fifo_empty[check_idx] && !grant_valid) begin
        grant_valid = 1'b1;
        grant_idx   = check_idx;
      end
    end
  end

  // --- rr_ptr ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) rr_ptr <= '0;
    else if (!soft_rst_n_i) rr_ptr <= '0;
    else if (grant_valid && fsm_ready_for_next) rr_ptr <= grant_idx + 1'b1;
  end

  // --- fifo_re ---
  always_comb begin
    fifo_re = '0;
    if (grant_valid && fsm_ready_for_next) begin
      fifo_re[grant_idx] = 1'b1;
    end
  end

  // =========================================================================
  // 4. RMW FSM
  // =========================================================================

  // --- FSM: 1. State Register ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) state <= ST_IDLE;
    else if (!soft_rst_n_i) state <= ST_IDLE;
    else state <= next_state;
  end

  // --- FSM: 2. Next State Logic ---
  always_comb begin
    next_state = state;
    case (state)
      ST_IDLE:      if (grant_valid) next_state = ST_READ;
      ST_READ:      if (cht_grant_i) next_state = ST_WAIT_DATA;
      ST_WAIT_DATA: next_state = ST_WRITE;
      ST_WRITE:     if (cht_grant_i) next_state = ST_IDLE;
      default:      next_state = ST_IDLE;
    endcase
  end

  // --- Datapath Logic ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) current_op <= '0;
    else if (!soft_rst_n_i) current_op <= '0;
    else if (state == ST_IDLE && grant_valid) current_op <= active_req_in;
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) old_cnts <= '0;
    else if (!soft_rst_n_i) old_cnts <= '0;
    else if (state == ST_WAIT_DATA) old_cnts <= cht_rdata_i;
  end

  // =========================================================================
  // FSM: 3. Output Logic
  // =========================================================================

  // --- fsm_ready_for_next ---
  always_comb begin
    fsm_ready_for_next = (state == ST_IDLE);
  end

  // --- cht_req_o ---
  always_comb begin
    cht_req_o = (state == ST_READ || state == ST_WRITE);
  end

  // --- cht_we_o ---
  always_comb begin
    cht_we_o = (state == ST_WRITE);
  end

  // --- cht_bank_o ---
  always_comb begin
    cht_bank_o = current_op.bank;
  end

  // --- cht_addr_o ---
  always_comb begin
    cht_addr_o = current_op.addr;
  end

  // --- cht_wdata_o ---
  always_comb begin
    cht_wdata_o = {next_coll_cnt, next_noncoll_cnt};
  end

endmodule
