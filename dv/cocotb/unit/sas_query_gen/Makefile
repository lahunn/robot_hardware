# Makefile for SAS Query Generator Unit Test

TOPLEVEL_LANG = verilog

SIM ?= verilator
WAVES ?= 1
EXTRA_ARGS += --trace --trace-structs -Wno-WIDTHEXPAND

COCOTB_HDRS = -I$(PWD)/../../../../rtl/include -I$(PWD)/../../../../rtl/top

VERILOG_SOURCES = $(PWD)/../../../../rtl/include/scopu_pkg.sv \
                  $(PWD)/../../../../rtl/include/sas_pkg.sv \
                  $(PWD)/../../../../rtl/top/sas_query_gen.sv

TOPLEVEL = sas_query_gen
MODULE = test_sas_query_gen

include $(shell cocotb-config --makefiles)/Makefile.sim
