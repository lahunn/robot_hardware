# Makefile for CDU Core verification

SIM ?= verilator
TOPLEVEL_LANG ?= verilog

EXTRA_ARGS += --trace --trace-structs --Wno-fatal

# Use absolute paths for sources
VERILOG_SOURCES = $(shell cat cdu_core.f)

TOPLEVEL ?= cdu_core
MODULE ?= test_cdu

SIM_BUILD ?= sim_build
COCOTB_RESULTS_FILE ?= $(SIM_BUILD)/results.xml

include $(shell cocotb-config --makefiles)/Makefile.sim

.PHONY: run
run: sim
	@[ -f dump.vcd ] && mv dump.vcd $(SIM_BUILD)/ || echo "No dump.vcd to move"
