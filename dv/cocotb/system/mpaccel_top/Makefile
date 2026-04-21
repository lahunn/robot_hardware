SIM ?= vcs
TOPLEVEL_LANG ?= verilog

# Project root relative to this directory
PROJECT_ROOT = ../../../..

# Gate-Level Simulation (GLS) toggle
GLS ?= 0

# --- 移除顶层通用的 EXTRA_ARGS，改为根据 SIM 变量添加 ---

# Source selection logic
ifeq ($(GLS),1)
    NETLIST = $(PROJECT_ROOT)/impl/synopsys/work/mpaccel_top_gls.v
    FILELIST = mpaccel_top_gls.f
    $(if $(wildcard $(NETLIST)),,$(error GLS netlist not found at $(NETLIST). Please run synthesis first.))
    
    SRCS_RAW = $(shell grep -v '^\s*//' $(FILELIST) | grep -v '^\s*$$')
    VERILOG_SOURCES = $(foreach src,$(SRCS_RAW),$(abspath $(src)))
    
    # --- Verilator Specific GLS Flags ---
    ifeq ($(SIM),verilator)
        COMPILE_ARGS += -I$(PROJECT_ROOT)/rtl/include
        EXTRA_ARGS += --trace --trace-structs --Wno-fatal
        EXTRA_ARGS += -Wno-UNOPTFLAT -Wno-MODDUP -Wno-WIDTH -Wno-ASSIGNIN --no-timing -Wno-STMTDLY -Wno-IMPLICIT -Wno-COMBDLY
    endif

    # --- VCS Specific GLS Flags ---
    ifeq ($(SIM),vcs)
        # --- 1. 编译参数 (Compile-time Flags) ---
        COMPILE_ARGS += -sverilog +v2k -full64 +notimingcheck +nospecify +delay_mode_zero
        COMPILE_ARGS += +libext+.v+.sv -notice -timescale=1ns/1ps -debug_access+all
        
        # 新版 VCS 要求：编译时只开启初始化能力，使用 +random 开启
        COMPILE_ARGS += +vcs+initreg+random
        COMPILE_ARGS += +vcs+initmem+random

        COMPILE_ARGS += -I$(abspath $(PROJECT_ROOT)/rtl/include)
        COMPILE_ARGS += +define+GLS_SIM
        
        # --- 2. 运行参数 (Run-time Flags) ---
        # 真正将初值设为 0 的动作放在仿真运行阶段
        SIM_ARGS += +vcs+initreg+0 +vcs+initmem+0
    endif
else
    # RTL Simulation
    SRCS_RAW = $(shell grep -v '^\s*//' mpaccel_top.f | grep -v '^\s*$$')
    VERILOG_SOURCES = $(foreach src,$(SRCS_RAW),$(abspath $(src)))
    
    ifeq ($(SIM),verilator)
        COMPILE_ARGS += -I$(PROJECT_ROOT)/rtl/include
        EXTRA_ARGS += --trace --trace-structs --Wno-fatal
    endif

    ifeq ($(SIM),vcs)
        COMPILE_ARGS += -sverilog -full64 -timescale=1ns/1ps -debug_access+all
        COMPILE_ARGS += -I$(abspath $(PROJECT_ROOT)/rtl/include)
    endif
endif

# Top level module name in Verilog
TOPLEVEL = mpaccel_top
# Default Python test module
MODULE ?= test_single_problem

SHELL := /bin/bash

.PHONY: run_logged
run_logged:
	@echo "Saving simulation output to sim_run.log"
	@set -o pipefail; $(MAKE) sim | tee sim_run.log

# Include cocotb standard Makefile for simulation
include $(shell cocotb-config --makefiles)/Makefile.sim