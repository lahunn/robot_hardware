#ifndef XIL_MOCK_H
#define XIL_MOCK_H

#include <stdint.h>
#include <stdio.h>
#include <stdbool.h>

// Mock Xilinx IO macros to prevent inclusion of xil_io.h
#define HW_WRITE(addr, val) // No-op for mock
#define HW_READ(addr)       (0)

// Mock Platform/Printf
#define print(x) printf("%s", x)
#define xil_printf printf

// Mock Timing
typedef uint64_t XTime;
#define XTime_GetTime(ptr) (*(ptr) = 0)
#define COUNTS_PER_SECOND 1000000

// Stub platform functions
static inline void init_platform() {}
static inline void cleanup_platform() {}

#endif // XIL_MOCK_H
