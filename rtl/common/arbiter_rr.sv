// Implementation Stage: Functional
// =============================================================================
// File: arbiter_rr.sv
// Description: Round-Robin Arbiter
//              Parameterizable number of requestors (N).
// =============================================================================

`timescale 1ns/1ps

module arbiter_rr #(
    parameter int N = 4
)(
    input  logic           clk,
    input  logic           rst_n,
    
    // If update_en is high, the priority state updates after a grant.
    // Usually tied to 'ready' of the downstream consumer.
    input  logic           update_en, 
    
    input  logic [N-1:0]   req,
    output logic [N-1:0]   grant,
    output logic           any_grant
);

    logic [N-1:0] priority_mask; // One-hot pointer to highest priority
    logic [N-1:0] next_priority_mask;
    
    logic [2*N-1:0] double_req;
    logic [2*N-1:0] double_grant;
    
    assign any_grant = |req;
    
    // Double the request vector to handle wrap-around simply
    // We mask out requests lower than current priority
    // But simpler: 
    // 1. Create a mask of requests starting from priority_mask
    // 2. Find first 1.
    
    // Implementation using double-req and sliding window
    assign double_req = {req, req};
    
    // Find the first request starting from the priority bit
    // We can shift double_req right by the priority index?
    // Or use a generated mask.
    
    // Let's use a standard "thermometer" mask approach or similar.
    // But for small N, a simple loop or priority encoder is fine.
    // Since N is parameter, we need generic logic.
    
    // Parallel prefix arbiter logic:
    // Grant[i] = Req[i] & !Exists(Req[j]) where j has higher priority than i
    
    // Let's use the "rotate" method which is clean for synthesis.
    // 1. Rotate Req right so Priority is at bit 0.
    // 2. Fixed Priority Arbiter (LSB).
    // 3. Rotate Grant left back to original position.
    
    // Since N might not be power of 2, barrel shifter is complex.
    // Let's use the "mask and merge" method.
    
    logic [N-1:0] grant_masked;
    logic [N-1:0] grant_raw;
    logic [N-1:0] mask_pre; // Requests that are >= priority
    
    // Mask generation: if priority is bit k, mask has 1s at k..N-1
    // This can be done by: mask = ~(priority - 1) ? No, priority is one-hot.
    // mask = {N{1'b1}} & ~((priority_mask - 1) | priority_mask) ? No.
    // mask = ~(priority_mask - 1) ? If priority is 00100, priority-1 is 00011. ~(..) is 11100. Correct.
    // Wait, if priority is 00100 (bit 2), we want to check 2,3,4. Mask 11100.
    
    assign mask_pre = ~(priority_mask - 1'b1); // Assumes priority_mask is one-hot
    
    logic [N-1:0] req_masked;
    assign req_masked = req & mask_pre;
    
    // Fixed Priority Arbiter (LSB first) for masked requests
    logic [N-1:0] grant_masked_comb;
    assign grant_masked_comb = req_masked & (-req_masked);
    
    // Fixed Priority Arbiter (LSB first) for raw requests (wrap around case)
    logic [N-1:0] grant_raw_comb;
    assign grant_raw_comb = req & (-req);
    
    // If any masked request exists, use it. Otherwise use raw (wrapped).
    assign grant = (|req_masked) ? grant_masked_comb : grant_raw_comb;
    
    // Update Priority
    // Rotate priority left by 1 from the granted bit
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            priority_mask <= {{N-1{1'b0}}, 1'b1}; // Bit 0 has priority
        end else if (update_en && any_grant) begin
            // Next priority is left rotation of current grant
            priority_mask <= {grant[N-2:0], grant[N-1]};
        end
    end

endmodule
