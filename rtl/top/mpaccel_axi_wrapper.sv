// Implementation Stage: SAS Functional
// =============================================================================
// File: mpaccel_axi_wrapper.sv
// Description: Motion Planning Accelerator Top Level Wrapper
//   - Single AXI4-Lite Slave Interface for the entire accelerator
//   - Maps 0x0000-0x0FFF & 0x4000-0x41FF to SAS (AXI Passthrough)
//   - Maps 0x1000-0xXXXX to S-COPU Cluster (AXI -> Generic Adapter)
// =============================================================================

`timescale 1ns / 1ps

module mpaccel_axi_wrapper
  import sas_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // -------------------------------------------------------------------------
  // 1. External AXI4-Lite Slave Interface
  // -------------------------------------------------------------------------
  input  logic [15:0] s_axi_awaddr,
  input  logic        s_axi_awvalid,
  output logic        s_axi_awready,

  input  logic [31:0] s_axi_wdata,
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [ 3:0] s_axi_wstrb,
  /* verilator lint_on UNUSEDSIGNAL */
  input  logic        s_axi_wvalid,
  output logic        s_axi_wready,

  output logic [1:0] s_axi_bresp,
  output logic       s_axi_bvalid,
  input  logic       s_axi_bready,

  input  logic [15:0] s_axi_araddr,
  input  logic        s_axi_arvalid,
  output logic        s_axi_arready,

  output logic [31:0] s_axi_rdata,
  output logic [ 1:0] s_axi_rresp,
  output logic        s_axi_rvalid,
  input  logic        s_axi_rready,

  // -------------------------------------------------------------------------
  // 2. Internal Generic Configuration Bus (Output)
  // -------------------------------------------------------------------------
  output logic        m_cfg_en,
  output logic        m_cfg_we,
  output logic [31:0] m_cfg_addr,
  output logic [31:0] m_cfg_wdata,
  input  logic [31:0] m_cfg_rdata
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  typedef enum logic [1:0] {
    W_IDLE,
    W_ACCESS,
    W_RESP
  } w_state_t;

  typedef enum logic [1:0] {
    R_IDLE,
    R_ACCESS,
    R_RESP
  } r_state_t;

  w_state_t w_state, w_next;
  r_state_t r_state, r_next;

  logic [15:0] awaddr_reg;
  logic [31:0] wdata_reg;
  logic [15:0] araddr_reg;
  logic [31:0] rdata_reg;

  // =========================================================================
  // Write Channel FSM (3-Part)
  // =========================================================================

  // --- FSM: 1. State Register ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) w_state <= W_IDLE;
    else        w_state <= w_next;
  end

  // --- FSM: 2. Next State Logic ---
  always_comb begin
    w_next = w_state;
    case (w_state)
      W_IDLE:   if (s_axi_awvalid && s_axi_wvalid) w_next = W_ACCESS;
      W_ACCESS: w_next = W_RESP;
      W_RESP:   if (s_axi_bready)                  w_next = W_IDLE;
      default:  w_next = W_IDLE;
    endcase
  end

  // --- Write Context Latching ---
  always_ff @(posedge clk) begin
    if (w_state == W_IDLE && s_axi_awvalid && s_axi_wvalid) begin
      awaddr_reg <= s_axi_awaddr;
      wdata_reg  <= s_axi_wdata;
    end
  end

  // --- AXI Write Outputs ---
  always_comb begin
    s_axi_awready = (w_state == W_IDLE) && s_axi_wvalid;
  end

  always_comb begin
    s_axi_wready = (w_state == W_IDLE) && s_axi_awvalid;
  end

  always_comb begin
    s_axi_bvalid = (w_state == W_RESP);
  end

  always_comb begin
    s_axi_bresp = 2'b00;
  end

  // =========================================================================
  // Read Channel FSM (3-Part)
  // =========================================================================

  // --- FSM: 1. State Register ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) r_state <= R_IDLE;
    else        r_state <= r_next;
  end

  // --- FSM: 2. Next State Logic ---
  always_comb begin
    r_next = r_state;
    case (r_state)
      R_IDLE:   if (s_axi_arvalid) r_next = R_ACCESS;
      R_ACCESS: r_next = R_RESP;
      R_RESP:   if (s_axi_rready)  r_next = R_IDLE;
      default:  r_next = R_IDLE;
    endcase
  end

  // --- Read Context Latching ---
  always_ff @(posedge clk) begin
    if (r_state == R_IDLE && s_axi_arvalid) begin
      araddr_reg <= s_axi_araddr;
    end
  end

  always_ff @(posedge clk) begin
    if (r_state == R_ACCESS) begin
      rdata_reg <= m_cfg_rdata;
    end
  end

  // --- AXI Read Outputs ---
  always_comb begin
    s_axi_arready = (r_state == R_IDLE);
  end

  always_comb begin
    s_axi_rvalid = (r_state == R_RESP);
  end

  always_comb begin
    s_axi_rdata = rdata_reg;
  end

  always_comb begin
    s_axi_rresp = 2'b00;
  end

  // =========================================================================
  // Generic Bus Output Mapping
  // =========================================================================

  // --- m_cfg_en ---
  always_comb begin
    m_cfg_en = (w_state == W_ACCESS) || (r_state == R_ACCESS);
  end

  // --- m_cfg_we ---
  always_comb begin
    m_cfg_we = (w_state == W_ACCESS);
  end

  // --- m_cfg_addr ---
  always_comb begin
    m_cfg_addr = 32'd0;
    if (w_state == W_ACCESS)      m_cfg_addr = {16'b0, awaddr_reg};
    else if (r_state == R_ACCESS) m_cfg_addr = {16'b0, araddr_reg};
  end

  // --- m_cfg_wdata ---
  always_comb begin
    m_cfg_wdata = 32'd0;
    if (w_state == W_ACCESS) m_cfg_wdata = wdata_reg;
  end

endmodule
