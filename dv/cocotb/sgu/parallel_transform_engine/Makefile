SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Project root relative to this directory
PROJECT_ROOT = ../../../..

EXTRA_ARGS += --trace --trace-structs --Wno-fatal
EXTRA_ARGS += -I$(PROJECT_ROOT)/rtl/include

VERILOG_SOURCES = $(shell cat parallel_transform_engine.f)

TOPLEVEL = parallel_transform_engine
MODULE = test_parallel_transform_engine


SHELL := /bin/bash

.PHONY: run_logged
run_logged:
	@echo "Saving simulation output to sim_run.log"
	@set -o pipefail; $(MAKE) sim | tee sim_run.log

include $(shell cocotb-config --makefiles)/Makefile.sim
