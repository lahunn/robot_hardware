// Implementation Stage: Functional
// =============================================================================
// File: env_memory_wrapper.sv
// Description: Wrapper for Private Local Octree SRAM
// Project: S-COPU Hardware Accelerator
// =============================================================================

module env_memory_wrapper
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // Config Port (Write Only)
  input logic                         cfg_we_i,
  input logic [OCTREE_ADDR_WIDTH-1:0] cfg_addr_i,
  input logic [                 31:0] cfg_wdata_i,

  // Core Port (Read Only)
  input  logic                         re_i,
  input  logic [OCTREE_ADDR_WIDTH-1:0] raddr_i,
  output logic [                 31:0] rdata_o
);

  // Simple inferred RAM
  // 1024 depth x 32 bit width
  logic [31:0] mem[0:1023];

  // Write Port
  always_ff @(posedge clk) begin
    if (cfg_we_i) begin
      mem[cfg_addr_i] <= cfg_wdata_i;
    end
  end

  // Read Port
  always_ff @(posedge clk) begin
    if (re_i) begin
      rdata_o <= mem[raddr_i];
    end
  end

endmodule
