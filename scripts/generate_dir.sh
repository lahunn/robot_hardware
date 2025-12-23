#!/bin/bash

# ==============================================================================
# S-COPU Project Structure Generator
# Description: Generates the full directory tree and skeleton files for S-COPU
# Author: Gemini (Your AI Architect)
# ==============================================================================

PROJECT_ROOT="s_copu_project"

# Colors for output
GREEN='\033[0;32m'
NC='\033[0m' # No Color

echo -e "${GREEN}Starting S-COPU project generation in ./$PROJECT_ROOT...${NC}"

# Function to create directory
create_dir() {
    if [ ! -d "$1" ]; then
        mkdir -p "$1"
        # echo "  [DIR]  $1"
    fi
}

# Function to create file with SV Header
create_sv_file() {
    local filepath="$1"
    local filename=$(basename "$1")
    local module_name="${filename%.*}"
    local desc="$2"
    local type="$3" # "module" or "package"

    if [ ! -f "$filepath" ]; then
        touch "$filepath"
        echo "// =============================================================================" >> "$filepath"
        echo "// File: $filename" >> "$filepath"
        echo "// Description: $desc" >> "$filepath"
        echo "// Project: S-COPU Hardware Accelerator" >> "$filepath"
        echo "// =============================================================================" >> "$filepath"
        echo "" >> "$filepath"
        
        if [ "$type" == "package" ]; then
            echo "package $module_name;" >> "$filepath"
            echo "" >> "$filepath"
            echo "    // Parameter and Type definitions here" >> "$filepath"
            echo "" >> "$filepath"
            echo "endpackage" >> "$filepath"
        elif [ "$type" == "module" ]; then
            echo "module $module_name (" >> "$filepath"
            echo "    input  logic clk," >> "$filepath"
            echo "    input  logic rst_n" >> "$filepath"
            echo ");" >> "$filepath"
            echo "" >> "$filepath"
            echo "    // Module logic here" >> "$filepath"
            echo "" >> "$filepath"
            echo "endmodule" >> "$filepath"
        fi
        # echo "  [FILE] $filepath"
    fi
}

# Function to create basic file
create_file() {
    if [ ! -f "$1" ]; then
        touch "$1"
        # echo "  [FILE] $1"
    fi
}

# ------------------------------------------------------------------------------
# 1. Directory Structure Creation
# ------------------------------------------------------------------------------
create_dir "$PROJECT_ROOT/doc/waveform_diagrams"
create_dir "$PROJECT_ROOT/rtl/include"
create_dir "$PROJECT_ROOT/rtl/top"
create_dir "$PROJECT_ROOT/rtl/sgu"
create_dir "$PROJECT_ROOT/rtl/predictor"
create_dir "$PROJECT_ROOT/rtl/dispatcher"
create_dir "$PROJECT_ROOT/rtl/cdu"
create_dir "$PROJECT_ROOT/rtl/common/sram_models"
create_dir "$PROJECT_ROOT/dv/cocotb/tests"
create_dir "$PROJECT_ROOT/dv/cocotb/model"
create_dir "$PROJECT_ROOT/dv/cocotb/drivers"
create_dir "$PROJECT_ROOT/dv/uvm"
create_dir "$PROJECT_ROOT/impl/constraints"
create_dir "$PROJECT_ROOT/impl/vivado"
create_dir "$PROJECT_ROOT/impl/synopsys"
create_dir "$PROJECT_ROOT/scripts"

# ------------------------------------------------------------------------------
# 2. File Creation (Docs & Scripts)
# ------------------------------------------------------------------------------
create_file "$PROJECT_ROOT/doc/architecture_spec.md"
create_file "$PROJECT_ROOT/doc/register_map.xlsx"
create_file "$PROJECT_ROOT/scripts/gen_rom_mif.py"
create_file "$PROJECT_ROOT/scripts/gen_octree_hex.py"
create_file "$PROJECT_ROOT/impl/constraints/scopu_timing.sdc"

# ------------------------------------------------------------------------------
# 3. RTL File Creation (With Boilerplate)
# ------------------------------------------------------------------------------

# --- Include ---
create_sv_file "$PROJECT_ROOT/rtl/include/scopu_pkg.sv" "Global types, constants, and structs" "package"
create_sv_file "$PROJECT_ROOT/rtl/include/fixed_point_pkg.sv" "Fixed point math utilities" "package"

