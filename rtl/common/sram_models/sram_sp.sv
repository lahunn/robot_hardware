// Implementation Stage: Functional Model
// =============================================================================
// File: sram_sp.sv
// Description: Parameterizable Single Port SRAM Macro Model
//              Standard interface: Active low Chip Enable (CEn) & Write Enable (WEn).
//              Wraps technology macros if USE_SRAM_MACROS is defined.
// =============================================================================

`timescale 1ns/1ps

module sram_sp #(
    parameter int DATA_WIDTH = 32,
    parameter int DEPTH      = 1024
)(
    input  logic                        clk,
    input  logic                        ce_n,  // Chip Enable (Active Low)
    input  logic                        we_n,  // Write Enable (Active Low)
    input  logic [$clog2(DEPTH)-1:0]    addr,
    input  logic [DATA_WIDTH-1:0]       din,
    output logic [DATA_WIDTH-1:0]       dout
);

`ifdef USE_SRAM_MACROS
    generate
        if (DATA_WIDTH == 8 && DEPTH == 512) begin : gen_macro_512x8
            sram_512x8_sp u_macro (
                .clk0 (clk),
                .csb0 (ce_n),
                .web0 (we_n),
                .addr0(addr),
                .din0 (din),
                .dout0(dout)
            );
        end
        else if (DATA_WIDTH == 24 && DEPTH == 256) begin : gen_macro_256x24
            sram_256x24 u_macro (
                .clk0 (clk),
                .csb0 (ce_n),
                .web0 (we_n),
                .addr0(addr),
                .din0 (din),
                .dout0(dout)
            );
        end
        else if (DATA_WIDTH == 32 && DEPTH == 1024) begin : gen_macro_1024x32
            sram_1024x32 u_macro (
                .clk0 (clk),
                .csb0 (ce_n),
                .web0 (we_n),
                .addr0(addr),
                .din0 (din),
                .dout0(dout)
            );
        end
        else begin : gen_behavioral
            // Fallback if no macro matches (including 16x256 and 16x224 which are better as regs)
            logic [DATA_WIDTH-1:0] mem [DEPTH];
            logic [DATA_WIDTH-1:0] dout_reg;

            always_ff @(posedge clk) begin
                if (!ce_n) begin
                    if (!we_n) begin
                        mem[addr] <= din;
                        dout_reg  <= 'x;
                    end else begin
                        dout_reg <= mem[addr];
                    end
                end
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

    always_ff @(posedge clk) begin
        if (!ce_n) begin
            // Write Operation
            if (!we_n) begin
                mem[addr] <= din;
                dout_reg  <= 'x; // Output undefined/unknown during write
            end
            // Read Operation
            else begin
                dout_reg <= mem[addr];
            end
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
