# SystemVerilog Code Style Guide

## Basics

### Summary

Verilog is the main logic design language for this project. This style guide defines the Comportable style for Verilog to promote consistency, best practices, and code sharing. It applies to both synthesizable RTL and testbench code.

### File Extensions

-   **.sv**: SystemVerilog file defining a module or package.
-   **.svh**: SystemVerilog header file intended to be included via `` `include``.
-   **.v**: Verilog-2001 file defining a module or package.
-   **.vh**: Verilog-2001 header file.

**Rule:** Use `.sv` for SystemVerilog files. Only `.sv` and `.v` files are compilation units.

### General File Appearance

-   **Line Length:** Wrap code at 100 characters per line.
-   **No Tabs:** Use spaces for indentation.
-   **No Trailing Spaces:** Delete trailing whitespace at the end of lines.
-   **Indentation:** Two spaces per level.
-   **File Endings:** All lines must end with a newline (`\n`).

### Begin / End

-   Use `begin` and `end` unless the whole statement fits on a single line.
-   `begin` must be on the same line as the preceding keyword.
-   `end` must start a new line.

### Spacing

-   **Comma-delimited Lists:** One space must separate the comma and the next character.
-   **Binary Operators:** Include whitespace on both sides (e.g., `a = b + c;`).
-   **Parentheses:**
    -   No space between function/task/macro name and open parenthesis.
    -   Space around packed dimensions in declarations (e.g., `logic [7:0] data;`).
-   **Keywords:** Include whitespace before and after SystemVerilog keywords.

## Naming

| Construct                            | Style                   |
| ------------------------------------ | ----------------------- |
| Declarations (module, class, package) | `lower_snake_case`      |
| Instance names                       | `lower_snake_case`      |
| Signals (nets and ports)             | `lower_snake_case`      |
| Variables, functions, tasks          | `lower_snake_case`      |
| Named code blocks                    | `lower_snake_case`      |
| \`define macros                      | `ALL_CAPS`              |
| Parameters (tunable)                 | `UpperCamelCase`        |
| Constants (localparam, enum values)  | `ALL_CAPS` or `UpperCamelCase` |
| Enumeration types                    | `lower_snake_case_e`    |
| Typedef types                        | `lower_snake_case_t`    |

### Suffixes

-   `_e`: Enumerated types.
-   `_t`: Typedefs.
-   `_n`: Active low signal.
-   `_d`, `_q`: Input and output of register.
-   `_i`, `_o`, `_io`: Module inputs, outputs, and bidirectionals.

## Language Features

### Preferred Constructs

-   Use `always_comb` instead of `always @*`.
-   Use `logic` instead of `reg` and `wire`.
-   Use `parameter` for package constants and module parameters.
-   Use `localparam` for module-scoped constants.

### Module Declaration

Use Verilog-2001 full port declaration style:

```systemverilog
module my_module #(
  parameter int unsigned Width = 8
) (
  input                    clk_i,
  input                    rst_ni,
  input [Width-1:0]        d_i,
  output logic [Width-1:0] q_o
);
```

### Module Instantiation

Use named ports and parameters for all instantiations. Align port expressions.

```systemverilog
my_module #(
  .Width(10)
) u_my_instance (
  .clk_i  (clk_i),
  .rst_ni (rst_ni),
  .d_i    (data_in),
  .q_o    (data_out)
);
```

### Sequential Logic

-   **Registers:** Use `always_ff` with non-blocking assignments (`<=`).
-   **Reset:** Active-low asynchronous reset (`rst_ni`).

```systemverilog
always_ff @(posedge clk_i or negedge rst_ni) begin
  if (!rst_ni) begin
    q_o <= '0;
  end else begin
    q_o <= d_i;
  end
end
```

### Combinational Logic

-   Use `always_comb` with blocking assignments (`=`).
-   Avoid latches. If needed, use `always_latch`.

### Don't Cares (X)

-   Do not use `X` literals in RTL to indicate "don't care".
-   Use assertions (`sva`) to flag invalid conditions.

```