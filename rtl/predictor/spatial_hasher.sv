// Implementation Stage: Functional
// =============================================================================
// File: spatial_hasher.sv
// Description: Maps 3D sphere coordinates to a CHT Bank ID and Row Address.
//              Follows Spec 5.2.2: COORD strategy with bit extraction.
// =============================================================================

`timescale 1ns / 1ps

module spatial_hasher
  import scopu_pkg::*;
(
  input  sphere_geo_t       sphere_i,
  output logic        [2:0] bank_id_o,
  output logic        [8:0] row_addr_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  localparam int GRID_MSB = 15;
  localparam int GRID_LSB = 12;

  logic [GRID_MSB-GRID_LSB:0] idx_x, idx_y, idx_z;

  // =========================================================================
  // Bit Extraction for Quantization
  // =========================================================================
  always_comb begin
    idx_x = sphere_i.cx[GRID_MSB:GRID_LSB];
  end

  always_comb begin
    idx_y = sphere_i.cy[GRID_MSB:GRID_LSB];
  end

  always_comb begin
    idx_z = sphere_i.cz[GRID_MSB:GRID_LSB];
  end

  // =========================================================================
  // 3D Interleaving Mapping (Bank Select & Row Address)
  // =========================================================================
  always_comb begin
    bank_id_o = {idx_x[0], idx_y[0], idx_z[0]};
  end

  always_comb begin
    row_addr_o = {idx_x[3:1], idx_y[3:1], idx_z[3:1]};
  end

endmodule
