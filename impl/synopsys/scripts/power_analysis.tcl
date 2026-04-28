# power_analysis.tcl
# 使用 Design Compiler 进行门级功耗分析

# 1. 加载基础设置 (包含库路径、设计名称等)
source -echo -verbose ../scripts/dc_setup.tcl
set_app_var bus_naming_style {%s[%d]}
set_app_var power_enable_analysis true

# 2. 读取综合后的门级网表 (GLS 版本)
set gls_netlist "../work/${DESIGN_NAME}_gls.v"

if {[file exists $gls_netlist]} {
    # DC 下读取网表建议先用 read_file
    read_file -format verilog $gls_netlist
} else {
    echo "Error: Gate-level netlist not found at $gls_netlist"
    exit 1
}

current_design $DESIGN_NAME
link
apply_design_dependent_dc_options

# 3. 加载 SDC 约束 (至关重要：确定时钟频率、IO 负载和翻转率)
set sdc_file "../constraints/mpaccel.sdc"
if {[file exists $sdc_file]} {
    source $sdc_file
} else {
    echo "Warning: SDC constraints not found. Power estimation will be inaccurate."
    # 至少定义一个时钟以防万一
    create_clock -period 2.22 [get_ports clk]
}

# 4. 读取开关活动性 (SAIF)
# 注意：路径指向仿真目录生成的 SAIF
set activity_file "../../../dv/cocotb/system/mpaccel_top/dump.saif"

if {[file exists $activity_file]} {
    read_saif -input $activity_file -instance_name "$DESIGN_NAME"
} else {
    echo "Warning: SAIF file not found at $activity_file."
    echo "Using default switching activity (Static Prob=0.5, Toggle Rate=0.95)."
    set_switching_activity -static_probability 0.5 -toggle_rate 0.95 [all_inputs]
}

# 5. 生成报告
report_saif -hierarchy

# 生成分层功耗报告 (查看每个子模块的功耗，如 CDU, SGU, Predictor)
report_power -hierarchy -nosplit > ../reports/power_gls_hierarchy.rpt

# 生成详细功耗报告 (按单元类型划分)
report_power -analysis_effort high > ../reports/power_gls_detailed.rpt

echo "-------------------------------------------------------"
echo "Power analysis complete. Reports saved in impl/synopsys/reports/"
echo "-------------------------------------------------------"

exit
