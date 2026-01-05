// Implementation Stage: Functional
// =============================================================================
// File: result_collector.sv
// Description: Result aggregation from CDU cluster and global stop control
// Project: S-COPU Hardware Accelerator
// Notes:
// - Collects result_t from CDU_CLUSTER_TOP
// - Implements early exit / global stop on collision
// - Imports scopu_pkg (result_t, PARALLELISM)
// =============================================================================

`timescale 1ns/1ps

module result_collector
    import scopu_pkg::*;
(
    input  logic        clk,
    input  logic        rst_n,
    
    // From CDU Cluster
    input  logic [NUM_CDUS-1:0]      cdu_res_valid_i,
    input  logic [NUM_CDUS-1:0]      cdu_res_collision_i,
    input  logic [SPHERE_IDX_W-1:0]     cdu_res_sphere_id_i [NUM_CDUS-1:0],

    // To Top Level Output
    output logic        tx_valid_o,
    input  logic        tx_ready_i,
    output result_t     tx_data_o,
    output logic        irq_o,
    
    // Global Control
    output logic        global_stop_o
);

    logic collision_detected;
    logic [SPHERE_IDX_W-1:0] first_coll_id;
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            collision_detected <= 1'b0;
            first_coll_id <= '0;
            tx_valid_o <= 1'b0;
            tx_data_o <= '0;
            irq_o <= 1'b0;
            global_stop_o <= 1'b0;
        end else begin
            // Check for collisions from any core
            for (int i = 0; i < NUM_CDUS; i++) begin
                if (cdu_res_valid_i[i] && cdu_res_collision_i[i] && !collision_detected) begin
                    collision_detected <= 1'b1;
                    first_coll_id <= cdu_res_sphere_id_i[i];
                    global_stop_o <= 1'b1;
                    
                    // Prepare output
                    tx_valid_o <= 1'b1;
                    tx_data_o.collision <= 1'b1;
                    tx_data_o.padding <= {25'b0, cdu_res_sphere_id_i[i]}; // Put ID in padding for debug
                    irq_o <= 1'b1;
                end
            end
            
            // Handshake
            if (tx_valid_o && tx_ready_i) begin
                tx_valid_o <= 1'b0;
                irq_o <= 1'b0; 
            end
        end
    end

endmodule
