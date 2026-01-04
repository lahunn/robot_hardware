// =============================================================================
// File: local_geom_sram.sv
// Description: Wide-word (256-bit) SRAM wrapper for Sphere Geometry
//              Includes Link Look-Up Table (LLUT) and Assembly Buffer.
// =============================================================================

module local_geom_sram import scopu_pkg::*; (
    input  logic        clk,
    input  logic        rst_n,

    // Configuration Port (AXI Stream-like)
    input  logic        cfg_we_i,
    input  logic [11:0] cfg_addr_i, // Byte offset
    input  logic [31:0] cfg_wdata_i,
    
    // Read Port (Wide for SGU)
    input  logic        read_req_i,
    input  logic [3:0]  link_id_i,  // Current Link
    input  logic [5:0]  burst_cnt_i, // Burst offset
    output logic [255:0] rdata_o,   // 4 Spheres (64-bit each)
    output logic [5:0]   total_spheres_o // For this link
);

    // -------------------------------------------------------------------------
    // 1. Link Look-Up Table (LLUT)
    // Stores {Start_Row, Count} for each of 16 links
    // -------------------------------------------------------------------------
    typedef struct packed {
        logic [3:0] start_row; // 0-15
        logic [5:0] count;     // 0-63
    } llut_entry_t;

    llut_entry_t [15:0] llut;

    // -------------------------------------------------------------------------
    // 2. Assembly Buffer (for 32-bit -> 256-bit write)
    // -------------------------------------------------------------------------
    logic [255:0] asm_buf;
    logic [2:0]   asm_ptr; // 0-7 (32-bit words)
    logic [3:0]   sram_wr_addr;
    logic         sram_we;

    // -------------------------------------------------------------------------
    // 3. Main SRAM (256-bit x 16)
    // -------------------------------------------------------------------------
    logic [255:0] mem [15:0];

    // -------------------------------------------------------------------------
    // Configuration Logic (Write)
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            asm_ptr <= '0;
            sram_we <= 1'b0;
            // Reset LLUT? Maybe not necessary if cfg overwrites.
        end else begin
            sram_we <= 1'b0; // Pulse

            if (cfg_we_i) begin
                // Decode Address
                // 0x000 - 0x07F: LLUT Config (128 bytes)
                // 0x080 - .... : Sphere Data
                
                if (cfg_addr_i < 12'h080) begin
                    // Writing LLUT (Each entry is 16 bits?)
                    // Simplified: Assume 32-bit write updates one entry
                    // Addr >> 2 = Index
                    int idx = cfg_addr_i[5:2];
                    llut[idx] <= cfg_wdata_i[9:0]; // {start_row, count}
                end else begin
                    // Writing Sphere Data to Buffer
                    // Simplistic Assembly: Fill buffer then write
                    asm_buf[32*asm_ptr +: 32] <= cfg_wdata_i;
                    
                    if (asm_ptr == 7) begin
                        asm_ptr <= 0;
                        sram_wr_addr <= (cfg_addr_i - 12'h080) >> 5; // Calculate Row
                        sram_we <= 1'b1;
                    end else begin
                        asm_ptr <= asm_ptr + 1;
                    end
                end
            end
        end
    end

    if (sram_we) begin
        mem[sram_wr_addr] <= asm_buf;
    end

    // -------------------------------------------------------------------------
    // Read Logic (SGU)
    // -------------------------------------------------------------------------
    logic [3:0] start_row;
    
    always_comb begin
        start_row = llut[link_id_i].start_row;
        total_spheres_o = llut[link_id_i].count;
    end

    logic [3:0] final_addr;
    assign final_addr = start_row + burst_cnt_i;

    always_ff @(posedge clk) begin
        if (read_req_i) begin
            rdata_o <= mem[final_addr];
        end
    end

endmodule
