# Makefile

SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Read sources from .f file
VERILOG_SOURCES = $(shell cat sram_asymmetric_fifo.f)

TOPLEVEL = sram_asymmetric_fifo
MODULE = test_sram_asymmetric_fifo

EXTRA_ARGS += --trace --trace-structs --Wno-fatal

include $(shell cocotb-config --makefiles)/Makefile.sim
