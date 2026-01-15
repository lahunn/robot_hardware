# Makefile for Full System Integration Test

# Defaults
SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Project Root
PROJ_ROOT = $(shell pwd)/../../../..

# Source Files
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/include/scopu_pkg.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/include/fixed_point_pkg.sv
VERILOG_SOURCES += $(PROJ_ROOT)/gen_sram/generated_sram/sram_512x8/sram_512x8.v
VERILOG_SOURCES += $(PROJ_ROOT)/gen_sram/generated_sram/sram_256x24/sram_256x24.v
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/common/sram_models/sram_1r1w_async.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/common/sync_fifo.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/sgu/*.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/predictor/*.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/dispatcher/*.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/quu/*.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/cdu/*.sv
VERILOG_SOURCES += $(PROJ_ROOT)/rtl/top/*.sv

# Top Level Module
TOPLEVEL = s_copu_axi_wrapper

# Test Module (Python file)
MODULE = test_full_system

# Verilator Flags
# -Wno-fatal: Don't stop on warnings (we checked them)
# --trace: Enable wave dumping
EXTRA_ARGS += --trace --trace-structs --Wno-fatal --timescale 1ns/1ps
EXTRA_ARGS += -I$(PROJ_ROOT)/rtl/include

# Cocotb Config
include $(shell cocotb-config --makefiles)/Makefile.sim
