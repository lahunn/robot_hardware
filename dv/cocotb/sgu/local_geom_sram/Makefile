SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Project root relative to this directory
PROJECT_ROOT = ../../../..

EXTRA_ARGS += --trace --trace-structs --Wno-fatal
EXTRA_ARGS += -I$(PROJECT_ROOT)/rtl/include

VERILOG_SOURCES = $(shell cat local_geom_sram.f)

TOPLEVEL = local_geom_sram
MODULE = test_local_geom_sram

include $(shell cocotb-config --makefiles)/Makefile.sim
