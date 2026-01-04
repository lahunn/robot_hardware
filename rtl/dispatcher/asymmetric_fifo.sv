// =============================================================================
// File: asymmetric_fifo.sv
// Description: Asymmetric FIFO (320-bit Write / 80-bit Read)
//              Writes 4 tasks at once, Reads 1 task at a time.
// =============================================================================

module asymmetric_fifo import scopu_pkg::*; (
    input  logic         clk,
    input  logic         rst_n,

    // Write Port (Wide: 4 Tasks)
    input  logic         we_i,
    input  cdu_task_t [3:0] wdata_i,
    output logic         full_o,
    output logic         prog_full_o, // Watermark

    // Read Port (Narrow: 1 Task)
    input  logic         re_i,
    output cdu_task_t    rdata_o,
    output logic         empty_o,
    output logic         rvalid_o     // Output data valid
);

    // Parameters
    localparam DEPTH = 16; // 16 Lines of 320-bit = 64 Entries of 80-bit
    localparam ADDR_WIDTH = $clog2(DEPTH);

    // Memory
    logic [319:0] mem [DEPTH-1:0];

    // Pointers
    logic [ADDR_WIDTH:0] wr_ptr; // Line pointer
    logic [ADDR_WIDTH+1:0] rd_ptr; // Entry pointer (2 bits for sub-word selection)

    // Internal Signals
    logic [ADDR_WIDTH:0] wr_addr, rd_line_addr;
    logic [1:0]          rd_sub_addr;
    logic [319:0]        rd_line_data;

    assign wr_addr = wr_ptr[ADDR_WIDTH:0];
    assign rd_line_addr = rd_ptr[ADDR_WIDTH+1:2]; // Upper bits are line index
    assign rd_sub_addr  = rd_ptr[1:0];          // Lower 2 bits are sub-word index

    // -------------------------------------------------------------------------
    // Write Logic
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= '0;
        end else if (we_i && !full_o) begin
            mem[wr_ptr[ADDR_WIDTH-1:0]] <= wdata_i;
            wr_ptr <= wr_ptr + 1;
        end
    end

    // -------------------------------------------------------------------------
    // Read Logic
    // -------------------------------------------------------------------------
    // Standard RAM Read (Synchronous) - Assuming output logic handles muxing
    // Optimization: Since FPGA BRAMs are usually registered output, we read the whole line
    
    assign rd_line_data = mem[rd_ptr[ADDR_WIDTH+1:2]]; // Combinational read for now (Distributed RAM or RegFile)

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rd_ptr <= '0;
            rvalid_o <= 1'b0;
        end else if (re_i && !empty_o) begin
            rd_ptr <= rd_ptr + 1;
            rvalid_o <= 1'b1;
        end else begin
            rvalid_o <= 1'b0;
        end
    end

    // Output Mux
    always_comb begin
        case (rd_sub_addr)
            2'b00: rdata_o = rd_line_data[79:0];
            2'b01: rdata_o = rd_line_data[159:80];
            2'b10: rdata_o = rd_line_data[239:160];
            2'b11: rdata_o = rd_line_data[319:240];
        endcase
    end

    // -------------------------------------------------------------------------
    // Flags
    // -------------------------------------------------------------------------
    // Full/Empty Logic (Careful with different pointer widths)
    // Convert rd_ptr to line units for comparison
    logic [ADDR_WIDTH:0] rd_ptr_line;
    assign rd_ptr_line = rd_ptr[ADDR_WIDTH+1:2];

    assign full_o  = (wr_ptr[ADDR_WIDTH-1:0] == rd_ptr_line[ADDR_WIDTH-1:0]) && 
                     (wr_ptr[ADDR_WIDTH] != rd_ptr_line[ADDR_WIDTH]);
    
    assign empty_o = (wr_ptr[ADDR_WIDTH:0] == rd_ptr_line[ADDR_WIDTH:0]) &&
                     (rd_ptr[1:0] == 2'b00); // Only empty if we are at start of line? 
                     // Wait, this is tricky. 
                     // Simplified: Empty if Write Ptr == Read Ptr (Line) AND Read Sub == 0
                     // Actually, if we wrote 1 line, we have 4 items. 
                     // Read ptr increments 0,1,2,3. At 4, it matches Write Ptr 1 (in line units).
    
    // Better Full/Empty logic:
    // Compare Rd_Ptr (Entry units) with Wr_Ptr * 4 (Entry units)
    logic [ADDR_WIDTH+2:0] wr_ptr_expanded;
    logic [ADDR_WIDTH+2:0] rd_ptr_extended;
    
    assign wr_ptr_expanded = {wr_ptr, 2'b00};
    assign rd_ptr_extended = {1'b0, rd_ptr};

    // This is getting complicated. Let's stick to Line-based Full, Entry-based Empty.
    // FIFO is Full if Lines are full.
    // FIFO is Empty if Rd catches up to Wr (in total entries).
    
    assign empty_o = (wr_ptr_expanded == rd_ptr_extended);
    
    // Prog Full
    logic [ADDR_WIDTH:0] count_lines;
    assign count_lines = wr_ptr - rd_ptr_line;
    assign prog_full_o = (count_lines >= (DEPTH - 2));

endmodule
