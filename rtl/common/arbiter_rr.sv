// Implementation Stage: Functional
// =============================================================================
// File: arbiter_rr.sv
// Description: Round-Robin Arbiter
//              Parameterizable number of requestors (N).
// =============================================================================

`timescale 1ns / 1ps

module arbiter_rr #(
  parameter int N = 4
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic         update_en,
  input  logic [N-1:0] req,
  output logic [N-1:0] grant,
  output logic         any_grant
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  logic [N-1:0] priority_mask;
  logic [N-1:0] req_masked;
  logic [N-1:0] grant_masked_comb;
  logic [N-1:0] grant_raw_comb;
  logic [N-1:0] mask_pre;

  // =========================================================================
  // Combinational Logic
  // =========================================================================

  always_comb begin
    any_grant = |req;
  end

  always_comb begin
    mask_pre = ~(priority_mask - 1'b1);
  end

  always_comb begin
    req_masked = req & mask_pre;
  end

  always_comb begin
    grant_masked_comb = req_masked & (-req_masked);
  end

  always_comb begin
    grant_raw_comb = req & (-req);
  end

  always_comb begin
    grant = (|req_masked) ? grant_masked_comb : grant_raw_comb;
  end

  // =========================================================================
  // Sequential Logic
  // =========================================================================

  // --- priority_mask ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      priority_mask <= {{N - 1{1'b0}}, 1'b1};
    end else if (update_en && any_grant) begin
      priority_mask <= {grant[N-2:0], grant[N-1]};
    end
  end

endmodule
