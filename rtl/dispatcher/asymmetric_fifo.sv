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
  parameter int INPUT_WIDTH = PARALLELISM,
  parameter int DEPTH = 16
)
(
  input logic clk,
  input logic rst_n,
  input logic flush_i,

  // Write Port (Wide: INPUT_WIDTH Tasks)
  input  logic                    we_i,
  input  cdu_task_t [INPUT_WIDTH-1:0] wdata_i,
  output logic                    full_o,
  output logic                    prog_full_o,

  // Read Port (Narrow: 1 Task)
  input  logic      re_i,
  output cdu_task_t rdata_o,
  output logic      empty_o,
  output logic      rvalid_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  localparam int TASK_BITS = $bits(cdu_task_t);
  localparam int LINE_WIDTH = INPUT_WIDTH * TASK_BITS;
  localparam int ADDR_WIDTH = $clog2(DEPTH);
  localparam int SUB_ADDR_WIDTH = $clog2(INPUT_WIDTH);

  // Memory array
  logic [LINE_WIDTH-1:0] mem [DEPTH-1:0];

  // Pointers: Write counts lines, Read counts individual items
  logic [ADDR_WIDTH:0] wr_ptr; 
  logic [ADDR_WIDTH + SUB_ADDR_WIDTH : 0] rd_ptr;

  // Address/index extraction
  logic [ADDR_WIDTH-1:0] wr_addr;
  logic [ADDR_WIDTH-1:0] rd_line_addr;
  logic [SUB_ADDR_WIDTH-1:0] rd_sub_addr;
  logic [LINE_WIDTH-1:0] rd_line_data;

  // Derived signals
  logic [ADDR_WIDTH + SUB_ADDR_WIDTH : 0] wr_ptr_items;
  logic [ADDR_WIDTH:0] rd_line_ptr_shifted;
  logic [ADDR_WIDTH:0] line_usage;

  // =========================================================================
  // Address/Index Assignments
  // =========================================================================
  assign wr_addr = wr_ptr[ADDR_WIDTH-1:0];
  assign rd_line_addr = rd_ptr[ADDR_WIDTH + SUB_ADDR_WIDTH - 1 : SUB_ADDR_WIDTH];
  assign rd_sub_addr  = rd_ptr[SUB_ADDR_WIDTH - 1 : 0];
  assign wr_ptr_items = {wr_ptr, {SUB_ADDR_WIDTH{1'b0}}};
  assign rd_line_ptr_shifted = rd_ptr[ADDR_WIDTH + SUB_ADDR_WIDTH : SUB_ADDR_WIDTH];

  // =========================================================================
  // Full/Empty Logic
  // =========================================================================
  assign empty_o = (wr_ptr_items == rd_ptr);
  assign full_o = (wr_ptr[ADDR_WIDTH-1:0] == rd_line_ptr_shifted[ADDR_WIDTH-1:0]) &&
                  (wr_ptr[ADDR_WIDTH] != rd_line_ptr_shifted[ADDR_WIDTH]);

  // Programmable Full (Watermark)
  assign line_usage = wr_ptr - rd_line_ptr_shifted;
  assign prog_full_o = (line_usage >= (ADDR_WIDTH+1)'(DEPTH - 2));

  // =========================================================================
  // Memory Read Data Assignment
  // =========================================================================
  assign rd_line_data = mem[rd_line_addr];
  assign rdata_o = rd_line_data[rd_sub_addr * TASK_BITS +: TASK_BITS];

  // =========================================================================
  // Sequential Logic: Memory Write
  // =========================================================================
  always_ff @(posedge clk) begin
    if (we_i && !full_o) begin
      mem[wr_addr] <= wdata_i;
    end
  end

  // =========================================================================
  // Sequential Logic: Pointer Update
  // =========================================================================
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

  // =========================================================================
  // Sequential Logic: Read Valid Flag
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      rvalid_o <= 1'b0;
    end else if (flush_i) begin
      rvalid_o <= 1'b0;
    end else begin
      rvalid_o <= re_i && !empty_o;
    end
  end

endmodule
