SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Project root relative to this directory
PROJECT_ROOT = ../../../..

# Gate-Level Simulation (GLS) toggle
GLS ?= 0
# Waveform Dump toggle (VCS: FSDB, Verilator: VCD)
DUMP ?= 0

# Source selection logic
ifeq ($(GLS),1)
    NETLIST = $(PROJECT_ROOT)/impl/synopsys/work/mpaccel_top_gls.v
    FILELIST = mpaccel_top_gls.f
    $(if $(wildcard $(NETLIST)),,$(error GLS netlist not found at $(NETLIST). Please run synthesis first.))
    SRCS_RAW = $(shell grep -v '^\s*//' $(FILELIST) | grep -v '^\s*$$')
    VERILOG_SOURCES = $(foreach src,$(SRCS_RAW),$(abspath $(src)))
else
    SRCS_RAW = $(shell grep -v '^\s*//' mpaccel_top.f | grep -v '^\s*$$')
    VERILOG_SOURCES = $(foreach src,$(SRCS_RAW),$(abspath $(src)))
endif

# --- Simulator Specific Config ---

# Verilator
ifeq ($(SIM),verilator)
    COMPILE_ARGS += -I$(PROJECT_ROOT)/rtl/include
    ifeq ($(GLS),1)
        EXTRA_ARGS += -Wno-UNOPTFLAT -Wno-MODDUP -Wno-WIDTH -Wno-ASSIGNIN --no-timing -Wno-STMTDLY -Wno-IMPLICIT -Wno-COMBDLY
    endif
    ifeq ($(DUMP),1)
        EXTRA_ARGS += --trace --trace-structs
    endif
endif

# VCS
ifeq ($(SIM),vcs)
    COMPILE_ARGS += -sverilog +v2k -full64 +notimingcheck +nospecify +delay_mode_zero
    COMPILE_ARGS += +libext+.v+.sv -notice -timescale=1ns/1ps -debug_access+all
    COMPILE_ARGS += -I$(abspath $(PROJECT_ROOT)/rtl/include)
    
    ifeq ($(GLS),1)
        COMPILE_ARGS += +vcs+initreg+random +define+GLS_SIM
        SIM_ARGS += +vcs+initreg+0
    endif

    ifeq ($(DUMP),1)
        VERILOG_SOURCES += $(abspath dump_fsdb.v)
        COMPILE_ARGS += -top dump_fsdb
        SIM_ARGS += +FSDB_DUMP
    endif
endif

# Top level module name in Verilog
TOPLEVEL = mpaccel_top
MODULE ?= test_single_problem

SHELL := /bin/bash

.PHONY: run_logged
run_logged:
	@echo "Saving simulation output to sim_run.log"
	@set -o pipefail; $(MAKE) sim | tee sim_run.log

include $(shell cocotb-config --makefiles)/Makefile.sim