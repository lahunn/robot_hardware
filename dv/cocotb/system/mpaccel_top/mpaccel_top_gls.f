// Gate-Level Simulation Filelist for cocotb
// Keep cocotb tests unchanged and switch only the filelist.

// Standard-cell functional models
../../../../lib/freepdk-45nm/stdcells.v

// SRAM macro functional models used by synthesized netlist
../../../../gen_sram/generated_sram/sram_512x1/sram_512x1.v
../../../../gen_sram/generated_sram/sram_512x8/sram_512x8.v
../../../../gen_sram/generated_sram/sram_512x8_sp/sram_512x8_sp.v
../../../../gen_sram/generated_sram/sram_1024x26/sram_1024x26.v
../../../../gen_sram/generated_sram/sram_256x24/sram_256x24.v
../../../../gen_sram/generated_sram/sram_64x32/sram_64x32.v

// Synthesized gate-level netlist (top: mpaccel_top)
../../../../impl/synopsys/work/mpaccel_top_gls.v
