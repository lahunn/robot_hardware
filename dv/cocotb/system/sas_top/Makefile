# Makefile for SAS Top Unit Test

SIM ?= verilator
TOPLEVEL_LANG ?= verilog

VERILOG_SOURCES = $(shell grep -v '^#' sas_top.f)

# Top-level module name
TOPLEVEL = sas_top

# Python test module
MODULE = test_sas_top

# Compilation args
EXTRA_ARGS += --trace --trace-structs
EXTRA_ARGS += -Wno-fatal

include $(shell cocotb-config --makefiles)/Makefile.sim
