SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Project root relative to this directory
PROJECT_ROOT = ../../../..

EXTRA_ARGS += --trace --trace-structs --Wno-fatal
EXTRA_ARGS += -I$(PROJECT_ROOT)/rtl/include

VERILOG_SOURCES = $(shell cat sgu_top.f)

TOPLEVEL = sphere_gen_top
MODULE = test_sgu_top

include $(shell cocotb-config --makefiles)/Makefile.sim
