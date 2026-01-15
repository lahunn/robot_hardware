// Project: S-COPU Hardware Accelerator
// =============================================================================

`timescale 1ns / 1ps

module quu
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // From CDU Cluster (4 Lanes)
  input logic        [3:0] lane_valid_i,
  input cdu_result_t [3:0] cdu_result_i,

  // Configuration
  input logic [15:0] cfg_prob_thresh_i,  // Threshold for safe update (0..65535)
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
  output logic [3:0] lane_ready_o,     // Per-lane backpressure
  output logic       error_overflow_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  // Input Processing
  logic [15:0]      lfsr;
  logic [ 3:0][2:0] lane_bank_calc;
  logic [ 3:0][8:0] lane_addr_calc;
  logic [ 3:0]      lane_write_en;

  // Per-Lane FIFOs
  typedef struct packed {
    logic       collision;
    logic [2:0] bank;
    logic [8:0] addr;
  } update_req_t;

  update_req_t [3:0] fifo_wdata;
  update_req_t [3:0] fifo_rdata;
  logic        [3:0] fifo_we;
  logic        [3:0] fifo_re;
  logic        [3:0] fifo_full;
  logic        [3:0] fifo_empty;

  // Arbiter
  logic        [1:0] rr_ptr;
  logic        [1:0] grant_idx;
  logic              grant_valid;
  logic              fsm_ready_for_next;
  update_req_t       active_req_in;

  // RMW FSM
  typedef enum logic [1:0] {
    ST_IDLE,
    ST_READ,
    ST_WAIT_DATA,
    ST_WRITE
  } state_t;

  state_t            state;
  state_t            next_state;  // Moved next_state declaration up
  update_req_t       current_op;
  logic        [7:0] old_cnts;

  // Combinational Logic for Counters
  logic        [3:0] next_coll_cnt;
  logic        [3:0] next_noncoll_cnt;

  always_comb begin
    next_coll_cnt    = old_cnts[7:4];
    next_noncoll_cnt = old_cnts[3:0];

    if (state == ST_WRITE) begin
      if (current_op.collision) begin
        if (next_coll_cnt < 4'd15) next_coll_cnt++;
      end else begin
        if (next_noncoll_cnt < 4'd15) next_noncoll_cnt++;
      end
    end
  end

  // -------------------------------------------------------------------------
  // 1. Input Processing: Hashing & Probabilistic Filter
  // -------------------------------------------------------------------------

  // LFSR for Random Number Generation
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      lfsr <= 16'hACE1;
    end else begin
      lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
    end
  end

  genvar i;
  generate
    for (i = 0; i < 4; i++) begin : gen_lane_proc
      // A. Spatial Hashing
      sphere_geo_t hasher_input;
      assign hasher_input = '{
            cx: cdu_result_i[i].cx,
            cy: cdu_result_i[i].cy,
            cz: cdu_result_i[i].cz,
            radius_sq: '0,
            sphere_idx: '0,
            link_id: '0,
            valid: 1'b1
      };

      spatial_hasher u_hasher (
        .sphere_i(hasher_input),
        .bank_id_o(lane_bank_calc[i]),
        .row_addr_o(lane_addr_calc[i])
      );

      // B. Filter (Collision always passes; Safe probabilistic)
      // Only write if valid AND passes filter
      // Decorrelate LFSR per lane to avoid sampling bias
      assign lane_write_en[i] = lane_valid_i[i] && 
                                (cdu_result_i[i].collision || ((lfsr ^ (i * 16'h4321)) < cfg_prob_thresh_i));
    end
  endgenerate

  // -------------------------------------------------------------------------
  // 2. Per-Lane Buffers (Independent FIFOs)
  // -------------------------------------------------------------------------

  generate
    for (i = 0; i < 4; i++) begin : gen_lane_fifo
      // Pack Data
      assign fifo_wdata[i] = '{
              collision: cdu_result_i[i].collision,
              bank: lane_bank_calc[i],
              addr: lane_addr_calc[i]
          };

      // Write Control: Write if filter passed AND not full
      // Note: If FIFO is full, we drop the data if the upstream doesn't respect ready.
      // But lane_ready_o tells upstream to hold.
      assign fifo_we[i] = lane_write_en[i] && !fifo_full[i];

      // Backpressure Output
      assign lane_ready_o[i] = !fifo_full[i];

      // Small FIFO (Depth 4)
      sync_fifo #(
        .WIDTH($bits(update_req_t)),
        .DEPTH(4)
      ) u_lane_buffer (
        .clk          (clk),
        .rst_n        (rst_n),
        .flush        (~soft_rst_n_i),
        .we           (fifo_we[i]),
        .wdata        (fifo_wdata[i]),
        .full         (fifo_full[i]),
        .re           (fifo_re[i]),
        .rdata        (fifo_rdata[i]),
        .empty        (fifo_empty[i]),
        .almost_empty ()
      );
    end
  endgenerate

  // Combine overflow flags for reporting (sticky or instantaneous)
  assign error_overflow_o = |(fifo_full & lane_write_en);

  // -------------------------------------------------------------------------
  // 3. Round-Robin Arbiter & Multiplexer
  // -------------------------------------------------------------------------

  // Simple RR Arbiter
  // Scans starting from rr_ptr + 1
  always_comb begin
    grant_valid = 1'b0;
    grant_idx   = 2'd0;

    // Check 4 slots in order
    for (int k = 0; k < 4; k++) begin
      logic [1:0] check_idx;
      check_idx = rr_ptr + 2'(k);  // Wrap around is automatic for 2-bit

      if (!fifo_empty[check_idx] && !grant_valid) begin
        grant_valid = 1'b1;
        grant_idx   = check_idx;
      end
    end
  end

  // Update RR pointer (Point to next lane after the one served)
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      rr_ptr <= 2'd0;
    end else if (!soft_rst_n_i) begin
      rr_ptr <= 2'd0;
    end else begin
      if (grant_valid && fsm_ready_for_next) begin
        rr_ptr <= grant_idx + 2'd1;
      end
    end
  end

  // MUX to Feed FSM
  assign active_req_in = fifo_rdata[grant_idx];

  // FIFO Read Logic
  // Pop from the selected FIFO if FSM is ready to consume
  always_comb begin
    fifo_re = 4'b0;
    if (grant_valid && fsm_ready_for_next) begin
      fifo_re[grant_idx] = 1'b1;
    end
  end

  // -------------------------------------------------------------------------
  // 4. Read-Modify-Write FSM
  // -------------------------------------------------------------------------

  // State Register
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= ST_IDLE;
    end else if (!soft_rst_n_i) begin
      state <= ST_IDLE;
    end else begin
      state <= next_state;
    end
  end

  // Next State & Output Logic
  always_comb begin
    next_state         = state;
    cht_req_o          = 1'b0;
    cht_we_o           = 1'b0;
    cht_bank_o         = current_op.bank;
    cht_addr_o         = current_op.addr;
    cht_wdata_o        = '0;
    fsm_ready_for_next = 1'b0;

    case (state)
      ST_IDLE: begin
        fsm_ready_for_next = 1'b1;
        if (grant_valid) next_state = ST_READ;
      end

      ST_READ: begin
        cht_req_o = 1'b1;
        cht_we_o  = 1'b0;
        if (cht_grant_i) next_state = ST_WAIT_DATA;
      end

      ST_WAIT_DATA: begin
        next_state = ST_WRITE;
      end

      ST_WRITE: begin
        cht_req_o   = 1'b1;
        cht_we_o    = 1'b1;
        cht_wdata_o = {next_coll_cnt, next_noncoll_cnt};

        if (cht_grant_i) next_state = ST_IDLE;
      end
      default: next_state = ST_IDLE;
    endcase
  end

  // Datapath Registers
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      current_op <= '0;
      old_cnts   <= '0;
    end else if (!soft_rst_n_i) begin
      current_op <= '0;
      old_cnts   <= '0;
    end else begin
      if (state == ST_IDLE && grant_valid) begin
        current_op <= active_req_in;
      end
      if (state == ST_WAIT_DATA) begin
        old_cnts <= cht_rdata_i;
      end
    end
  end

endmodule

