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
  input  sphere_geo_t        sphere_i,
  output logic [2:0]         bank_id_o,  // 3-bit Bank selection
  output logic [8:0]         row_addr_o  // 9-bit internal row address
);

  // -------------------------------------------------------------------------
  // 1. Quantization (Bit Extraction)
  // -------------------------------------------------------------------------
  // We divide the 3D space into 16x16x16 voxels. 
  // Each axis uses 4 bits extracted from the most significant part of the Q2.14 coordinate.
  // Note: Bits [15:12] cover sign (15), integer (14), and upper fractional (13:12).
  
  logic [3:0] idx_x, idx_y, idx_z;

  assign idx_x = sphere_i.cx[15:12];
  assign idx_y = sphere_i.cy[15:12];
  assign idx_z = sphere_i.cz[15:12];

  // -------------------------------------------------------------------------
  // 2. 3D Interleaving Mapping (Spec 5.2.2.3)
  // -------------------------------------------------------------------------
  
  // Bank Select (3 bits): Interleave across space using LSBs of indices
  // This strategy ensures that adjacent voxels (sharing a face) are in different banks.
  assign bank_id_o = {idx_x[0], idx_y[0], idx_z[0]};

  // Row Address (9 bits): Remaining MSBs of indices
  // Concatenate the upper 3 bits of each axis to form the 9-bit row index (512 rows).
  assign row_addr_o = {idx_x[3:1], idx_y[3:1], idx_z[3:1]};

endmodule
