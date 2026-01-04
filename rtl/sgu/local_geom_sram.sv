// =============================================================================
// File: local_geom_sram.sv
// Description: Wide-word (256-bit) SRAM wrapper for Sphere Geometry
//              Includes Link Look-Up Table (LLUT) and Assembly Buffer.
// =============================================================================

`timescale 1ns/1ps

module local_geom_sram 
    import scopu_pkg::*,
           fixed_point_pkg::*;
(
    input  logic        clk,
    input  logic        rst_n,

    // Configuration Port (AXI Stream-like)
    input  logic        cfg_we_i,
    input  logic [11:0] cfg_addr_i, // Byte offset
    input  logic [31:0] cfg_wdata_i,
    
    // Read Port (Wide for SGU)
    input  logic        read_req_i,
    input  logic [3:0]  link_id_i,   // Current Link
    input  logic [5:0]  row_idx_i,   // Relative row index for this link (0, 1, 2...)
    
    output logic [255:0] rdata_o,    // 4 Spheres (64-bit each)
    output logic [5:0]   count_o     // Total sphere count for this link (from LLUT)
);

    // -------------------------------------------------------------------------
    // 1. Link Look-Up Table (LLUT)
    // Stores {Start_Row, Count} for each of 16 links
    // -------------------------------------------------------------------------
    typedef struct packed {
        logic [3:0] start_row; // 0-15 (SRAM row index)
        logic [5:0] count;     // 0-63 (Total spheres)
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
    // 16 rows * 4 spheres/row = 64 spheres total (MAX_SPHERES)
    // -------------------------------------------------------------------------
    logic [255:0] mem [15:0];

    // -------------------------------------------------------------------------
    // Configuration Logic (Write)
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            asm_ptr <= '0;
            sram_we <= 1'b0;
            sram_wr_addr <= '0;
            asm_buf <= '0;
            for (int i=0; i<16; i++) begin
                llut[i] <= '0;
            end
        end else begin
            sram_we <= 1'b0; // Default

            if (cfg_we_i) begin
                // Decode Address
                // 0x000 - 0x07F: LLUT Config (128 bytes) -> 16 entries * 4 bytes (padded) ? 
                // Let's assume simple mapping: addr[5:2] is link index.
                
                if (cfg_addr_i < 12'h080) begin
                    // Writing LLUT
                    // Format of wdata: {22'b0, start_row[3:0], count[5:0]}
                    // Assign directly to the packed struct element
                    llut[cfg_addr_i[5:2]] <= cfg_wdata_i[9:0];
                end else begin
                    // Writing Sphere Data to Buffer
                    // 0x080 base. 
                    // We fill asm_buf 32-bits at a time.
                    // asm_ptr counts 0..7.
                    asm_buf[32*asm_ptr +: 32] <= cfg_wdata_i;
                    
                    if (asm_ptr == 3'd7) begin
                        asm_ptr <= '0;
                        // Calculate SRAM Row Address from config address
                        // (Addr - Base) / 32 bytes per row
                        sram_wr_addr <= (cfg_addr_i - 12'h080) >> 5; 
                        sram_we <= 1'b1;
                    end else begin
                        asm_ptr <= asm_ptr + 1;
                    end
                end
            end
        end
    end

    // Synchronous Write to Memory
    always_ff @(posedge clk) begin
        if (sram_we) begin
            mem[sram_wr_addr] <= asm_buf;
        end
    end

    // -------------------------------------------------------------------------
    // Read Logic (SGU)
    // -------------------------------------------------------------------------
    
    logic [3:0] abs_row_addr;
    
    always_comb begin
        // Calculate absolute row address
        // Start Row of Link + Relative Row Index
        abs_row_addr = llut[link_id_i].start_row + row_idx_i[3:0];
        count_o      = llut[link_id_i].count;
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rdata_o <= '0;
        end else begin
            if (read_req_i) begin
                rdata_o <= mem[abs_row_addr];
            end
        end
    end

endmodule
