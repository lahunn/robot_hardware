# Makefile for SAS Top Unit Test

SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Project root relative to this directory
PROJECT_ROOT = ../../../..

EXTRA_ARGS += --trace --trace-structs --Wno-fatal
EXTRA_ARGS += -I$(PROJECT_ROOT)/rtl/include

# Filter out comments and empty lines from file list
VERILOG_SOURCES = $(shell grep -v '^[[:space:]]*//' sas_top.f | grep -v '^[[:space:]]*$$')

# Top-level module name
TOPLEVEL = sas_top

# Python test module
MODULE = test_sas_top

SHELL := /bin/bash

.PHONY: run_logged
run_logged:
	@echo "Saving simulation output to sim_run.log"
	@set -o pipefail; $(MAKE) sim | tee sim_run.log

include $(shell cocotb-config --makefiles)/Makefile.sim
