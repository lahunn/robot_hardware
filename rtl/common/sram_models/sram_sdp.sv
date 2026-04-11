// Implementation Stage: Functional Model
// =============================================================================
// File: sram_sdp.sv
// Description: Simple Dual Port SRAM Macro Model (1 Read, 1 Write)
//              Independent Read and Write Ports.
//              Read Latency: 1 Cycle.
// =============================================================================

`timescale 1ns/1ps

module sram_sdp #(
    parameter int DATA_WIDTH = 32,
    parameter int DEPTH      = 1024
)(
    input  logic                        clk,
    
    // Write Port
    input  logic                        we_n,  // Write Enable (Active Low)
    input  logic [$clog2(DEPTH)-1:0]    waddr,
    input  logic [DATA_WIDTH-1:0]       din,
    
    // Read Port
    input  logic                        re_n,  // Read Enable (Active Low)
    input  logic [$clog2(DEPTH)-1:0]    raddr,
    output logic [DATA_WIDTH-1:0]       dout
);

`ifdef USE_SRAM_MACROS
    generate
        if (DATA_WIDTH == 320 && DEPTH == 64) begin : gen_macro_64x320
            // Note: Assuming macro supports 1R1W. If macro is 1RW, 
            // this needs a wrapper to handle ports.
            sram_64x320 u_macro (
                .clk0  (clk),
                .csb0  (we_n),
                .web0  (we_n),
                .addr0 (waddr),
                .din0  (din),
                .clk1  (clk),
                .csb1  (re_n),
                .addr1 (raddr),
                .dout1 (dout)
            );
        end
        else if (DATA_WIDTH == 112 && DEPTH == 1024) begin : gen_macro_1024x112
            sram_1024x112 u_macro (
                .clk0  (clk),
                .csb0  (we_n),
                .web0  (we_n),
                .addr0 (waddr),
                .din0  (din),
                .clk1  (clk),
                .csb1  (re_n),
                .addr1 (raddr),
                .dout1 (dout)
            );
        end
        else if (DATA_WIDTH == 8 && DEPTH == 512) begin : gen_macro_512x8
            sram_512x8 u_macro (
                .clk0  (clk),
                .csb0  (we_n),
                .addr0 (waddr),
                .din0  (din),
                .clk1  (clk),
                .csb1  (re_n),
                .addr1 (raddr),
                .dout1 (dout)
            );
        end
        else if (DATA_WIDTH == 1 && DEPTH == 512) begin : gen_macro_512x1
          sram_512x1 u_macro (
            .clk0  (clk),
            .csb0  (we_n),
            .addr0 (waddr),
            .din0  (din),
            .clk1  (clk),
            .csb1  (re_n),
            .addr1 (raddr),
            .dout1 (dout)
          );
        end
        else if (DATA_WIDTH == 32 && DEPTH == 64) begin : gen_macro_64x32
          sram_64x32 u_macro (
            .clk0  (clk),
            .csb0  (we_n),
            .web0  (we_n),
            .addr0 (waddr),
            .din0  (din),
            .clk1  (clk),
            .csb1  (re_n),
            .addr1 (raddr),
            .dout1 (dout)
          );
        end
        else begin : gen_behavioral
            logic [DATA_WIDTH-1:0] mem [DEPTH];
            logic [DATA_WIDTH-1:0] dout_reg;

            always_ff @(posedge clk) begin
                if (!we_n) mem[waddr] <= din;
                if (!re_n) dout_reg   <= mem[raddr];
            end
            assign dout = dout_reg;

            // synopsys translate_off
            initial begin
              for (int i = 0; i < DEPTH; i++) mem[i] = '0;
            end
            // synopsys translate_on
        end
    endgenerate
`else
  // =========================================================================
  // Behavioral Model
  // =========================================================================
  logic [DATA_WIDTH-1:0] mem [DEPTH];
  logic [DATA_WIDTH-1:0] dout_reg;

  // =========================================================================
  // Synchronous Write
  // =========================================================================
  always_ff @(posedge clk) begin
    if (!we_n) begin
      mem[waddr] <= din;
    end
  end

  // =========================================================================
  // Synchronous Read
  // =========================================================================
  always_ff @(posedge clk) begin
    if (!re_n) begin
      dout_reg <= mem[raddr];
    end
  end

  assign dout = dout_reg;

  // =========================================================================
  // Initialization (Simulation Only)
  // =========================================================================
  // synopsys translate_off
  initial begin
    for (int i = 0; i < DEPTH; i++) mem[i] = '0;
  end
  // synopsys translate_on
`endif

endmodule
