# Makefile for CDU Cluster Integration verification

SIM ?= verilator
TOPLEVEL_LANG ?= verilog

EXTRA_ARGS += --trace --trace-structs --Wno-fatal

# Use absolute paths for sources
VERILOG_SOURCES = $(shell cat cluster_integration.f)

TOPLEVEL ?= cdu_cluster_wrapper
MODULE ?= test_cluster_integration

SIM_BUILD ?= sim_build
COCOTB_RESULTS_FILE ?= $(SIM_BUILD)/results.xml

SHELL := /bin/bash

.PHONY: run_logged
run_logged:
	@echo "Saving simulation output to sim_run.log"
	@set -o pipefail; $(MAKE) sim | tee sim_run.log

include $(shell cocotb-config --makefiles)/Makefile.sim

.PHONY: run
run: sim
	@[ -f dump.vcd ] && mv dump.vcd $(SIM_BUILD)/ || echo "No dump.vcd to move"
