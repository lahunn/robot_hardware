# Makefile for SAS Top Unit Test

TOPLEVEL_LANG = verilog
SIM ?= verilator
WAVES ?= 1
EXTRA_ARGS += --trace --trace-structs -Wno-WIDTHEXPAND

VERILOG_SOURCES = $(PWD)/../../../../rtl/include/scopu_pkg.sv \
                  $(PWD)/../../../../rtl/include/sas_pkg.sv \
                  $(PWD)/../../../../rtl/common/sram_models/sram_sdp.sv \
                  $(PWD)/../../../../rtl/top/sas_dpu.sv \
                  $(PWD)/../../../../rtl/top/sas_query_gen.sv \
                  $(PWD)/../../../../rtl/top/sas_rpu.sv \
                  $(PWD)/mock_s_copu_top.sv \
                  $(PWD)/../../../../rtl/top/sas_top.sv

TOPLEVEL = sas_top
MODULE = test_sas_top

include $(shell cocotb-config --makefiles)/Makefile.sim
