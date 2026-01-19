# Product Guidelines

## Design Principles
1.  **Energy Efficiency First:**
    -   Minimize memory accesses and arithmetic operations.
    -   Implement early-exit logic (e.g., sphere filters in CECDU) to skip unnecessary computations.
    -   Use efficient data structures (linear octrees) to reduce storage and bandwidth.
2.  **Real-Time Performance:**
    -   Target <1ms latency for 7-DOF robot queries.
    -   Prioritize low-latency hardware pipelines over throughput-oriented deep buffers where applicable.
3.  **Safety & Reliability:**
    -   Ensure deterministic behavior in collision detection (safety-critical).
    -   Avoid "don't care" (X) propagation in RTL; use assertions to trap invalid states.

## Verification Methodology
-   **Primary Framework:** **cocotb** (Python-based verification).
-   **Approach:**
    -   Use Python for test orchestration, stimulus generation, and reference modeling.
    -   Leverage existing trace generation tools in `trace_generation/`.
    -   Prioritize unit tests for new blocks (SAS, CECDU) before integration.
-   **CI/CD:** Run `scripts/run_all_cocotb.sh` to validate all changes.

## Coding Standards
-   **Language:** SystemVerilog (IEEE 1800-2017).
-   **Style:** **Strict RTL.**
    -   Explicit clock/reset logic.
    -   No high-level synthesis (HLS) pragmas or constructs.
    -   Adhere to `doc/VerilogCodingStyle.md` (lowRISC style).
    -   **Naming:** `lower_snake_case` for signals/modules, `UpperCamelCase` for parameters/constants, `ALL_CAPS` for macros.
    -   **Reset:** Active-low asynchronous reset (`rst_ni`).
-   **Linter:** Use standard SystemVerilog linters (e.g., Verible) configured to the project style.

## Documentation
-   **Format:** Markdown (`.md`) for all specs, guides, and architectural notes.
-   **Location:** Keep documentation close to code (e.g., `doc/`, `conductor/`).
-   **Diagrams:** Use Mermaid or ASCII art for inline flowcharts and state machines.
