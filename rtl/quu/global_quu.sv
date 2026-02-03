// Implementation Stage: Functional
// =============================================================================
// File: global_quu.sv
// Description: Global Query Update Unit (Cluster Controller)
//              - Aggregates CHT updates from all S-COPU nodes.
//              - Maintains the Master CHT (Source of Truth).
//              - Broadcasts write updates to all nodes to ensure consistency.
// =============================================================================

`timescale 1ns / 1ps

module global_quu
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_n_i,

  // 1. Upstream Interface (From N S-COPU Nodes)
  input  logic            [NUM_SCOPU_CORES-1:0] update_req_valid_i,
  input  quu_update_req_t [NUM_SCOPU_CORES-1:0] update_req_data_i,
  output logic            [NUM_SCOPU_CORES-1:0] update_req_ready_o,

  // 2. Downstream Interface (Broadcast to all S-COPUs)
  output cht_write_req_t                        broadcast_cmd_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  localparam int RR_WIDTH = $clog2(NUM_SCOPU_CORES);

  // Arbiter Signals
  logic            [RR_WIDTH-1:0] rr_ptr;
  logic            [RR_WIDTH-1:0] grant_idx;
  logic                           grant_valid;
  logic                           fsm_idle;

  // Datapath Registers
  quu_update_req_t                active_req;
  // logic                           req_latched;

  // Master CHT Signals
  logic [CHT_NUM_BANKS-1:0]       bank_en;
  logic [CHT_NUM_BANKS-1:0]       bank_we; // active low effectively
  logic [CHT_NUM_BANKS-1:0][ 8:0] bank_addr;
  logic [CHT_NUM_BANKS-1:0][ 7:0] bank_wdata;
  logic [CHT_NUM_BANKS-1:0][ 7:0] bank_rdata;

  // RMW Logic
  logic [ 7:0]                    old_cnts;
  logic [ 3:0]                    next_coll_cnt;
  logic [ 3:0]                    next_noncoll_cnt;
  logic [ 7:0]                    new_cnts;

  // FSM
  typedef enum logic [1:0] {
    ST_IDLE,
    ST_READ,
    ST_WAIT_DATA,
    ST_WRITE
  } state_t;

  state_t state, next_state;

  // =========================================================================
  // 1. Round-Robin Arbiter
  // =========================================================================
  
  // Find next request
  always_comb begin
    grant_valid = 1'b0;
    grant_idx   = '0;
    for (int k = 0; k < NUM_SCOPU_CORES; k++) begin
      logic [RR_WIDTH-1:0] check_idx;
      check_idx = rr_ptr + RR_WIDTH'(k);
      if (update_req_valid_i[check_idx] && !grant_valid) begin
        grant_valid = 1'b1;
        grant_idx   = check_idx;
      end
    end
  end

  // Update pointer
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) rr_ptr <= '0;
    else if (!soft_rst_n_i) rr_ptr <= '0;
    else if (grant_valid && fsm_idle) rr_ptr <= grant_idx + 1'b1;
  end

  // Backpressure
  always_comb begin
    update_req_ready_o = '0;
    if (grant_valid && fsm_idle) begin
      update_req_ready_o[grant_idx] = 1'b1;
    end
  end

  // Latch Request
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) active_req <= '0;
    else if (!soft_rst_n_i) active_req <= '0;
    else if (grant_valid && fsm_idle) active_req <= update_req_data_i[grant_idx];
  end

  // =========================================================================
  // 2. RMW FSM
  // =========================================================================

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) state <= ST_IDLE;
    else if (!soft_rst_n_i) state <= ST_IDLE;
    else state <= next_state;
  end

  always_comb begin
    next_state = state;
    case (state)
      ST_IDLE:      if (grant_valid) next_state = ST_READ;
      ST_READ:      next_state = ST_WAIT_DATA;
      ST_WAIT_DATA: next_state = ST_WRITE;
      ST_WRITE:     next_state = ST_IDLE;
      default:      next_state = ST_IDLE;
    endcase
  end

  assign fsm_idle = (state == ST_IDLE);

  // =========================================================================
  // 3. Counter Arithmetic
  // =========================================================================
  
  always_comb begin
    // Mux read data from the active bank
    old_cnts = bank_rdata[active_req.bank];
  end

  always_comb begin
    next_coll_cnt = old_cnts[7:4];
    if (active_req.collision && (next_coll_cnt < 4'd15)) begin
      next_coll_cnt = old_cnts[7:4] + 4'd1;
    end
  end

  always_comb begin
    next_noncoll_cnt = old_cnts[3:0];
    if (!active_req.collision && (next_noncoll_cnt < 4'd15)) begin
      next_noncoll_cnt = old_cnts[3:0] + 4'd1;
    end
  end

  assign new_cnts = {next_coll_cnt, next_noncoll_cnt};

  // =========================================================================
  // 4. Master CHT Memory Control
  // =========================================================================

  always_comb begin
    bank_en    = '0; // active high
    bank_we    = '0; // active high (inverted for sram_sp)
    bank_addr  = '{default: '0};
    bank_wdata = '{default: '0};

    if (state == ST_READ) begin
      bank_en[active_req.bank]   = 1'b1;
      bank_we[active_req.bank]   = 1'b0; // Read
      bank_addr[active_req.bank] = active_req.addr;
    end else if (state == ST_WRITE) begin
      bank_en[active_req.bank]   = 1'b1;
      bank_we[active_req.bank]   = 1'b1; // Write
      bank_addr[active_req.bank] = active_req.addr;
      bank_wdata[active_req.bank] = new_cnts;
    end
  end

  // Instantiate 8 Banks
  generate
    for (genvar i = 0; i < CHT_NUM_BANKS; i++) begin : gen_master_banks
      sram_sp #(
        .DATA_WIDTH(8),
        .DEPTH     (CHT_BANK_DEPTH)
      ) u_master_bank (
        .clk (clk),
        .ce_n(~bank_en[i]),
        .we_n(~bank_we[i]),
        .addr(bank_addr[i]),
        .din (bank_wdata[i]),
        .dout(bank_rdata[i])
      );
    end
  endgenerate

  // =========================================================================
  // 5. Broadcast Output
  // =========================================================================

  always_comb begin
    broadcast_cmd_o = '0;
    if (state == ST_WRITE) begin
      broadcast_cmd_o.we   = 1'b1;
      broadcast_cmd_o.bank = active_req.bank;
      broadcast_cmd_o.addr = active_req.addr;
      broadcast_cmd_o.data = new_cnts;
    end
  end

endmodule
