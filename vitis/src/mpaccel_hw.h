#ifndef MPACCEL_HW_H
#define MPACCEL_HW_H

#include <stdint.h>

// Base Address (Adjust according to Vivado/XSA)
#ifndef XPAR_MPACCEL_TOP_0_S00_AXI_BASEADDR
#define MPACCEL_BASE_ADDR   0x80000000 
#else
#define MPACCEL_BASE_ADDR   XPAR_MPACCEL_TOP_0_S00_AXI_BASEADDR
#endif

// Region Offsets
#define ADDR_CSR_BASE       (MPACCEL_BASE_ADDR + 0x0000)
#define ADDR_SGU_BASE       (MPACCEL_BASE_ADDR + 0x1000)
#define ADDR_CDU_BASE       (MPACCEL_BASE_ADDR + 0x2000)
#define ADDR_CHT_BASE       (MPACCEL_BASE_ADDR + 0x3000)
#define ADDR_SAS_BASE       (MPACCEL_BASE_ADDR + 0x4000)

// CSR Offsets
#define OFF_CTRL            0x0000
#define OFF_STATUS          0x0004
#define OFF_COLLISION_MAP   0x0008
#define OFF_MOTION_STATUS   0x000C
#define OFF_CYCLE_COUNT     0x0010

// SGU Sub-Offsets
#define OFF_SGU_LLUT        0x000
#define OFF_SGU_URDF        0x100
#define OFF_SGU_GEOM        0x500

// Control Bits
#define CTRL_START_BIT      (1 << 0)
#define CTRL_CNT_CLEAR_BIT  (1 << 29)
#define CTRL_IRQ_CLEAR_BIT  (1 << 30)
#define CTRL_SOFT_RST_BIT   (1 << 31)

// Status Bits
#define STATUS_BUSY_BIT     (1 << 0)
#define STATUS_DONE_BIT     (1 << 1)

// Limits
#define MAX_LINKS           8
#define MAX_SPHERES         32
#define MAX_SAS_SLOTS       16

#endif // MPACCEL_HW_H
