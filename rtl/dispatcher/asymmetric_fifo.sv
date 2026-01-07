// Implementation Stage: Optimized
// =============================================================================
// File: asymmetric_fifo.sv
// Description: Asymmetric FIFO (320-bit Write / 80-bit Read)
//              Writes 4 tasks at once, Reads 1 task at a time.
// =============================================================================

`timescale 1ns / 1ps

module asymmetric_fifo
  import scopu_pkg::*;
#(
  parameter int INPUT_WIDTH = PARALLELISM, // Number of parallel tasks input
  parameter int DEPTH = 16                 // Number of lines
)
(
  input logic clk,
  input logic rst_n,
  input logic flush_i,

  // Write Port (Wide: INPUT_WIDTH Tasks)
  input  logic                    we_i,
  input  cdu_task_t [INPUT_WIDTH-1:0] wdata_i,
  output logic                    full_o,
  output logic                    prog_full_o, // Watermark

  // Read Port (Narrow: 1 Task)
  input  logic      re_i,
  output cdu_task_t rdata_o,
  output logic      empty_o,
  output logic      rvalid_o  // Output data valid
);

  localparam int TASK_BITS = $bits(cdu_task_t);
  localparam int LINE_WIDTH = INPUT_WIDTH * TASK_BITS;
  localparam int ADDR_WIDTH = $clog2(DEPTH);
  localparam int SUB_ADDR_WIDTH = $clog2(INPUT_WIDTH);

  // Memory
  logic [LINE_WIDTH-1:0] mem [DEPTH-1:0];

  // Pointers
  // wr_ptr counts lines
  logic [ADDR_WIDTH:0] wr_ptr; 
  
  // rd_ptr counts individual items
  // Total items = DEPTH * INPUT_WIDTH
  // rd_ptr width needs to cover all items + wrap bit
  logic [ADDR_WIDTH + SUB_ADDR_WIDTH : 0] rd_ptr;

  // Internal Signals
  logic [ADDR_WIDTH-1:0] wr_addr;
  
  logic [ADDR_WIDTH-1:0] rd_line_addr;
  logic [SUB_ADDR_WIDTH-1:0] rd_sub_addr;
  logic [LINE_WIDTH-1:0] rd_line_data;

  // Logic
  assign wr_addr = wr_ptr[ADDR_WIDTH-1:0];
  
  // Split rd_ptr into line index and sub-index
  assign rd_line_addr = rd_ptr[ADDR_WIDTH + SUB_ADDR_WIDTH - 1 : SUB_ADDR_WIDTH];
  assign rd_sub_addr  = rd_ptr[SUB_ADDR_WIDTH - 1 : 0];

  // Full/Empty Logic
  // Convert wr_ptr to item count for comparison? Or convert rd_ptr to line count?
  // Easier to convert wr_ptr to item domain for full/empty check
  
  logic [ADDR_WIDTH + SUB_ADDR_WIDTH : 0] wr_ptr_items;
  assign wr_ptr_items = {wr_ptr, {SUB_ADDR_WIDTH{1'b0}}};

  assign empty_o = (wr_ptr_items == rd_ptr);
  
  // Full when write pointer catches up to read pointer (in line domain)
  // We need to be careful. If rd_ptr is in the middle of a line, that line is still "occupied" 
  // from a write perspective until fully read? 
  // Usually asymmetric FIFO: Write is line-based. Full if no free lines.
  // A line is free if all items in it have been read.
  
  // Let's stick to the previous implementation style but parameterized.
  // Previous: 
  // logic [ADDR_WIDTH+2:0] rd_ptr; 
  // rd_line_ptr_shifted = rd_ptr >> 2;
  
  logic [ADDR_WIDTH:0] rd_line_ptr_shifted;
  assign rd_line_ptr_shifted = rd_ptr[ADDR_WIDTH + SUB_ADDR_WIDTH : SUB_ADDR_WIDTH];

  assign full_o = (wr_ptr[ADDR_WIDTH-1:0] == rd_line_ptr_shifted[ADDR_WIDTH-1:0]) &&
                  (wr_ptr[ADDR_WIDTH] != rd_line_ptr_shifted[ADDR_WIDTH]);

  // Memory Write
  always_ff @(posedge clk) begin
    if (we_i && !full_o) begin
      mem[wr_addr] <= wdata_i;
    end
  end

  // Pointers Update
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      wr_ptr <= '0;
      rd_ptr <= '0;
    end else if (flush_i) begin
      wr_ptr <= '0;
      rd_ptr <= '0;
    end else begin
      if (we_i && !full_o) begin
        wr_ptr <= wr_ptr + 1;
      end
      if (re_i && !empty_o) begin
        rd_ptr <= rd_ptr + 1;
      end
    end
  end

  // Memory Read
  assign rd_line_data = mem[rd_line_addr];
  
  // Mux to select sub-item
  // wdata_i is [INPUT_WIDTH-1:0], so index 0 is LSB.
  // rd_sub_addr 0 should select index 0.
  assign rdata_o = rd_line_data[rd_sub_addr * TASK_BITS +: TASK_BITS];

  // Output Valid
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) rvalid_o <= 1'b0;
    else if (flush_i) rvalid_o <= 1'b0;
    else rvalid_o <= re_i && !empty_o;
  end
  
  // Prog Full (Watermark)
  // Simple approximation: Full if > (DEPTH - 2) lines used
  logic [ADDR_WIDTH:0] line_usage;
  assign line_usage = wr_ptr - rd_line_ptr_shifted;
  assign prog_full_o = (line_usage >= (ADDR_WIDTH+1)'(DEPTH - 2));

endmodule
