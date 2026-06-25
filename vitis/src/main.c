#include <stdio.h>
#include "platform.h"
#include "xil_printf.h"
#include "xtime_l.h"
#include "mpaccel_driver.h"
#include "bitstar.h"
#include "octree_gen.h"
#include "test_data.h"

// Helper to run a full set of problems for a given difficulty
void run_difficulty_set(const char* name, uint32_t count, 
                        const float starts[][7], const float goals[][7],
                        const float obs_pool[][6], const uint32_t* obs_counts, 
                        const uint32_t* obs_offsets) 
{
    xil_printf("\n\r=== Starting Difficulty Set: %s (%u problems) ===\n\r", name, (unsigned int)count);

    static uint32_t octree_mem[MAX_OCTREE_NODES];
    static bitstar_t planner; // 120KB - Must be static to avoid stack overflow
    uint32_t success_count = 0;

    for (uint32_t i = 0; i < count; i++) {
        xil_printf("[%s-%u] ", name, (unsigned int)i);

        // 1. Dynamic Octree Generation
        xil_printf("GenOctree... ");
        uint32_t num_obs = obs_counts[i];
        uint32_t offset = obs_offsets[i];
        const obstacle_t* current_obs = (const obstacle_t*)&obs_pool[offset];
        uint32_t node_count = generate_octree(current_obs, num_obs, octree_mem);

        // 2. Load to Hardware
        xil_printf("LoadHW(%u)... ", (unsigned int)node_count);
        MPAccel_UpdateEnvironment(octree_mem, node_count);

        // 3. Initialize and Run BIT*
        xil_printf("Plan... ");
        BITStar_Init(&planner, starts[i], goals[i]);

        XTime tStart, tEnd;
        XTime_GetTime(&tStart);
        int status = BITStar_Plan(&planner, 1000, 2.0f);
        XTime_GetTime(&tEnd);
        
        double duration_ms = 1.0 * (tEnd - tStart) / (COUNTS_PER_SECOND / 1000);
        
        if (status == 0) {
            success_count++;
            printf("SUCCESS | Cost: %.4f | Checks: %u | Time: %.2f ms\n\r", 
                   planner.best_cost, (unsigned int)planner.collision_checks, duration_ms);
        } else {
            printf("FAILED  | Time: %.2f ms\n\r", duration_ms);
        }
    }
    
    xil_printf("--- Summary %s: %u/%u Succeeded ---\n\r", name, (unsigned int)success_count, (unsigned int)count);
}

int main() {
    init_platform();

    xil_printf("--- MPAccel Bare-metal BIT* Full Benchmark ---\n\r");

    // 1. One-time Robot Configuration
    xil_printf("[INIT] Configuring Robot Geometry (SGU)...\n\r");
    MPAccel_InitRobot(TEST_ROBOT_LLUT, TEST_ROBOT_URDF);

    // 2. Iterate through all difficulty levels
    run_difficulty_set("G1", TEST_PROBLEM_COUNT_G1, TEST_STARTS_G1, TEST_GOALS_G1, 
                       TEST_OBSTACLE_POOL_G1, TEST_OBSTACLE_COUNTS_G1, TEST_OBSTACLE_OFFSETS_G1);
                       
    run_difficulty_set("G2", TEST_PROBLEM_COUNT_G2, TEST_STARTS_G2, TEST_GOALS_G2, 
                       TEST_OBSTACLE_POOL_G2, TEST_OBSTACLE_COUNTS_G2, TEST_OBSTACLE_OFFSETS_G2);

    run_difficulty_set("G3", TEST_PROBLEM_COUNT_G3, TEST_STARTS_G3, TEST_GOALS_G3, 
                       TEST_OBSTACLE_POOL_G3, TEST_OBSTACLE_COUNTS_G3, TEST_OBSTACLE_OFFSETS_G3);

    run_difficulty_set("G4", TEST_PROBLEM_COUNT_G4, TEST_STARTS_G4, TEST_GOALS_G4, 
                       TEST_OBSTACLE_POOL_G4, TEST_OBSTACLE_COUNTS_G4, TEST_OBSTACLE_OFFSETS_G4);

    run_difficulty_set("G5", TEST_PROBLEM_COUNT_G5, TEST_STARTS_G5, TEST_GOALS_G5, 
                       TEST_OBSTACLE_POOL_G5, TEST_OBSTACLE_COUNTS_G5, TEST_OBSTACLE_OFFSETS_G5);

    xil_printf("\n\r--- All Benchmarks Completed ---\n\r");

    cleanup_platform();
    return 0;
}
