SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Project root relative to this directory
PROJECT_ROOT = ../../../..

# Verilator Flags
EXTRA_ARGS += --trace --trace-structs --Wno-fatal --timing
EXTRA_ARGS += -I$(PROJECT_ROOT)/rtl/include

# Source Files
VERILOG_SOURCES = $(shell cat full_system.f)

TOPLEVEL = s_copu_axi_wrapper
MODULE = test_full_system

SHELL := /bin/bash

.PHONY: run_logged
run_logged:
	@echo "Saving simulation output to sim_run.log"
	@set -o pipefail; $(MAKE) sim | tee sim_run.log

include $(shell cocotb-config --makefiles)/Makefile.sim