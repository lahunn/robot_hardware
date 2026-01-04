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
    input  logic clk,
    input  logic rst_n
);

    // Module logic here

endmodule
