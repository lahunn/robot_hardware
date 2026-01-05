// Implementation Stage: Functional
// =============================================================================
// File: predictor_subsystem.sv
// Description: Predictor Subsystem Top Level.
//              Serializes parallel spheres from SGU, performs CHT lookup,
//              and dispatches tasks to the Dispatcher.
// =============================================================================

`timescale 1ns/1ps

module predictor_subsystem 
    import scopu_pkg::*;
(
    input  logic        clk,
    input  logic        rst_n,

    // Configuration Interface (CHT Access)
    input  logic        cfg_we_i,
    input  logic [11:0] cfg_addr_i,
    input  logic [31:0] cfg_wdata_i,
    output logic [31:0] cfg_rdata_o,

    // Input Stream (From SGU)
    input  logic                                   sgu_valid_i,
    output logic                                   sgu_ready_o,
    input  sphere_geo_t [PARALLELISM-1:0]          sgu_data_i,

    // Output Stream (To Dispatcher - Collision Queue)
    output logic        task_valid_o,
    input  logic        task_ready_i,
    output cdu_task_t   task_data_o
);

    // -------------------------------------------------------------------------
    // Internal Signals & Structs
    // -------------------------------------------------------------------------
    
    // Serializer State
    typedef enum logic [1:0] {
        IDLE,
        BUSY
    } state_t;
    state_t state;

    logic [2:0] lane_cnt; // 0 to 4
    sphere_geo_t [PARALLELISM-1:0] input_buffer;
    
    // Pipeline Signals
    sphere_geo_t current_sphere;
    logic [CHT_ADDR_W-1:0] current_hash;
    
    // CHT Interface
    logic cht_read_req;
    logic cht_read_valid;
    logic [31:0] cht_read_data;

    // Pipeline Stage 1 (Sphere Data delayed to match CHT latency)
    sphere_geo_t sphere_d1;
    logic        sphere_valid_d1;

    // -------------------------------------------------------------------------
    // 1. Input Buffer & Serializer
    // -------------------------------------------------------------------------
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            lane_cnt <= '0;
            input_buffer <= '{default: '0};
        end else begin
            case (state)
                IDLE: begin
                    if (sgu_valid_i && sgu_ready_o) begin
                        input_buffer <= sgu_data_i;
                        state <= BUSY;
                        lane_cnt <= '0;
                    end
                end
                BUSY: begin
                    // Process one lane per cycle
                    if (lane_cnt == PARALLELISM - 1) begin
                        state <= IDLE;
                    end
                    lane_cnt <= lane_cnt + 1;
                end
            endcase
        end
    end

    assign sgu_ready_o = (state == IDLE);

    // Mux to select current sphere
    // Note: When IDLE and accepting, we can start processing lane 0 immediately?
    // To keep it simple, we latch first, then process in BUSY state.
    // Optimization: Bypass lane 0 in IDLE state. For now, simple state machine.
    
    logic processing_active;
    assign processing_active = (state == BUSY);
    
    assign current_sphere = input_buffer[lane_cnt[1:0]];

    // -------------------------------------------------------------------------
    // 2. Spatial Hasher
    // -------------------------------------------------------------------------
    spatial_hasher u_hasher (
        .sphere_i (current_sphere),
        .hash_o   (current_hash)
    );

    assign cht_read_req = processing_active && current_sphere.valid;

    // -------------------------------------------------------------------------
    // 3. CHT Controller
    // -------------------------------------------------------------------------
    cht_memory_controller u_cht_ctrl (
        .clk          (clk),
        .rst_n        (rst_n),
        .cfg_we_i     (cfg_we_i),
        .cfg_addr_i   (cfg_addr_i),
        .cfg_wdata_i  (cfg_wdata_i),
        .cfg_rdata_o  (cfg_rdata_o),
        .read_req_i   (cht_read_req),
        .read_addr_i  (current_hash),
        .read_valid_o (cht_read_valid),
        .read_data_o  (cht_read_data)
    );

    // -------------------------------------------------------------------------
    // 4. Pipeline Alignment (Delay Sphere to match CHT Data)
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sphere_d1 <= '0;
            sphere_valid_d1 <= 1'b0;
        end else begin
            sphere_d1 <= current_sphere;
            sphere_valid_d1 <= cht_read_req; // If we requested, we expect data
        end
    end

    // -------------------------------------------------------------------------
    // 5. Prediction Logic
    // -------------------------------------------------------------------------
    logic pred_task_valid;
    cdu_task_t pred_task_data;

    prediction_logic u_pred_logic (
        .sphere_i     (sphere_d1),
        .cht_valid_i  (cht_read_valid), // Should match sphere_valid_d1 if no contention
        .cht_data_i   (cht_read_data),
        .task_valid_o (pred_task_valid),
        .task_o       (pred_task_data)
    );

    // -------------------------------------------------------------------------
    // 6. Output Interface (Simple Pass-through for now)
    // -------------------------------------------------------------------------
    // Note: If Dispatcher is not ready, we drop tasks? 
    // Or we need an output FIFO.
    // For skeleton, we assume Dispatcher has a FIFO (which it does: q_coll).
    // So we just assert valid.
    
    assign task_valid_o = pred_task_valid;
    assign task_data_o  = pred_task_data;

endmodule
