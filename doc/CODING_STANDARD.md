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
| **Ports** | `lower_snake_case` + Suffix | `clk_i`, `data_o` |
| **Parameters** (Tunable) | `UpperCamelCase` | `FifoDepth`, `DataWidth` |
| **Constants** (Local/Global) | `ALL_CAPS` | `OP_READ`, `MAX_DELAY` |
| **Macros** | `ALL_CAPS` | `ASSERT_KNOWN(...)` |
| **Typedefs** | `lower_snake_case` + `_t` | `pixel_t`, `state_t` |
| **Enums** | `lower_snake_case` + `_e` | `opcode_e` |
| **Enum Values** | `ALL_CAPS` or `UpperCamelCase` | `ST_IDLE`, `StIdle` |

### 2.1 Standard Suffixes
*   `_i` : Input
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
*   **Arrays**:
    *   Packed: `logic [7:0] data;` (Space around dimensions).
    *   Unpacked: `logic data[128];` (No space before dimension).

### 3.2 Modules & Instantiation
*   **Ports**: Use ANSI style (combined direction and type).
*   **Instantiation**: **Named mapping only** (`.port(sig)`). No positional mapping.
    *   Allowed: `.clk_i` (implicit connection if names match).
    *   *Prohibited*: `.*` (wildcard connection).

### 3.3 Combinational Logic
*   Use `always_comb` (not `always @*`).
*   Use **Blocking Assignments** (`=`).
*   Ensure all branches/cases are covered (use `default` in case).

### 3.4 Sequential Logic
*   Use `always_ff @(posedge clk_i or negedge rst_ni)`.
*   Use **Non-Blocking Assignments** (`<=`).
*   **Reset**: Asynchronous, Active-Low (`rst_ni`).
*   Avoid latches. If needed, use `always_latch`.

### 3.5 FSM Style
*   Use `enum` for state definitions.
*   Separate **Sequential** (State Register) and **Combinational** (Next State Logic) blocks.

```systemverilog
// Example FSM Structure
typedef enum logic [1:0] { StIdle, StActive } state_e;
state_e state_q, state_d;

// Sequential Block (Current State)
always_ff @(posedge clk_i or negedge rst_ni) begin
  if (!rst_ni) state_q <= StIdle;
  else         state_q <= state_d;
end

// Combinational Block (Next State)
always_comb begin
  state_d = state_q; // Default to hold
  unique case (state_q)
    StIdle:   if (start) state_d = StActive;
    StActive: state_d = StIdle;
    default:  state_d = StIdle;
  endcase
end
```

## 4. Safety & Synthesis Best Practices
*   **Explicit Widths**: Always specify width for number literals (e.g., `4'd0` instead of `0`).
*   **No Multi-bit Booleans**: Do not use `if (vector)` for multi-bit signals. Use `if (vector != '0)`.
*   **No X Assignments**: Do not assign `'bx` or `'X` in RTL. Use assertions (`ASSERT_KNOWN`) to verify validity.
*   **Case Statements**: Use `unique case` or `priority case` where appropriate.

```