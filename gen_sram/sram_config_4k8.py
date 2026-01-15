# --- SRAM 规格配置 ---
word_size = 8  # 数据位宽
num_words = 4096  # 存储深度

# --- 工艺与库配置 ---
tech_name = "freepdk45"  # 使用 FreePDK 45nm 工艺

# --- 端口配置 (1RW) ---
num_rw_ports = 1
num_r_ports = 0
num_w_ports = 0

# --- 输出设置 ---
output_path = "generated_sram/sram_4k8"
output_name = "sram_4k8"

# --- 验证选项 ---
# 在开发阶段，如果环境没有安装 Magic/Netgen，可以先关闭 DRC/LVS 检查
check_lvsdrc = False

# 仅生成名义角点 (Nominal Corner) 以加速生成过程
nominal_corner_only = True
