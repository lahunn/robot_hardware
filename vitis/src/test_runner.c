#include <stdio.h>
#include <string.h>
#include "bitstar.h"
#include "mpaccel_driver.h"

// --- Mock Hardware Driver ---
// We implement this here to simulate collision detection feedback
int MPAccel_ExecuteBatch(const uint32_t* tasks, uint32_t num_tasks, 
                         uint32_t* collision_bitmap, uint32_t* cycles) {
    // For this test, let's assume everything is free (bitmap=0)
    // In a more complex test, we could check if task points are within mock obstacles
    *collision_bitmap = 0; 
    *cycles = 100 * num_tasks; // Constant cycles per task
    
    // Log the batching behavior to verify it's working
    printf("[MOCK HW] Executed batch of %u tasks.\n", (unsigned int)num_tasks);
    return 0;
}

// Stub for Init (not used by BITStar directly)
void MPAccel_InitRobot(const uint32_t* llut, const uint32_t* urdf) {}
void MPAccel_UpdateEnvironment(const uint32_t* data, uint32_t size) {}
void MPAccel_ClearCycleCounter() {}

int main() {
    printf("=== MPAccel BIT* Host-side Verification ===\n");

    bitstar_t planner;
    
    // IIWA typical start/goal (radians)
    float start[7] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
    float goal[7] = {1.0f, 0.5f, -0.5f, 1.2f, 0.0f, -0.2f, 0.1f};

    printf("[STEP 1] Initializing Planner...\n");
    BITStar_Init(&planner, start, goal);

    printf("[STEP 2] Starting Plan (Max 1000 samples)...\n");
    int status = BITStar_Plan(&planner, 1000, 5.0f);

    printf("\n--- Test Results ---\n");
    if (status == 0) {
        printf("[PASS] Path found successfully!\n");
        printf("[INFO] Best Cost: %.4f\n", planner.best_cost);
        printf("[INFO] Nodes in Tree: %u\n", (unsigned int)planner.node_count);
        printf("[INFO] Collision Checks: %u\n", (unsigned int)planner.collision_checks);
    } else {
        printf("[FAIL] Failed to find path within sample limit.\n");
    }

    return 0;
}
