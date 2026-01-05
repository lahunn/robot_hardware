// Implementation Stage: Functional
// =============================================================================
// File: sram_1024x32_sp.sv
// Description: Behavioral Single Port SRAM Model
// Project: S-COPU Hardware Accelerator
// =============================================================================

`timescale 1ns/1ps

module sram_1024x32_sp #(
    parameter int ADDR_WIDTH = 10,
    parameter int DATA_WIDTH = 32
)(
    input  logic                  clk,
    input  logic                  rst_n, // Not used in typical SRAM but good for model reset
    input  logic [ADDR_WIDTH-1:0] addr_i,
    input  logic                  we_i,
    input  logic [DATA_WIDTH-1:0] data_i,
    output logic [DATA_WIDTH-1:0] data_o
);

    localparam DEPTH = 1 << ADDR_WIDTH;

    logic [DATA_WIDTH-1:0] mem [DEPTH-1:0];
    logic [DATA_WIDTH-1:0] rdata_reg;

    always_ff @(posedge clk) begin
        if (we_i) begin
            mem[addr_i] <= data_i;
        end
        rdata_reg <= mem[addr_i];
    end
    
    assign data_o = rdata_reg;

    // Optional: Initialize memory for simulation
    initial begin
        for (int i = 0; i < DEPTH; i++) begin
            mem[i] = '0;
        end
    end

endmodule
