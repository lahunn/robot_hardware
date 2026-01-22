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
  input  logic [ 3:0] s_axi_wstrb,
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
  //    Unified for SAS and S-COPU
  // -------------------------------------------------------------------------
  output logic        m_cfg_en,     // Master Enable / Request Valid
  output logic        m_cfg_we,
  output logic [31:0] m_cfg_addr,
  output logic [31:0] m_cfg_wdata,
  input  logic [31:0] m_cfg_rdata
);

  // -------------------------------------------------------------------------
  // AXI to Generic Converter Logic
  // Based on standard AXI4-Lite Slave to Register Interface Bridge
  // -------------------------------------------------------------------------

  // =========================================================================
  // Internal Signals & State Definitions
  // =========================================================================

  // AXI Write Channel State Machine
  typedef enum logic [1:0] {
    W_IDLE,
    W_ACCESS,  // State to drive Native/Generic Write Request
    W_RESP     // State to wait for BREADY
  } w_state_t;

  // AXI Read Channel State Machine
  typedef enum logic [1:0] {
    R_IDLE,
    R_ACCESS,  // State to drive Native/Generic Read Request
    R_RESP     // State to drive RVALID/RDATA
  } r_state_t;

  w_state_t w_state, w_next;
  r_state_t r_state, r_next;

  // Latched signals to hold values stable for the Generic Bus duration
  logic [15:0] awaddr_reg;
  logic [31:0] wdata_reg;
  logic [15:0] araddr_reg;
  logic [31:0] rdata_reg;

  // =========================================================================
  // Write Channel Logic
  // =========================================================================

  // 1. Write FSM Transition
  always_comb begin
    w_next = W_IDLE;
    case (w_state)
      W_IDLE: begin
        // Start transaction only when both Address and Data are valid
        if (s_axi_awvalid && s_axi_wvalid) w_next = W_ACCESS;
        else w_next = W_IDLE;
      end

      W_ACCESS: begin
        // Single cycle pulse for Generic Bus Write
        // Move to Response phase immediately (assuming 1-cycle acceptance by internal modules)
        w_next = W_RESP;
      end

      W_RESP: begin
        // Wait for AXI Master to accept the response
        if (s_axi_bready) w_next = W_IDLE;
        else w_next = W_RESP;
      end

      default: w_next = W_IDLE;
    endcase
  end

  // 2. Write FSM State
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      w_state <= W_IDLE;
    end else begin
      w_state <= w_next;
    end
  end

  // 3. AXI Input Latching
  // Capture address and data when transitioning from IDLE to ACCESS
  always_ff @(posedge clk) begin
    if (w_state == W_IDLE && s_axi_awvalid && s_axi_wvalid) begin
      awaddr_reg <= s_axi_awaddr;
      wdata_reg  <= s_axi_wdata;
    end
  end

  // 4. AXI Write Outputs
  // Ready signals are asserted when in IDLE and we are about to accept (or simple logic: IDLE + OtherValid)
  // Here we use the logic: Valid in IDLE means we are essentially ready.
  // To strictly follow AXI, we can assert Ready when we are in IDLE.
  assign s_axi_awready = (w_state == W_IDLE) && s_axi_wvalid;  // Only accept if data is also here (Simplification)
  assign s_axi_wready  = (w_state == W_IDLE) && s_axi_awvalid;

  assign s_axi_bvalid  = (w_state == W_RESP);
  assign s_axi_bresp   = 2'b00;  // OKAY

  // =========================================================================
  // Read Channel Logic
  // =========================================================================

  // 1. Read FSM Transition
  always_comb begin
    r_next = R_IDLE;
    case (r_state)
      R_IDLE: begin
        if (s_axi_arvalid) r_next = R_ACCESS;
        else r_next = R_IDLE;
      end

      R_ACCESS: begin
        // Single cycle pulse for Generic Bus Read
        // Data is assumed to be captured at the end of this cycle
        r_next = R_RESP;
      end

      R_RESP: begin
        // Wait for AXI Master to accept the Read Data
        if (s_axi_rready) r_next = R_IDLE;
        else r_next = R_RESP;
      end

      default: r_next = R_IDLE;
    endcase
  end

  // 2. Read FSM State
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      r_state <= R_IDLE;
    end else begin
      r_state <= r_next;
    end
  end

  // 3. AXI Address Latching
  always_ff @(posedge clk) begin
    if (r_state == R_IDLE && s_axi_arvalid) begin
      araddr_reg <= s_axi_araddr;
    end
  end

  // 4. Internal Read Data Sampling
  // The Generic Bus Read Request happens during R_ACCESS.
  // The Data is available on m_cfg_rdata at the *end* of R_ACCESS cycle (setup for next edge).
  // We capture it into rdata_reg for the stable R_RESP phase.
  always_ff @(posedge clk) begin
    if (r_state == R_ACCESS) begin
      rdata_reg <= m_cfg_rdata;
    end
  end

  // 5. AXI Read Outputs
  assign s_axi_arready = (r_state == R_IDLE);  // Always ready to accept if idle
  assign s_axi_rvalid  = (r_state == R_RESP);
  assign s_axi_rdata   = rdata_reg;
  assign s_axi_rresp   = 2'b00;  // OKAY

  // =========================================================================
  // Generic Bus Output Mapping (Muxing/Arbitration)
  // =========================================================================

  // Prioritize Write over Read if they happen to reach ACCESS state simultaneously.
  // In AXI-Lite, independent channels might mean unrelated events, but we have 
  // one single Generic Bus port.

  always_comb begin
    // Default values
    m_cfg_en    = 1'b0;
    m_cfg_we    = 1'b0;
    m_cfg_addr  = 32'd0;
    m_cfg_wdata = 32'd0;

    if (w_state == W_ACCESS) begin
      m_cfg_en    = 1'b1;
      m_cfg_we    = 1'b1;
      m_cfg_addr  = {16'b0, awaddr_reg};  // Zero pad to 32-bit
      m_cfg_wdata = wdata_reg;
    end else if (r_state == R_ACCESS) begin
      m_cfg_en    = 1'b1;
      m_cfg_we    = 1'b0;  // Read op
      m_cfg_addr  = {16'b0, araddr_reg};
      m_cfg_wdata = 32'd0;  // Not used for read
    end
  end

endmodule
