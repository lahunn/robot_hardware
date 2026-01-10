---
applyTo: '**/*.{v,sv,vh,svh}'
---

1.  **遵循 SystemVerilog 优先原则**：除非明确要求使用 Verilog-2001，否则优先使用 SystemVerilog 特性（如 `logic`, `always_comb`, `always_ff`）。
2.  **代码简洁与 RTL 纯净**：尽量保持逻辑简洁，避免过度设计。除非是 Testbench，否则严禁在 RTL 代码中使用 `initial` 块或 `fork-join` 等不可综合语句。
3.  **遵循标准命名规范**：
    * 信号和模块名使用 `lower_case_with_underscores`。
    * 时钟信号统一使用 `clk`，复位信号使用 `rst_n`（低电平有效）。
    * 常量和参数使用 `UPPER_CASE`。
4.  **接口与实例化约束**：
    * 模块实例化必须使用“按名称关联”（Named Port Connection），严禁使用位置关联。
    * 对于复杂的总线，尽量使用 `interface` 以减少顶层连线的混乱。
5.  **减少改动范围**：在重构或修复 bug 时，应尽量减少代码修改量（Minimize diffs），保持原有的对齐风格和注释排版。
6.  **赋值安全性**：
    * `always_ff`（时序逻辑）必须使用非阻塞赋值 `< =`。
    * `always_comb`（组合逻辑）必须使用阻塞赋值 `=`。
    * 严禁在同一个 `always` 块中混合使用两种赋值。
7.  **避免隐含锁存器 (Latch)**：在编写组合逻辑（`always_comb` 或 `case` 语句）时，必须覆盖所有分支情况或提供默认赋值（default），确保不产生 Latch。
8.  **禁止新建无关文件**：除非明确要求，否则在完成逻辑修改后，不要自动生成 Testbench、约束文件（SDC）或额外的说明文档。
9.  **注释要求**：代码注释应简洁明了，仅解释复杂的算法逻辑或时序关系，避免对显而易见的信号定义进行冗余注释。