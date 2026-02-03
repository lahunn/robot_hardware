# Makefile for Predictor Core Unit Test

# Defaults
SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Project Root (Relative to dv/cocotb/predictor/predictor_core)
PROJ_ROOT = ../../../..

# Source Files
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/include/fixed_point_pkg.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/include/scopu_pkg.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/predictor/spatial_hasher.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/predictor/prediction_logic.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/predictor/predictor_core.sv

# Testbench
MODULE = test_predictor_core
TOPLEVEL = predictor_core

# Simulator configuration
EXTRA_ARGS += --trace --trace-structs --Wno-fatal -I$(PROJ_ROOT)/rtl/include

# Cocotb
include $(shell cocotb-config --makefiles)/Makefile.sim
