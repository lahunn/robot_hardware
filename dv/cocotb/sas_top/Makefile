SIM ?= verilator
TOPLEVEL_LANG ?= verilog

PROJECT_ROOT = ../../../..

EXTRA_ARGS += --trace --trace-structs --Wno-fatal
EXTRA_ARGS += -I$(PROJECT_ROOT)/rtl/include

VERILOG_SOURCES = $(shell cat sas_top.f)

TOPLEVEL = sas_top
MODULE = test_sas_top

include $(shell cocotb-config --makefiles)/Makefile.sim
