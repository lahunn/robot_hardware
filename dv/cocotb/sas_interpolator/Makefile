# Makefile for sas_interpolator_channel verification

SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Path to RTL
RTL_DIR = $(shell pwd)/../../../rtl

VERILOG_SOURCES = $(shell cat sas_interpolator.f)

TOPLEVEL = sas_interpolator_channel
MODULE = test_sas_interpolator

# Waveform generation
EXTRA_ARGS += --trace --trace-structs

include $(shell cocotb-config --makefiles)/Makefile.sim
