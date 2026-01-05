// Implementation Stage: Functional
// =============================================================================
// File: spatial_hasher.sv
// Description: Maps 3D sphere coordinates to a CHT address (Hash Index).
// =============================================================================

`timescale 1ns / 1ps

module spatial_hasher
  import scopu_pkg::*;
(
  input  sphere_geo_t                  sphere_i,
  output logic        [CHT_ADDR_W-1:0] hash_o
);

  // Simple Grid Hashing (Placeholder)
  // Concept: Quantize coordinates and XOR them.
  // Using bits [15:4] effectively creates a grid of size 2^-10 in Q2.14 space.
  // Adjust bit selection based on scene scale.

  logic [CHT_ADDR_W-1:0] x_hash, y_hash, z_hash;

  assign x_hash = sphere_i.cx[15:4];
  assign y_hash = sphere_i.cy[15:4];
  assign z_hash = sphere_i.cz[15:4];

  assign hash_o = (x_hash ^ y_hash ^ z_hash) & ((1 << CHT_ADDR_W) - 1);

endmodule
