SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Project root relative to this directory
PROJECT_ROOT = ../../../..

# Simulator flags
EXTRA_ARGS += --trace --trace-structs --Wno-fatal
# Include directories
EXTRA_ARGS += -I$(PROJECT_ROOT)/rtl/include

# Get Verilog sources from the filelist, filtering out comments and empty lines
VERILOG_SOURCES = $(shell cat mpaccel_top.f)

# Top level module name in Verilog
TOPLEVEL = mpaccel_top
# Default Python test module
MODULE ?= test_mpaccel_system

SHELL := /bin/bash

.PHONY: run_logged
run_logged:
	@echo "Saving simulation output to sim_run.log"
	@set -o pipefail; $(MAKE) sim | tee sim_run.log

# Include cocotb standard Makefile for simulation
include $(shell cocotb-config --makefiles)/Makefile.sim
