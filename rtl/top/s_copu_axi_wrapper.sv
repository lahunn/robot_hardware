// Implementation Stage: Functional
// =============================================================================
// File: s_copu_axi_wrapper.sv
// Description: AXI4-Lite Slave Wrapper for S-COPU
// Handles AXI protocol and translates to internal Generic Bus
// =============================================================================

module s_copu_axi_wrapper (
    input  logic        clk,
    input  logic        rst_n,

    // AXI4-Lite Interface
    input  logic [31:0] s_axi_awaddr,
    input  logic        s_axi_awvalid,
    output logic        s_axi_awready,
    input  logic [31:0] s_axi_wdata,
    input  logic [ 3:0] s_axi_wstrb,
    input  logic        s_axi_wvalid,
    output logic        s_axi_wready,
    output logic [ 1:0] s_axi_bresp,
    output logic        s_axi_bvalid,
    input  logic        s_axi_bready,
    input  logic [31:0] s_axi_araddr,
    input  logic        s_axi_arvalid,
    output logic        s_axi_arready,
    output logic [31:0] s_axi_rdata,
    output logic [ 1:0] s_axi_rresp,
    output logic        s_axi_rvalid,
    input  logic        s_axi_rready,

    // Internal Generic Interface (To S-COPU Core)
    output logic        cfg_we_o,
    output logic [31:0] cfg_addr_o,
    output logic [31:0] cfg_wdata_o,
    input  logic [31:0] cfg_rdata_i
);

    // -------------------------------------------------------------------------
    // AXI State Machine / Logic
    // Simple implementation: 1 cycle latency for read/write
    // Fixed: Unified address driver and arbitration
    // -------------------------------------------------------------------------

    logic aw_en;
    
    // Internal signals for arbitration
    logic write_accepted;
    logic read_accepted;

    // AXI handshake conditions
    // Only accept write if we are not busy with read, or prioritize read?
    // Let's strictly arbitrate.
    
    // Write logic
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s_axi_awready <= 1'b0;
            s_axi_wready  <= 1'b0;
            s_axi_bvalid  <= 1'b0;
            aw_en         <= 1'b1;
            cfg_we_o      <= 1'b0;
            cfg_wdata_o   <= '0;
            write_accepted <= 1'b0;
        end else begin
            write_accepted <= 1'b0; // Pulse
            cfg_we_o       <= 1'b0;

            // Write Handshake
            // Ensure we don't conflict with Read acceptance if we share cfg_addr_o
            // We prioritize Read if both valid, or just logic order.
            // Here: independent ready generation, but cfg_addr_o needs care.
            
            if (~s_axi_awready && s_axi_awvalid && s_axi_wvalid && aw_en && ~s_axi_arvalid) begin
                // Simple arbitration: Block write if ARVALID is high (prioritize Read)
                // Or just proceed? If we proceed, we must own cfg_addr_o.
                
                s_axi_awready <= 1'b1;
                s_axi_wready  <= 1'b1;
                aw_en         <= 1'b0; 
                
                write_accepted <= 1'b1; // Trigger address update
                
                cfg_we_o      <= 1'b1;
                cfg_wdata_o   <= s_axi_wdata;
            end else begin
                s_axi_awready <= 1'b0;
                s_axi_wready  <= 1'b0;
                
                if (s_axi_bready && s_axi_bvalid) begin
                    aw_en <= 1'b1;
                end
            end

            // Response
            if (s_axi_awready && s_axi_wready && ~s_axi_bvalid) begin
                s_axi_bvalid <= 1'b1;
            end else if (s_axi_bready && s_axi_bvalid) begin
                s_axi_bvalid <= 1'b0;
            end
        end
    end

    assign s_axi_bresp = 2'b00; // OKAY

    // Read Channel
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s_axi_arready <= 1'b0;
            s_axi_rvalid  <= 1'b0;
            s_axi_rdata   <= '0;
            s_axi_rresp   <= 2'b00;
            read_accepted <= 1'b0;
        end else begin
            read_accepted <= 1'b0;

            if (~s_axi_arready && s_axi_arvalid) begin
                // Accept read
                s_axi_arready <= 1'b1;
                read_accepted <= 1'b1; 
            end else begin
                s_axi_arready <= 1'b0;
            end

            if (s_axi_arready && ~s_axi_rvalid) begin
                s_axi_rvalid <= 1'b1;
                s_axi_rdata  <= cfg_rdata_i; 
                s_axi_rresp  <= 2'b00; // OKAY
            end else if (s_axi_rvalid && s_axi_rready) begin
                s_axi_rvalid <= 1'b0;
            end
        end
    end

    // Unified Address Driver
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cfg_addr_o <= '0;
        end else begin
            if (~s_axi_arready && s_axi_arvalid) begin
                cfg_addr_o <= s_axi_araddr;
            end else if (~s_axi_awready && s_axi_awvalid && s_axi_wvalid && aw_en && ~s_axi_arvalid) begin
                cfg_addr_o <= s_axi_awaddr;
            end
        end
    end

endmodule