#include "mpaccel_driver.h"
#include <stdio.h>

void MPAccel_InitRobot(const uint32_t* llut, const uint32_t* urdf) {
    // 1. Config LLUT
    for (int i = 0; i < MAX_LINKS; i++) {
        HW_WRITE(ADDR_SGU_BASE + OFF_SGU_LLUT + i * 4, llut[i]);
    }
    // 2. Config URDF
    for (int i = 0; i < MAX_LINKS * 2; i++) {
        HW_WRITE(ADDR_SGU_BASE + OFF_SGU_URDF + i * 4, urdf[i]);
    }
    // Note: Local Sphere geometries would go to OFF_SGU_GEOM
}

void MPAccel_UpdateEnvironment(const uint32_t* octree_data, uint32_t size) {
    for (uint32_t i = 0; i < size; i++) {
        HW_WRITE(ADDR_CDU_BASE + i * 4, octree_data[i]);
    }
}

void MPAccel_ClearCycleCounter() {
    HW_WRITE(ADDR_CSR_BASE + OFF_CTRL, CTRL_CNT_CLEAR_BIT);
}

int MPAccel_ExecuteBatch(const uint32_t* tasks, uint32_t num_tasks, 
                         uint32_t* collision_bitmap, uint32_t* cycles) {
    
    // 1. Upload Task Metadata (8 words per task)
    for (uint32_t i = 0; i < num_tasks; i++) {
        uint32_t base = ADDR_SAS_BASE + i * 32;
        for (int j = 0; j < 8; j++) {
            HW_WRITE(base + j * 4, tasks[i * 8 + j]);
        }
    }

    // 1.1 Invalidate remaining slots
    for (uint32_t i = num_tasks; i < MAX_SAS_SLOTS; i++) {
        HW_WRITE(ADDR_SAS_BASE + i * 32 + 28, 0);
    }

    // 1.2 Clear Cycle Counter
    MPAccel_ClearCycleCounter();

    // 2. Trigger Start (Keep default step_size = 3)
    uint32_t ctrl_val = HW_READ(ADDR_CSR_BASE + OFF_CTRL);
    uint32_t new_ctrl = (ctrl_val & ~0xF9) | (3 << 3) | CTRL_START_BIT;
    HW_WRITE(ADDR_CSR_BASE + OFF_CTRL, new_ctrl);

    // 3. Polling for Done
    // In bare-metal, polling status bit 1 (Done) and bit 0 (Busy)
    uint32_t status;
    uint32_t timeout = 10000000;
    while (timeout--) {
        status = HW_READ(ADDR_CSR_BASE + OFF_STATUS);
        if (!(status & STATUS_BUSY_BIT) && (status & STATUS_DONE_BIT)) {
            break;
        }
    }

    if (timeout == 0) {
        xil_printf("[ERROR] MPAccel Timeout!\n\r");
        return -1; // Timeout
    }

    // 4. Read Results
    *collision_bitmap = HW_READ(ADDR_CSR_BASE + OFF_COLLISION_MAP);
    *cycles = HW_READ(ADDR_CSR_BASE + OFF_CYCLE_COUNT);

    // 5. Clear Interrupt (Bit 30)
    HW_WRITE(ADDR_CSR_BASE + OFF_CTRL, CTRL_IRQ_CLEAR_BIT);

    return 0;
}
