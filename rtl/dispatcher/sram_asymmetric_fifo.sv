// Implementation Stage: Functional
// =============================================================================
// File: sram_asymmetric_fifo.sv
// Description: SRAM-based Asymmetric FIFO (320-bit Write / 80-bit Read)
//              Designed for high-capacity buffering using Block RAM.
//              - Input: 4 tasks parallel (320-bit)
//              - Output: 1 task serial (80-bit)
//              - Latency Hiding: Prefetches next line to ensure 0-cycle bubbles.
// =============================================================================

`timescale 1ns / 1ps

module sram_asymmetric_fifo
  import scopu_pkg::*;
#(
  parameter int INPUT_WIDTH = PARALLELISM, // 4
  parameter int DEPTH = 256                // Capacity in Lines (Total tasks = DEPTH * 4)
)
(
  input logic clk,
  input logic rst_n,
  input logic flush_i,

  // Write Port (Wide: INPUT_WIDTH Tasks)
  input  logic                        we_i,
  input  cdu_task_t [INPUT_WIDTH-1:0] wdata_i,
  output logic                        full_o,
  output logic                        prog_full_o,

  // Read Port (Narrow: 1 Task)
  input  logic      re_i,
  output cdu_task_t rdata_o,
  output logic      empty_o,
  output logic      rvalid_o
);

  localparam int TASK_BITS = $bits(cdu_task_t);
  localparam int LINE_WIDTH = INPUT_WIDTH * TASK_BITS;
  localparam int ADDR_WIDTH = $clog2(DEPTH);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================

  // SRAM Signals
  logic                    sram_we_n;
  logic [ADDR_WIDTH-1:0]   sram_waddr;
  logic [LINE_WIDTH-1:0]   sram_wdata;
  logic                    sram_re_n;
  logic [ADDR_WIDTH-1:0]   sram_raddr;
  logic [LINE_WIDTH-1:0]   sram_rdata;

  // Pointers for SRAM Lines
  logic [ADDR_WIDTH:0]     wr_ptr;
  logic [ADDR_WIDTH:0]     rd_ptr;
  
  // Output Buffer / Serializer
  logic [LINE_WIDTH-1:0]   out_reg;
  logic                    out_valid;
  logic [$clog2(INPUT_WIDTH)-1:0] sub_ptr;
  
  // Status
  logic                    sram_empty;
  logic                    sram_full;
  logic                    sram_read_happened;
  logic                    fetch_req;

  // =========================================================================
  // SRAM Instantiation
  // =========================================================================
  // Using sram_sdp (Simple Dual Port, 1-cycle Read Latency)
  sram_sdp #(
    .DATA_WIDTH(LINE_WIDTH),
    .DEPTH(DEPTH)
  ) u_sram (
    .clk(clk),
    .we_n(sram_we_n),
    .waddr(sram_waddr),
    .din(sram_wdata),
    .re_n(sram_re_n),
    .raddr(sram_raddr),
    .dout(sram_rdata)
  );

  // =========================================================================
  // Write Logic (Standard FIFO)
  // =========================================================================
  assign sram_full = (wr_ptr[ADDR_WIDTH-1:0] == rd_ptr[ADDR_WIDTH-1:0]) &&
                     (wr_ptr[ADDR_WIDTH] != rd_ptr[ADDR_WIDTH]);
  
  assign full_o      = sram_full;
  // Programmable full at ~90% capacity to give plenty of warning
  assign prog_full_o = (wr_ptr - rd_ptr) >= (DEPTH - 16);

  assign sram_we_n   = ~(we_i && !sram_full);
  assign sram_waddr  = wr_ptr[ADDR_WIDTH-1:0];
  assign sram_wdata  = wdata_i;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) wr_ptr <= '0;
    else if (flush_i) wr_ptr <= '0;
    else if (!sram_we_n) wr_ptr <= wr_ptr + 1;
  end

  // =========================================================================
  // Read Logic (Line Fetch + Serializer)
  // =========================================================================
  assign sram_empty = (wr_ptr == rd_ptr);
  
  // Logic to determine if we need to fetch a new line from SRAM
  // Conditions:
  // 1. Output buffer is empty (!out_valid) AND SRAM has data (!sram_empty)
  // 2. Output buffer is valid, but we are reading the LAST sub-item, AND SRAM has data.
  //    (Seamless handover to hide latency)
  assign fetch_req = !sram_empty && (
                     (!out_valid) || 
                     (out_valid && re_i && sub_ptr == ($clog2(INPUT_WIDTH)'(INPUT_WIDTH-1)))
                     );

  assign sram_re_n  = ~fetch_req;
  assign sram_raddr = rd_ptr[ADDR_WIDTH-1:0];

  // Update SRAM Line Read Pointer
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) rd_ptr <= '0;
    else if (flush_i) rd_ptr <= '0;
    else if (fetch_req) rd_ptr <= rd_ptr + 1;
  end

  // Track if a read occurred to latch data in next cycle
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) sram_read_happened <= 1'b0;
    else if (flush_i) sram_read_happened <= 1'b0;
    else sram_read_happened <= fetch_req;
  end

  // Output Buffer & Sub-Pointer Control
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      out_valid <= 1'b0;
      sub_ptr   <= '0;
      out_reg   <= '0;
    end else if (flush_i) begin
      out_valid <= 1'b0;
      sub_ptr   <= '0;
      out_reg   <= '0;
    end else begin
      // Data Latch Logic (Priority over consumption)
      if (sram_read_happened) begin
        out_reg   <= sram_rdata;
        out_valid <= 1'b1;
        sub_ptr   <= '0; // Reset sub-pointer on new line
      end else begin
        // Normal Consumption
        if (out_valid && re_i) begin
           if (sub_ptr == ($clog2(INPUT_WIDTH)'(INPUT_WIDTH-1))) begin
             // Last item consumed. 
             // If we didn't fetch new data (sram_read_happened=0), go invalid
             out_valid <= 1'b0; 
           end else begin
             sub_ptr <= sub_ptr + 1;
           end
        end
      end
    end
  end

  // =========================================================================
  // Output Interface Assignments
  // =========================================================================
  assign empty_o = !out_valid;
  
  // Extract task based on sub_ptr
  // Note: Little-endian packing assumed. sub_ptr=0 is LSBs.
  assign rdata_o = out_reg[sub_ptr * TASK_BITS +: TASK_BITS];
  
  // Read Valid output (1-cycle latency from re_i as per spec/typical behavior)
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) rvalid_o <= 1'b0;
    else if (flush_i) rvalid_o <= 1'b0;
    else rvalid_o <= re_i && out_valid;
  end

endmodule
