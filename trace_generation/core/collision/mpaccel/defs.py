class MPAccelDefs:
    """
    Address map and constant definitions for MPAccel.
    Based on scopu_pkg.sv and sas_pkg.sv.
    """
    
    # --- Subsystem Base Offsets (4KB aligned) ---
    OFFSET_CSR         = 0x0000
    OFFSET_SGU         = 0x1000
    OFFSET_CDU         = 0x2000
    OFFSET_CHT         = 0x3000
    OFFSET_SAS         = 0x4000

    # --- Global CSR Register Offsets ---
    # Path: rtl/top/mpaccel_csr.sv
    REG_CTRL           = OFFSET_CSR + 0x00
    REG_STATUS         = OFFSET_CSR + 0x04
    REG_COLLISION_MAP  = OFFSET_CSR + 0x08
    REG_MOTION_STATUS  = OFFSET_CSR + 0x0C

    # --- SGU Subsystem Offsets ---
    # Path: rtl/sgu/
    SGU_REG_OFFSET_LLUT = OFFSET_SGU + 0x000  # Link Look-Up Table
    SGU_REG_OFFSET_URDF = OFFSET_SGU + 0x100  # Compressed Robot URDF/DH Params
    SGU_REG_OFFSET_GEOM = OFFSET_SGU + 0x500  # Sphere Geometry SRAM

    # --- SAS Subsystem Offsets ---
    # Path: rtl/sas/
    ADDR_SAS_RAM_BASE  = OFFSET_SAS + 0x000   # Motion Task Metadata SRAM

    # --- Hardware Constraints ---
    MAX_TASKS          = 16                   # Number of logical motion slots in SAS
    MAX_JOINTS         = 7                    # Degrees of Freedom supported
    MAX_SPHERES_PER_LINK = 64
    MAX_LINKS          = 16
    
    SAS_TASK_SIZE      = 32                   # Each task config is 32 bytes
    
    # --- Control Bits ---
    CTRL_START         = 0x00000001
    CTRL_SOFT_RST      = 0x80000000
    
    # --- Status Bits ---
    STATUS_BUSY        = 0x00000001
    STATUS_DONE        = 0x00000002
    STATUS_IRQ_ACTIVE  = 0x00000004
