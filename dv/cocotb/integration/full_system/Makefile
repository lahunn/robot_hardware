# Makefile for Full System Integration Test

# Defaults
SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Project Root
PROJ_ROOT = $(shell pwd)/../../../..

# Source Files
VERILOG_SOURCES = $(shell cat full_system.f)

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

SHELL := /bin/bash

.PHONY: run_logged
run_logged:
	@echo "Saving simulation output to sim_run.log"
	@set -o pipefail; $(MAKE) sim | tee sim_run.log

include $(shell cocotb-config --makefiles)/Makefile.sim
