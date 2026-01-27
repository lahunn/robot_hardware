# SystemVerilog Coding Standard (Condensed)

Based on the [lowRISC Verilog Coding Style Guide](https://github.com/lowRISC/style-guides/blob/master/VerilogCodingStyle.md).

## 1. File Structure & Basics
*   **Language**: SystemVerilog-2017 (`.sv` extension). Headers use `.svh`.
*   **Line Length**: Max 100 characters.
*   **Indentation**: **2 Spaces**. No tabs.
*   **Endings**: UNIX style (`\n`).
*   **Directives**: Keep preprocessor directives (`ifdef`, `else`) left-aligned (un-indented).

## 2. Naming Conventions

| Item | Style | Example |
| :--- | :--- | :--- |
| **Modules / Instances** | `lower_snake_case` | `my_fifo`, `u_controller` |
| **Signals / Variables** | `lower_snake_case` | `data_valid`, `packet_count` |
| **Ports** | `lower_snake_case` + Suffix | `clk`, `rst_n`, `data_o` |
| **Parameters** (Tunable) | `UpperCamelCase` | `FifoDepth`, `DataWidth` |
| **Constants** (Local/Global) | `ALL_CAPS` | `OP_READ`, `MAX_DELAY` |
| **Macros** | `ALL_CAPS` | `ASSERT_KNOWN(...)` |
| **Typedefs** | `lower_snake_case` + `_t` | `pixel_t`, `state_t` |
| **Enums** | `lower_snake_case` + `_e` | `opcode_e` |
| **Enum Values** | `ALL_CAPS` or `UpperCamelCase` | `ST_IDLE`, `StIdle` |

### 2.1 Standard Suffixes
*   `_i` : Input (Exception: Clock and Reset signals like `clk`, `rst_n`)
*   `_o` : Output
*   `_io`: Inout
*   `_ni` : Active-low Reset Input (e.g., `rst_ni`)
*   `_q` : Flop Output (Current State)
*   `_d` : Flop Input (Next State)
*   `_n` : Active-low signal

## 3. Coding Style

### 3.1 Declarations
*   **Logic**: Use `logic` for synthesis (replaces `wire` and `reg`).
*   **No Implicit Nets**: All signals must be declared.
*   **Variable Placement**: All internal signals, variables, and `localparam` declarations must be placed at the **beginning of the module** (after the port list and before any logic blocks or assignments).
    *   **Exceptions**: Loop iterators inside `for` loops (e.g., `for (int i=0; ...)`) and `genvar` variables can be declared locally.
*   **Arrays**:
    *   Packed: `logic [7:0] data;` (Space around dimensions).
    *   Unpacked: `logic data[128];` (No space before dimension).

### 3.2 Modules & Instantiation
*   **Ports**: Use ANSI style (combined direction and type).
*   **Instantiation**: **Named mapping only** (`.port(sig)`). No positional mapping.
    *   Allowed: `.clk` (implicit connection if names match).
    *   *Prohibited*: `.*` (wildcard connection).

### 3.3 Combinational Logic
*   Use `always_comb` (not `always @*`).
*   Use **Blocking Assignments** (`=`).
*   Ensure all branches/cases are covered (use `default` in case).
*   **Logic Separation**: Unless variables are tightly coupled (i.e., they change under strictly identical conditions), each variable should be assigned in its own separate `always_comb` block.

### 3.4 Sequential Logic
*   Use `always_ff @(posedge clk or negedge rst_n)`.
*   Use **Non-Blocking Assignments** (`<=`).
*   **Reset**: Asynchronous, Active-Low (`rst_n`).
*   Avoid latches. If needed, use `always_latch`.
*   **Logic Separation**: Similar to combinational logic, unless variables are tightly coupled, each registered signal should be updated in its own separate `always_ff` block.

### 3.5 FSM Style (Three-Part / 三段式)
*   Use `enum` for state definitions.
*   FSMs **must** use the **Three-Part (三段式)** style to separate state registers, next-state logic, and output logic.
*   The three parts are:
    1.  **State Register**: Sequential block (`always_ff`) for state transitions.
    2.  **Next-State Logic**: Combinational block (`always_comb`) to determine the next state.
    3.  **Output Logic**: Combinational (`always_comb`) or Sequential (`always_ff`) block to drive output signals. **Each output signal must have its own separate `always` block.**

```systemverilog
// Example Three-Part FSM Structure
typedef enum logic [1:0] { StIdle, StActive } state_e;
state_e state_q, state_d;

// 1. State Register (Sequential)
always_ff @(posedge clk or negedge rst_n) begin
  if (!rst_n) state_q <= StIdle;
  else         state_q <= state_d;
end

// 2. Next-State Logic (Combinational)
always_comb begin
  state_d = state_q; // Default: hold state
  unique case (state_q)
    StIdle:   if (start_i) state_d = StActive;
    StActive: state_d = StIdle;
    default:  state_d = StIdle;
  endcase
end

// 3. Output Logic (Combinational or Sequential)
// Rule: Each output signal must be driven by its own independent block.

// Output 1: ready_o
always_comb begin
  ready_o = 1'b0;
  unique case (state_q)
    StIdle:   ready_o = 1'b1;
    default:  ready_o = 1'b0;
  endcase
end

// Output 2: active_o
always_comb begin
  active_o = 1'b0;
  unique case (state_q)
    StActive: active_o = 1'b1;
    default:  active_o = 1'b0;
  endcase
end
```

## 4. Safety & Synthesis Best Practices
*   **Explicit Widths**: Always specify width for number literals (e.g., `4'd0` instead of `0`).
*   **No Multi-bit Booleans**: Do not use `if (vector)` for multi-bit signals. Use `if (vector != '0)`.
*   **No X Assignments**: Do not assign `'bx` or `'X` in RTL. Use assertions (`ASSERT_KNOWN`) to verify validity.
*   **Case Statements**: Use `unique case` or `priority case` where appropriate.

```