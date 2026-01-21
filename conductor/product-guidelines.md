# Product Guidelines - MPAccel

## Hardware Design & Coding Standards
- **Standard Adherence:** Strictly follow the project's existing `doc/VerilogCodingStyle.md`.
- **Language:** Use SystemVerilog (2012 or later) for all RTL development to leverage advanced modeling features.
- **Reset & Clocking:** Ensure all modules are synchronous with active-low asynchronous resets (`rst_n`), following industry standard practices.
- **Naming Conventions:** 
    - Use `snake_case` for all signal and module names.
    - Suffix active-low signals with `_n` (e.g., `rst_n`).
    - Use meaningful prefixes for interface signals (e.g., `s_axi_` for Slave AXI).

## Verification Principles
- **Framework:** Use **cocotb** as the primary testbench framework, maintaining consistency with the existing `dv/cocotb/` directory.
- **Methodology:** Implement constrained random testing to ensure robust edge-case detection.
- **Modularity:** Maintain high modularity by creating dedicated unit tests for the SAS module and separate integration tests for the MPAccel top level.

## Documentation & Maintainability
- **Code Comments:** Focus on explaining "Why" rather than "What" for complex logic, particularly for the MCSP scheduling policy.
- **Interface Docs:** Use Doxygen-style comments for top-level module interfaces to facilitate automatic documentation generation.
- **Register Map:** Clearly document all AXI register fields within the code and ensure they remain synchronized with the external register map.

## Optimization Strategy
- **Timing:** Prioritize the optimization of combinational paths in the CDU and SGU modules to comfortably meet the 200 MHz timing target.
- **Resource Management:** Utilize shared resources where possible when multiple S-COPU cores are instantiated, provided it does not compromise the core MIMD parallelism.
