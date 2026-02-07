`timescale 1ns / 1ps

module axi_full_slave #(
    parameter integer C_S_AXI_ID_WIDTH     = 1,
    parameter integer C_S_AXI_DATA_WIDTH   = 32,
    parameter integer C_S_AXI_ADDR_WIDTH   = 16,
    parameter integer C_S_AXI_AWUSER_WIDTH = 1,
    parameter integer C_S_AXI_ARUSER_WIDTH = 1,
    parameter integer C_S_AXI_WUSER_WIDTH  = 1,
    parameter integer C_S_AXI_RUSER_WIDTH  = 1,
    parameter integer C_S_AXI_BUSER_WIDTH  = 1
) (
    // Global Clock Signal
    input  logic                                S_AXI_ACLK,
    // Global Reset Signal. This Signal is Active LOW
    input  logic                                S_AXI_ARESETN,

    // Write Address Channel
    input  logic [      C_S_AXI_ID_WIDTH-1 : 0] S_AXI_AWID,
    input  logic [    C_S_AXI_ADDR_WIDTH-1 : 0] S_AXI_AWADDR,
    input  logic [                       7 : 0] S_AXI_AWLEN,
    input  logic [                       2 : 0] S_AXI_AWSIZE,
    input  logic [                       1 : 0] S_AXI_AWBURST,
    input  logic                                S_AXI_AWLOCK,
    input  logic [                       3 : 0] S_AXI_AWCACHE,
    input  logic [                       2 : 0] S_AXI_AWPROT,
    input  logic [                       3 : 0] S_AXI_AWQOS,
    input  logic [                       3 : 0] S_AXI_AWREGION,
    input  logic [  C_S_AXI_AWUSER_WIDTH-1 : 0] S_AXI_AWUSER,
    input  logic                                S_AXI_AWVALID,
    output logic                                S_AXI_AWREADY,

    // Write Data Channel
    input  logic [    C_S_AXI_DATA_WIDTH-1 : 0] S_AXI_WDATA,
    input  logic [(C_S_AXI_DATA_WIDTH/8)-1 : 0] S_AXI_WSTRB,
    input  logic                                S_AXI_WLAST,
    input  logic [   C_S_AXI_WUSER_WIDTH-1 : 0] S_AXI_WUSER,
    input  logic                                S_AXI_WVALID,
    output logic                                S_AXI_WREADY,

    // Write Response Channel
    output logic [      C_S_AXI_ID_WIDTH-1 : 0] S_AXI_BID,
    output logic [                       1 : 0] S_AXI_BRESP,
    output logic [   C_S_AXI_BUSER_WIDTH-1 : 0] S_AXI_BUSER,
    output logic                                S_AXI_BVALID,
    input  logic                                S_AXI_BREADY,

    // Read Address Channel
    input  logic [      C_S_AXI_ID_WIDTH-1 : 0] S_AXI_ARID,
    input  logic [    C_S_AXI_ADDR_WIDTH-1 : 0] S_AXI_ARADDR,
    input  logic [                       7 : 0] S_AXI_ARLEN,
    input  logic [                       2 : 0] S_AXI_ARSIZE,
    input  logic [                       1 : 0] S_AXI_ARBURST,
    input  logic                                S_AXI_ARLOCK,
    input  logic [                       3 : 0] S_AXI_ARCACHE,
    input  logic [                       2 : 0] S_AXI_ARPROT,
    input  logic [                       3 : 0] S_AXI_ARQOS,
    input  logic [                       3 : 0] S_AXI_ARREGION,
    input  logic [  C_S_AXI_ARUSER_WIDTH-1 : 0] S_AXI_ARUSER,
    input  logic                                S_AXI_ARVALID,
    output logic                                S_AXI_ARREADY,

    // Read Data Channel
    output logic [      C_S_AXI_ID_WIDTH-1 : 0] S_AXI_RID,
    output logic [    C_S_AXI_DATA_WIDTH-1 : 0] S_AXI_RDATA,
    output logic [                       1 : 0] S_AXI_RRESP,
    output logic                                S_AXI_RLAST,
    output logic [   C_S_AXI_RUSER_WIDTH-1 : 0] S_AXI_RUSER,
    output logic                                S_AXI_RVALID,
    input  logic                                S_AXI_RREADY,

    // Internal Generic Configuration Bus (Output)
    output logic                                m_cfg_en,
    output logic                                m_cfg_we,
    output logic [                      31 : 0] m_cfg_addr,
    output logic [                      31 : 0] m_cfg_wdata,
    input  logic [                      31 : 0] m_cfg_rdata
);

    // AXI4FULL signals
    logic [ C_S_AXI_ADDR_WIDTH-1 : 0] axi_awaddr;
    logic                             axi_awready;
    logic                             axi_wready;
    logic [                    1 : 0] axi_bresp;
    logic [C_S_AXI_BUSER_WIDTH-1 : 0] axi_buser;
    logic                             axi_bvalid;
    logic [ C_S_AXI_ADDR_WIDTH-1 : 0] axi_araddr;
    logic                             axi_arready;
    logic [ C_S_AXI_DATA_WIDTH-1 : 0] axi_rdata;
    logic [                    1 : 0] axi_rresp;
    logic                             axi_rlast;
    logic [C_S_AXI_RUSER_WIDTH-1 : 0] axi_ruser;
    logic                             axi_rvalid;

    wire                              aw_wrap_en;
    wire                              ar_wrap_en;
    wire [                     31:0] aw_wrap_size;
    wire [                     31:0] ar_wrap_size;

    logic                             axi_awv_awr_flag;
    logic                             axi_arv_arr_flag;
    logic [                      7:0] axi_awlen_cntr;
    logic [                      7:0] axi_arlen_cntr;
    logic [                      1:0] axi_arburst;
    logic [                      1:0] axi_awburst;
    logic [                      7:0] axi_arlen;
    logic [                      7:0] axi_awlen;

    localparam integer ADDR_LSB = (C_S_AXI_DATA_WIDTH / 32) + 1;

    // I/O Connections assignments
    assign S_AXI_AWREADY = axi_awready;
    assign S_AXI_WREADY  = axi_wready;
    assign S_AXI_BRESP   = axi_bresp;
    assign S_AXI_BUSER   = axi_buser;
    assign S_AXI_BVALID  = axi_bvalid;
    assign S_AXI_ARREADY = axi_arready;
    assign S_AXI_RDATA   = axi_rdata;
    assign S_AXI_RRESP   = axi_rresp;
    assign S_AXI_RLAST   = axi_rlast;
    assign S_AXI_RUSER   = axi_ruser;
    assign S_AXI_RVALID  = axi_rvalid;
    assign S_AXI_BID     = S_AXI_AWID;
    assign S_AXI_RID     = S_AXI_ARID;

    // Cast to 32-bit for alignment with wrap_size
    assign aw_wrap_size  = 32'((C_S_AXI_DATA_WIDTH / 8) * (axi_awlen));
    assign ar_wrap_size  = 32'((C_S_AXI_DATA_WIDTH / 8) * (axi_arlen));
    assign aw_wrap_en    = ((32'(axi_awaddr) & aw_wrap_size) == aw_wrap_size);
    assign ar_wrap_en    = ((32'(axi_araddr) & ar_wrap_size) == ar_wrap_size);

    // Write Address Ready (axi_awready)
    always_ff @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN == 1'b0) begin
            axi_awready      <= 1'b0;
            axi_awv_awr_flag <= 1'b0;
        end else begin
            if (~axi_awready && S_AXI_AWVALID && ~axi_awv_awr_flag && ~axi_arv_arr_flag) begin
                axi_awready      <= 1'b1;
                axi_awv_awr_flag <= 1'b1;
            end else if (S_AXI_WLAST && axi_wready) begin
                axi_awv_awr_flag <= 1'b0;
            end else begin
                axi_awready <= 1'b0;
            end
        end
    end

    // Write Address Latching and Burst Logic
    always_ff @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN == 1'b0) begin
            axi_awaddr     <= '0;
            axi_awlen_cntr <= '0;
            axi_awburst    <= '0;
            axi_awlen      <= '0;
        end else begin
            if (~axi_awready && S_AXI_AWVALID && ~axi_awv_awr_flag) begin
                axi_awaddr     <= S_AXI_AWADDR;
                axi_awburst    <= S_AXI_AWBURST;
                axi_awlen      <= S_AXI_AWLEN;
                axi_awlen_cntr <= '0;
            end else if ((axi_awlen_cntr <= axi_awlen) && axi_wready && S_AXI_WVALID) begin
                axi_awlen_cntr <= axi_awlen_cntr + 8'd1;
                case (axi_awburst)
                    2'b00: axi_awaddr <= axi_awaddr;
                    2'b01: begin
                        axi_awaddr[C_S_AXI_ADDR_WIDTH-1:ADDR_LSB] <= axi_awaddr[C_S_AXI_ADDR_WIDTH-1:ADDR_LSB] + 1'b1;
                        axi_awaddr[ADDR_LSB-1:0]                  <= '0;
                    end
                    2'b10: begin
                        if (aw_wrap_en) begin
                            axi_awaddr <= axi_awaddr - aw_wrap_size[C_S_AXI_ADDR_WIDTH-1:0];
                        end else begin
                            axi_awaddr[C_S_AXI_ADDR_WIDTH-1:ADDR_LSB] <= axi_awaddr[C_S_AXI_ADDR_WIDTH-1:ADDR_LSB] + 1'b1;
                            axi_awaddr[ADDR_LSB-1:0]                  <= '0;
                        end
                    end
                    default: axi_awaddr[C_S_AXI_ADDR_WIDTH-1:ADDR_LSB] <= axi_awaddr[C_S_AXI_ADDR_WIDTH-1:ADDR_LSB] + 1'b1;
                endcase
            end
        end
    end

    // Write Data Ready (axi_wready)
    always_ff @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN == 1'b0) begin
            axi_wready <= 1'b0;
        end else begin
            if (~axi_wready && S_AXI_WVALID && axi_awv_awr_flag) begin
                axi_wready <= 1'b1;
            end else if (S_AXI_WLAST && axi_wready) begin
                axi_wready <= 1'b0;
            end
        end
    end

    // Write Response Logic
    always_ff @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN == 1'b0) begin
            axi_bvalid <= 1'b0;
            axi_bresp  <= 2'b0;
            axi_buser  <= '0;
        end else begin
            if (axi_awv_awr_flag && axi_wready && S_AXI_WVALID && ~axi_bvalid && S_AXI_WLAST) begin
                axi_bvalid <= 1'b1;
                axi_bresp  <= 2'b0;
            end else if (S_AXI_BREADY && axi_bvalid) begin
                axi_bvalid <= 1'b0;
            end
        end
    end

    // Read Address Ready (axi_arready)
    always_ff @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN == 1'b0) begin
            axi_arready      <= 1'b0;
            axi_arv_arr_flag <= 1'b0;
        end else begin
            if (~axi_arready && S_AXI_ARVALID && ~axi_awv_awr_flag && ~axi_arv_arr_flag) begin
                axi_arready      <= 1'b1;
                axi_arv_arr_flag <= 1'b1;
            end else if (axi_rvalid && S_AXI_RREADY && (axi_arlen_cntr == axi_arlen)) begin
                axi_arv_arr_flag <= 1'b0;
            end else begin
                axi_arready <= 1'b0;
            end
        end
    end

    // Read Address Latching and Burst Logic
    always_ff @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN == 1'b0) begin
            axi_araddr     <= '0;
            axi_arlen_cntr <= '0;
            axi_arburst    <= '0;
            axi_arlen      <= '0;
            axi_rlast      <= 1'b0;
            axi_ruser      <= '0;
        end else begin
            if (~axi_arready && S_AXI_ARVALID && ~axi_arv_arr_flag) begin
                axi_araddr     <= S_AXI_ARADDR;
                axi_arburst    <= S_AXI_ARBURST;
                axi_arlen      <= S_AXI_ARLEN;
                axi_arlen_cntr <= '0;
                axi_rlast      <= 1'b0;
            end else if ((axi_arlen_cntr <= axi_arlen) && axi_rvalid && S_AXI_RREADY) begin
                axi_arlen_cntr <= axi_arlen_cntr + 8'd1;
                axi_rlast      <= 1'b0;
                case (axi_arburst)
                    2'b00: axi_araddr <= axi_araddr;
                    2'b01: begin
                        axi_araddr[C_S_AXI_ADDR_WIDTH-1:ADDR_LSB] <= axi_araddr[C_S_AXI_ADDR_WIDTH-1:ADDR_LSB] + 1'b1;
                        axi_araddr[ADDR_LSB-1:0]                  <= '0;
                    end
                    2'b10: begin
                        if (ar_wrap_en) begin
                            axi_araddr <= axi_araddr - ar_wrap_size[C_S_AXI_ADDR_WIDTH-1:0];
                        end else begin
                            axi_araddr[C_S_AXI_ADDR_WIDTH-1:ADDR_LSB] <= axi_araddr[C_S_AXI_ADDR_WIDTH-1:ADDR_LSB] + 1'b1;
                            axi_araddr[ADDR_LSB-1:0]                  <= '0;
                        end
                    end
                    default: axi_araddr[C_S_AXI_ADDR_WIDTH-1:ADDR_LSB] <= axi_araddr[C_S_AXI_ADDR_WIDTH-1:ADDR_LSB] + 1'b1;
                endcase
            end else if ((axi_arlen_cntr == axi_arlen) && ~axi_rlast && axi_arv_arr_flag) begin
                axi_rlast <= 1'b1;
            end else if (S_AXI_RREADY) begin
                axi_rlast <= 1'b0;
            end
        end
    end

    // Read Valid and Response
    always_ff @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN == 1'b0) begin
            axi_rvalid <= 1'b0;
            axi_rresp  <= 2'b0;
        end else begin
            if (axi_arv_arr_flag && ~axi_rvalid) begin
                axi_rvalid <= 1'b1;
                axi_rresp  <= 2'b0;
            end else if (axi_rvalid && S_AXI_RREADY) begin
                axi_rvalid <= 1'b0;
            end
        end
    end

    // -------------------------------------------------------------------------
    // Generic Bus Interface Mapping
    // -------------------------------------------------------------------------
    
    // m_cfg_en: Active during data phase of both read and write
    assign m_cfg_en = (axi_wready && S_AXI_WVALID) || (axi_arv_arr_flag && !axi_rvalid);
    
    // m_cfg_we: Active only during write data phase
    assign m_cfg_we = (axi_wready && S_AXI_WVALID);
    
    // m_cfg_addr: Multiplexed between write and read addresses
    assign m_cfg_addr = (axi_awv_awr_flag) ? {16'b0, axi_awaddr} : {16'b0, axi_araddr};
    
    // m_cfg_wdata: Straight from AXI WDATA
    assign m_cfg_wdata = S_AXI_WDATA;

    // Read Data Path: Register the data from generic bus
    always_ff @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN == 1'b0) begin
            axi_rdata <= '0;
        end else if (axi_arv_arr_flag && !axi_rvalid) begin
            axi_rdata <= m_cfg_rdata;
        end
    end

endmodule