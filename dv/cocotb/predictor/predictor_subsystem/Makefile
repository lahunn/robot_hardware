# Makefile for Predictor Subsystem verification

SIM ?= verilator
TOPLEVEL_LANG ?= verilog

EXTRA_ARGS += --trace --trace-structs --Wno-fatal

# Use absolute paths for sources
VERILOG_SOURCES = $(shell cat predictor_subsystem.f)

TOPLEVEL ?= predictor_subsystem_wrapper
MODULE ?= test_predictor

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