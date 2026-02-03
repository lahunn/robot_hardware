# Makefile for Predictor Subsystem

# Defaults
SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Project Root (Relative to dv/cocotb/predictor/predictor_subsystem)
PROJ_ROOT = ../../../..

# Include Paths
EXTRA_ARGS += --trace --trace-structs --Wno-fatal -I$(PROJ_ROOT)/rtl/include

# Sources
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/include/fixed_point_pkg.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/include/scopu_pkg.sv

# Common
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/common/fifo.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/common/sram_asymmetric_fifo.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/common/sram_models/sram_sp.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/common/sram_models/sram_sdp.sv

# SGU
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/sgu/sin_cos_poly.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/sgu/fk_engine.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/sgu/parallel_transform_engine.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/sgu/local_geom_sram.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/sgu/sphere_gen_top.sv

# Predictor
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/predictor/spatial_hasher.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/predictor/prediction_logic.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/predictor/predictor_core.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/predictor/prediction_subsystem.sv

# Testbench
MODULE = test_predictor_subsystem
TOPLEVEL = prediction_subsystem

# Cocotb
include $(shell cocotb-config --makefiles)/Makefile.sim
