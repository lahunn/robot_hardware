// Implementation Stage: Functional
// =============================================================================
// File: skid_buffer.sv
// Description: Pipeline handshake buffer (Skid Buffer)
//              Breaks timing paths on Ready/Valid interface.
//              Full throughput (1 item per cycle).
// =============================================================================

`timescale 1ns/1ps

module skid_buffer #(
    parameter int WIDTH = 32
)(
    input  logic             clk,
    input  logic             rst_n,
    
    input  logic             valid_i,
    output logic             ready_o,
    input  logic [WIDTH-1:0] data_i,
    
    output logic             valid_o,
    input  logic             ready_i,
    output logic [WIDTH-1:0] data_o
);

    // Internal State
    logic [WIDTH-1:0] buf_data;
    logic             buf_valid;
    
    // Output registers
    logic [WIDTH-1:0] out_data;
    logic             out_valid;

    // Logic
    // We can accept input if we are not full (buf_valid is low)
    // OR if the output is moving (ready_i is high), effectively making room.
    // Actually, standard skid buffer:
    // - If output is ready, data flows to output register.
    // - If output is NOT ready, data flows to buffer (skid).
    // - If buffer is full, we are not ready.

    // State encoding:
    // 0: Empty
    // 1: Busy (Output valid, Buffer empty)
    // 2: Full (Output valid, Buffer valid)
    
    // However, a simpler implementation uses just the registers.
    
    assign ready_o = !buf_valid;
    assign valid_o = out_valid;
    assign data_o  = out_data;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            out_valid <= 1'b0;
            buf_valid <= 1'b0;
            out_data  <= '0;
            buf_data  <= '0;
        end else begin
            // Output Stage
            if (ready_i || !out_valid) begin
                // Output is accepting or empty
                if (buf_valid) begin
                    // Move from buffer to output
                    out_valid <= 1'b1;
                    out_data  <= buf_data;
                    buf_valid <= 1'b0;
                end else if (valid_i) begin
                    // Pass through from input
                    out_valid <= 1'b1;
                    out_data  <= data_i;
                end else begin
                    // Input empty, buffer empty -> Output becomes empty
                    out_valid <= 1'b0;
                end
            end
            
            // Buffer Stage
            // If output is stalled ( !ready_i && out_valid )
            // We accept into buffer if valid_i and buffer is empty
            if (!ready_i && out_valid && valid_i && !buf_valid) begin
                buf_valid <= 1'b1;
                buf_data  <= data_i;
            end
        end
    end

endmodule
