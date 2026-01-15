#!/bin/bash

# 1. 获取当前绝对路径
PROJECT_ROOT=$(pwd)
OPENRAM_DIR="/home/lanh/tools/OpenRAM"

# 2. 设置 OpenRAM 环境变量
export OPENRAM_HOME="${OPENRAM_DIR}/compiler"
export OPENRAM_TECH="${OPENRAM_DIR}/technology"
export PYTHONPATH="${OPENRAM_HOME}:${PYTHONPATH}"

# 3. 检查并激活环境 (如果有 miniconda)
if [ -d "${OPENRAM_DIR}/miniconda" ]; then
    source "${OPENRAM_DIR}/miniconda/bin/activate"
fi

# 4. 创建输出目录
mkdir -p generated_sram

# 5. 执行 OpenRAM 编译
echo "Starting OpenRAM compiler for 4096X8 SRAM..."
python3 "${OPENRAM_DIR}/sram_compiler.py" sram_config_4k8.py

echo "Generation finished! Check output in: generated_sram/sram_4k8"