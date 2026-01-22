# Makefile for AXI Wrapper verification

SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# For Verilator
# EXTRA_ARGS += --trace --trace-structs --Wno-fatal

# Use absolute paths for sources
VERILOG_SOURCES = $(shell cat axi_wrapper.f)

TOPLEVEL ?= mpaccel_axi_wrapper
MODULE ?= test_axi_wrapper

SIM_BUILD ?= sim_build
COCOTB_RESULTS_FILE ?= $(SIM_BUILD)/results.xml

SHELL := /bin/bash

# Standard cocotb include
include $(shell cocotb-config --makefiles)/Makefile.sim

.PHONY: run
run: sim
	@[ -f dump.vcd ] && mv dump.vcd $(SIM_BUILD)/ || echo "No dump.vcd to move"
