// Implementation Stage: Functional Model
// =============================================================================
// File: sram_dp.sv
// Description: Parameterizable True Dual Port SRAM Macro Model
//              Standard interface: Active low Chip Enable (CEn) & Write Enable (WEn).
//              Wraps technology macros if USE_SRAM_MACROS is defined.
// =============================================================================

`timescale 1ns/1ps

module sram_dp #(
    parameter int DATA_WIDTH = 32,
    parameter int DEPTH      = 1024
)(
    input  logic                        clk,
    
    // Port 0
    input  logic                        ce0_n,  // Chip Enable (Active Low)
    input  logic                        we0_n,  // Write Enable (Active Low)
    input  logic [$clog2(DEPTH)-1:0]    addr0,
    input  logic [DATA_WIDTH-1:0]       din0,
    output logic [DATA_WIDTH-1:0]       dout0,

    // Port 1
    input  logic                        ce1_n,  // Chip Enable (Active Low)
    input  logic                        we1_n,  // Write Enable (Active Low)
    input  logic [$clog2(DEPTH)-1:0]    addr1,
    input  logic [DATA_WIDTH-1:0]       din1,
    output logic [DATA_WIDTH-1:0]       dout1
);

`ifdef USE_SRAM_MACROS
    generate
        if (DATA_WIDTH == 26 && DEPTH == 1024) begin : gen_macro_1024x26
            sram_1024x26 u_macro (
                .clk0  (clk),
                .csb0  (ce0_n),
                .web0  (we0_n),
                .addr0 (addr0),
                .din0  (din0),
                .dout0 (dout0),
                .clk1  (clk),
                .csb1  (ce1_n),
                .web1  (we1_n),
                .addr1 (addr1),
                .din1  (din1),
                .dout1 (dout1)
            );
        end
        else begin : gen_behavioral
            logic [DATA_WIDTH-1:0] mem [DEPTH];
            logic [DATA_WIDTH-1:0] dout0_reg;
            logic [DATA_WIDTH-1:0] dout1_reg;

            always_ff @(posedge clk) begin
                if (!ce0_n) begin
                    if (!we0_n) begin
                        mem[addr0] <= din0;
                        dout0_reg  <= 'x; 
                    end else begin
                        dout0_reg <= mem[addr0];
                    end
                end
            end

            always_ff @(posedge clk) begin
                if (!ce1_n) begin
                    if (!we1_n) begin
                        mem[addr1] <= din1;
                        dout1_reg  <= 'x;
                    end else begin
                        dout1_reg <= mem[addr1];
                    end
                end
            end

            assign dout0 = dout0_reg;
            assign dout1 = dout1_reg;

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
    logic [DATA_WIDTH-1:0] dout0_reg;
    logic [DATA_WIDTH-1:0] dout1_reg;

    // Port 0 Operation
    always_ff @(posedge clk) begin
        if (!ce0_n) begin
            if (!we0_n) begin
                mem[addr0] <= din0;
                dout0_reg  <= 'x; 
            end else begin
                dout0_reg <= mem[addr0];
            end
        end
    end

    // Port 1 Operation
    always_ff @(posedge clk) begin
        if (!ce1_n) begin
            if (!we1_n) begin
                mem[addr1] <= din1;
                dout1_reg  <= 'x;
            end else begin
                dout1_reg <= mem[addr1];
            end
        end
    end

    assign dout0 = dout0_reg;
    assign dout1 = dout1_reg;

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
