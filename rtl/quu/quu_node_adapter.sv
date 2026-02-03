// Project: S-COPU Hardware Accelerator
// =============================================================================
// File: quu_node_adapter.sv (Refactored for Global QUU Architecture)
// Description: QUU Node Adapter (Local Filter & Streamer)
//              - Performs Spatial Hashing on CDU Results.
//              - Filters updates based on Probabilistic Threshold.
//              - Buffers requests in per-lane FIFOs.
//              - Arbitrates and streams update requests to Global QUU.
// Note: DOES NOT perform CHT RMW. That is now centralized.
// =============================================================================

`timescale 1ns / 1ps

module quu_node_adapter
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // From CDU Cluster (N Lanes)
  input logic        [NUM_CDUS-1:0] lane_valid_i,
  input cdu_result_t [NUM_CDUS-1:0] cdu_result_i,

  // Configuration
  input logic [15:0] cfg_prob_thresh_i,
  input logic        soft_rst_n_i,

  // To Global QUU (Request Stream)
  output logic            update_req_valid_o,
  output quu_update_req_t update_req_data_o,
  input  logic            update_req_ready_i,

  // Status (Backpressure to CDU if buffers full)
  output logic [NUM_CDUS-1:0] lane_ready_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  
  // LFSR & Lane processing
  logic            [15:0]      lfsr;
  logic            [NUM_CDUS-1:0][2:0] lane_bank_calc;
  logic            [NUM_CDUS-1:0][8:0] lane_addr_calc;
  logic            [NUM_CDUS-1:0]      lane_write_en;

  // Per-Lane FIFOs
  quu_update_req_t [NUM_CDUS-1:0]      fifo_wdata;
  quu_update_req_t [NUM_CDUS-1:0]      fifo_rdata;
  logic            [NUM_CDUS-1:0]      fifo_we;
  logic            [NUM_CDUS-1:0]      fifo_re;
  logic            [NUM_CDUS-1:0]      fifo_full;
  logic            [NUM_CDUS-1:0]      fifo_empty;

  // Arbiter (Local Round-Robin to merge N CDU lanes to 1 Output Stream)
  localparam int RR_WIDTH = $clog2(NUM_CDUS);
  logic            [RR_WIDTH-1:0] rr_ptr;
  logic            [RR_WIDTH-1:0] grant_idx;
  logic                           grant_valid;
  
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
    for (i = 0; i < NUM_CDUS; i++) begin : gen_lane_proc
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
      
      // Filter Logic:
      // Keep if Collision OR (Random < Threshold)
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
    for (i = 0; i < NUM_CDUS; i++) begin : gen_lane_fifo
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
        .DEPTH(QUU_UPDATE_Q_DEPTH)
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
  // 3. Round-Robin Arbiter & Output Streaming
  // =========================================================================

  // --- Grant Logic ---
  // Find first non-empty FIFO starting from rr_ptr
  always_comb begin
    grant_valid = 1'b0;
    grant_idx   = '0;
    for (int k = 0; k < NUM_CDUS; k++) begin
      logic [RR_WIDTH-1:0] check_idx;
      check_idx = rr_ptr + RR_WIDTH'(k);
      if (!fifo_empty[check_idx] && !grant_valid) begin
        grant_valid = 1'b1;
        grant_idx   = check_idx;
      end
    end
  end

  // --- Output Assignments ---
  always_comb begin
    update_req_valid_o = grant_valid;
  end

  always_comb begin
    update_req_data_o = fifo_rdata[grant_idx];
  end

  // --- FIFO Read Control ---
  // Pop only if we have a valid grant AND downstream is ready
  always_comb begin
    fifo_re = '0;
    if (grant_valid && update_req_ready_i) begin
      fifo_re[grant_idx] = 1'b1;
    end
  end

  // --- RR Pointer Update ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) rr_ptr <= '0;
    else if (!soft_rst_n_i) rr_ptr <= '0;
    else if (grant_valid && update_req_ready_i) rr_ptr <= grant_idx + 1'b1;
  end

endmodule