# --- Top Level ---
create_sv_file "$PROJECT_ROOT/rtl/top/s_copu_top.sv" "Chip Top Level connecting all subsystems" "module"
create_sv_file "$PROJECT_ROOT/rtl/top/result_collector.sv" "Collects results from CDUs and handles global stop" "module"

# --- SGU ---
create_sv_file "$PROJECT_ROOT/rtl/sgu/sphere_gen_top.sv" "Sphere Generation Unit Top Level" "module"
create_sv_file "$PROJECT_ROOT/rtl/sgu/link_transform_engine.sv" "Forward Kinematics Calculation" "module"
create_sv_file "$PROJECT_ROOT/rtl/sgu/sphere_offset_adder.sv" "Calculates world coordinates from offsets" "module"
create_sv_file "$PROJECT_ROOT/rtl/sgu/sin_cos_lut.sv" "Look-up table for trigonometry" "module"

# --- Predictor ---
create_sv_file "$PROJECT_ROOT/rtl/predictor/predictor_subsystem.sv" "Speculative Predictor Top Level" "module"
create_sv_file "$PROJECT_ROOT/rtl/predictor/spatial_hasher.sv" "Spatial Hashing Logic (XOR/Shift)" "module"
create_sv_file "$PROJECT_ROOT/rtl/predictor/cht_memory_controller.sv" "Banked SRAM Controller and Arbiter" "module"
create_sv_file "$PROJECT_ROOT/rtl/predictor/prediction_logic.sv" "Threshold comparison logic" "module"

# --- Dispatcher ---
create_sv_file "$PROJECT_ROOT/rtl/dispatcher/dispatcher_unit.sv" "Dispatcher Top Level" "module"
create_sv_file "$PROJECT_ROOT/rtl/dispatcher/task_filter.sv" "Filters out Safe spheres" "module"
create_sv_file "$PROJECT_ROOT/rtl/dispatcher/priority_queue.sv" "FIFO for Collision Queue" "module"
create_sv_file "$PROJECT_ROOT/rtl/dispatcher/load_balancer.sv" "Distributes tasks to CDU cluster" "module"

# --- CDU ---
create_sv_file "$PROJECT_ROOT/rtl/cdu/cdu_cluster_top.sv" "Cluster Wrapper for multiple CDUs" "module"
create_sv_file "$PROJECT_ROOT/rtl/cdu/cdu_core.sv" "Single Collision Detection Core (FSM + Math)" "module"
create_sv_file "$PROJECT_ROOT/rtl/cdu/intersection_unit.sv" "Sphere-AABB Intersection Math Pipeline" "module"
create_sv_file "$PROJECT_ROOT/rtl/cdu/env_memory_wrapper.sv" "Wrapper for Private Local Octree SRAM" "module"

# --- Common ---
create_sv_file "$PROJECT_ROOT/rtl/common/sram_models/sram_1024x32_sp.sv" "Behavioral Single Port SRAM Model" "module"
create_sv_file "$PROJECT_ROOT/rtl/common/sram_models/sram_banked.sv" "Banked SRAM Wrapper" "module"
create_sv_file "$PROJECT_ROOT/rtl/common/sync_fifo.sv" "Synchronous FIFO" "module"
create_sv_file "$PROJECT_ROOT/rtl/common/skid_buffer.sv" "Pipeline handshake buffer" "module"
create_sv_file "$PROJECT_ROOT/rtl/common/arbiter_rr.sv" "Round-Robin Arbiter" "module"

# ------------------------------------------------------------------------------
# 4. Verification Files
# ------------------------------------------------------------------------------
create_file "$PROJECT_ROOT/dv/cocotb/tests/test_sgu.py"
create_file "$PROJECT_ROOT/dv/cocotb/tests/test_predictor.py"
create_file "$PROJECT_ROOT/dv/cocotb/tests/test_full_chip.py"
create_file "$PROJECT_ROOT/dv/cocotb/model/geometry_lib.py"
create_file "$PROJECT_ROOT/dv/cocotb/model/scopu_model.py"
create_file "$PROJECT_ROOT/dv/cocotb/drivers/axi_stream_driver.py"

echo -e "${GREEN}Success! Project structure created at ./$PROJECT_ROOT${NC}"
echo "You can now verify the structure using 'tree $PROJECT_ROOT'"