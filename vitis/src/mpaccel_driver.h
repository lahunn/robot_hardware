#ifndef MPACCEL_DRIVER_H
#define MPACCEL_DRIVER_H

#include <stdint.h>
#include "mpaccel_hw.h"

// HAL abstraction (will be defined by Xilinx libs or mock)
#ifndef HW_WRITE
#include "xil_io.h"
#define HW_WRITE(addr, val) Xil_Out32(addr, val)
#define HW_READ(addr)       Xil_In32(addr)
#endif

/**
 * Initializes the robot geometry on the hardware.
 * llut: 8x32-bit words.
 * urdf: 16x32-bit words (2 per link).
 */
void MPAccel_InitRobot(const uint32_t* llut, const uint32_t* urdf);

/**
 * Updates the environment (Octree) memory.
 * octree_data: Pointer to linear octree image.
 * size: Number of 32-bit words to write.
 */
void MPAccel_UpdateEnvironment(const uint32_t* octree_data, uint32_t size);

/**
 * Clears the hardware cycle counter.
 */
void MPAccel_ClearCycleCounter();

/**
 * Executes a batch of motion planning tasks.
 * tasks: Pointer to 16x 32-byte tasks (512 bytes total).
 * num_tasks: Actual number of tasks to run (1-16).
 * collision_bitmap: Output pointer for 16-bit result.
 * cycles: Output pointer for hardware cycle count.
 */
int MPAccel_ExecuteBatch(const uint32_t* tasks, uint32_t num_tasks, 
                         uint32_t* collision_bitmap, uint32_t* cycles);

#endif // MPACCEL_DRIVER_H
