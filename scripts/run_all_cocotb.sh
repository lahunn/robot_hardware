#!/bin/bash

# ==============================================================================
# S-COPU Project - Automated Cocotb Regression Script
# ==============================================================================

# Define the project root (assuming script is run from project root or scripts/)
if [ -d "dv/cocotb" ]; then
    PROJECT_ROOT="."
elif [ -d "../dv/cocotb" ]; then
    PROJECT_ROOT=".."
else
    echo "Error: Could not locate dv/cocotb directory. Please run this script from the project root or scripts/ directory."
    exit 1
fi

COCOTB_ROOT="$PROJECT_ROOT/dv/cocotb"

# List of test directories to run
# Format: "Relative_Path_From_dv_cocotb"
TEST_DIRS=(
    "axi_wrapper"
    "cdu/cdu_cluster"
    "cdu/cdu_core"
    "cdu/intersection_unit"
    "cht_subsystem"
    "csr"
    "dispatcher/cluster_integration"
    "dispatcher/dispatcher_unit"
    "dispatcher/sram_asymmetric_fifo"
    "metadata_sram"
    "mpaccel_basic"
    "predictor/cht_memory_controller"
    "predictor/predictor_subsystem"
    "predictor/spatial_hasher"
    "quu"
    "sas_interpolator"
    "sas_scheduler"
    "sgu/fk_engine"
    "sgu/local_geom_sram"
    "sgu/parallel_transform_engine"
    "sgu/sgu_top"
    "sgu/sin_cos_poly"
    "system/mpaccel_top"
    "system/s_copu_top"
    "system/sas_top"
)

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Initialize counters
total_tests=0
passed_tests=0
failed_tests=0
failed_list=()

echo -e "${BLUE}============================================================${NC}"
echo -e "${BLUE}       Starting S-COPU Cocotb Regression Test               ${NC}"
echo -e "${BLUE}============================================================${NC}"
echo "Start Time: $(date)"
echo ""

# Loop through each test directory
for test_dir in "${TEST_DIRS[@]}"; do
    full_path="$COCOTB_ROOT/$test_dir"
    test_name=$(basename "$test_dir")
    
    echo -e "${YELLOW}------------------------------------------------------------${NC}"
    echo -e "${YELLOW}Running Test: $test_name${NC}"
    echo -e "${YELLOW}Path: $full_path${NC}"
    echo -e "${YELLOW}------------------------------------------------------------${NC}"

    if [ ! -d "$full_path" ]; then
        echo -e "${RED}Error: Directory not found: $full_path${NC}"
        ((failed_tests++))
        failed_list+=("$test_name (Dir Not Found)")
        continue
    fi

    # Go to directory
    pushd "$full_path" > /dev/null

    # Clean and Run
    # Using 'make' command. Cocotb typically uses the SIM variable, defaulting to icarus if not set.
    # You can override this: make SIM=verilator
    echo "Cleaning..."
    make clean > /dev/null 2>&1
    
    echo "Executing Simulation..."
    # Capture output to a log file for review if needed, but display stdout to see progress
    log_file="sim_run.log"
    if make > "$log_file" 2>&1; then
        echo -e "${GREEN}[PASS] $test_name${NC}"
        ((passed_tests++))
    else
        echo -e "${RED}[FAIL] $test_name${NC}"
        echo -e "       Check log: $full_path/$log_file"
        # Optional: verify if failure was due to compilation or test assertion
        if grep -q "TEST PASSED" "$log_file"; then
             echo -e "${YELLOW}       (Warning: Make returned error, but 'TEST PASSED' found in log. Check warnings.)${NC}"
        else
             tail -n 5 "$log_file"
        fi
        ((failed_tests++))
        failed_list+=("$test_name")
    fi

    # Return to previous directory
    popd > /dev/null
    ((total_tests++))
    echo ""
done

# ==============================================================================
# Summary Report
# ==============================================================================
echo -e "${BLUE}============================================================${NC}"
echo -e "${BLUE}                  Test Summary                              ${NC}"
echo -e "${BLUE}============================================================${NC}"
echo "Total Tests Run : $total_tests"
echo -e "Passed          : ${GREEN}$passed_tests${NC}"
echo -e "Failed          : ${RED}$failed_tests${NC}"

if [ ${#failed_list[@]} -ne 0 ]; then
    echo ""
    echo -e "${RED}Failed Tests:${NC}"
    for failed in "${failed_list[@]}"; do
        echo -e "${RED}  - $failed${NC}"
    done
    exit 1
else
    echo ""
    echo -e "${GREEN}All tests passed successfully!${NC}"
    exit 0
fi
