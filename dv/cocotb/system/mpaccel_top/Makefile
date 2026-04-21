SIM ?= vcs
TOPLEVEL_LANG ?= verilog

# Project root relative to this directory
PROJECT_ROOT = ../../../..

# Gate-Level Simulation (GLS) toggle
GLS ?= 0

# Simulator flags
EXTRA_ARGS += --trace --trace-structs --Wno-fatal
# Include directories
EXTRA_ARGS += -I$(PROJECT_ROOT)/rtl/include

# Source selection logic
ifeq ($(GLS),1)
    NETLIST = $(PROJECT_ROOT)/impl/synopsys/work/mpaccel_top_gls.v
    FILELIST = mpaccel_top_gls.f
    $(if $(wildcard $(NETLIST)),,$(error GLS netlist not found at $(NETLIST). Please run synthesis first.))
    
    # 获取原始路径列表
    SRCS_RAW = $(shell grep -v '^\s*//' $(FILELIST) | grep -v '^\s*$$')
    # 将相对路径转换为绝对路径
    VERILOG_SOURCES = $(foreach src,$(SRCS_RAW),$(abspath $(src)))
    
    ifeq ($(SIM),vcs)
        COMPILE_ARGS += -sverilog +v2k -full64 +notimingcheck +nospecify +delay_mode_zero
        COMPILE_ARGS += +libext+.v+.sv -notice -timescale=1ns/1ps -debug_access+all
        COMPILE_ARGS += +define+GLS_SIM
    endif
else
    # 对 RTL 列表也进行绝对路径转换
    SRCS_RAW = $(shell grep -v '^\s*//' mpaccel_top.f | grep -v '^\s*$$')
    VERILOG_SOURCES = $(foreach src,$(SRCS_RAW),$(abspath $(src)))
    
    ifeq ($(SIM),vcs)
        COMPILE_ARGS += -sverilog -full64 -timescale=1ns/1ps -debug_access+all
    endif
endif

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