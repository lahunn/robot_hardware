# Makefile

# Defaults
SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Source Files
VERILOG_SOURCES = $(shell cat csr.f)

# Top Module
TOPLEVEL = mpaccel_csr

# Test Module
MODULE = test_csr

include $(shell cocotb-config --makefiles)/Makefile.sim
