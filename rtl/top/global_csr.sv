// =============================================================================
// File: global_csr.sv
// Description: Global Control & Status Registers (CSR)
// Address Map (Base 0x0000):
//   0x000: G_CTRL     (RW)
//   0x004: G_STATUS   (RO/W1C)
//   0x008: G_RESULT   (RO)
//   0x00C: G_INT_MASK (RW)
//   0x010: G_PERF_CNT (RO)
//   0x0FC: G_VERSION  (RO)
// =============================================================================

module global_csr (
    input  logic        clk,
    input  logic        rst_n,

    // Bus Interface (Generic 32-bit)
    input  logic        csr_we_i,
    input  logic [11:0] csr_addr_i, // Offset from 0x0000
    input  logic [31:0] csr_wdata_i,
    output logic [31:0] csr_rdata_o,

    // Hardware Control Signals
    output logic        soft_rst_o,
    output logic        scopu_en_o,
    output logic        cht_update_o,
    output logic        irq_o,

    // Hardware Status Signals
    input  logic        status_busy_i,
    input  logic        status_done_i,     // Pulse or Level
    input  logic        status_collision_i, // Level
    input  logic        status_error_i,     // Level

    // Result Interface
    input  logic        res_valid_i,
    input  logic [11:0] res_sphere_id_i
);

    // Register Definitions
    logic [31:0] reg_ctrl;
    logic [31:0] reg_status;
    logic [31:0] reg_int_mask;
    logic [31:0] reg_perf_cnt;

    // Constants
    localparam VERSION_ID = 32'h0100_0000; // v1.0

    // -------------------------------------------------------------------------
    // 1. Write Logic
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            reg_ctrl     <= 32'h0;
            reg_status   <= 32'h0;
            reg_int_mask <= 32'h0;
            soft_rst_o   <= 1'b0;
        end else begin
            // Self-clearing Soft Reset
            if (soft_rst_o) soft_rst_o <= 1'b0;

            // Status Updates from HW
            reg_status[0] <= status_busy_i;
            if (status_done_i)      reg_status[1] <= 1'b1;
            if (status_collision_i) reg_status[2] <= 1'b1;
            if (status_error_i)     reg_status[3] <= 1'b1;

            // Bus Write
            if (csr_we_i) begin
                case (csr_addr_i)
                    12'h000: begin // G_CTRL
                        reg_ctrl <= csr_wdata_i;
                        if (csr_wdata_i[1]) soft_rst_o <= 1'b1;
                    end
                    12'h004: begin // G_STATUS (W1C)
                        if (csr_wdata_i[1]) reg_status[1] <= 1'b0;
                        if (csr_wdata_i[2]) reg_status[2] <= 1'b0;
                        if (csr_wdata_i[3]) reg_status[3] <= 1'b0;
                    end
                    12'h00C: begin // G_INT_MASK
                        reg_int_mask <= csr_wdata_i;
                    end
                    default: ;
                endcase
            end
        end
    end

    // -------------------------------------------------------------------------
    // 2. Read Logic
    // -------------------------------------------------------------------------
    always_comb begin
        case (csr_addr_i)
            12'h000: csr_rdata_o = reg_ctrl;
            12'h004: csr_rdata_o = reg_status;
            12'h008: csr_rdata_o = {16'h0, res_sphere_id_i, 3'h0, res_valid_i}; // G_RESULT
            12'h00C: csr_rdata_o = reg_int_mask;
            12'h010: csr_rdata_o = reg_perf_cnt;
            12'h0FC: csr_rdata_o = VERSION_ID;
            default: csr_rdata_o = 32'h0;
        endcase
    end

    // -------------------------------------------------------------------------
    // 3. Output Mappings & Counter
    // -------------------------------------------------------------------------
    assign scopu_en_o   = reg_ctrl[0];
    assign cht_update_o = reg_ctrl[3];

    // Performance Counter
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) reg_perf_cnt <= 32'h0;
        else if (reg_ctrl[0]) reg_perf_cnt <= reg_perf_cnt + 1;
    end

    // Interrupt Generation
    logic irq_done, irq_coll, irq_err;
    assign irq_done = reg_status[1] && !reg_int_mask[0];
    assign irq_coll = reg_status[2] && !reg_int_mask[1];
    assign irq_err  = reg_status[3] && !reg_int_mask[2];

    assign irq_o = (irq_done || irq_coll || irq_err) && reg_ctrl[2]; // Master Enable

endmodule
