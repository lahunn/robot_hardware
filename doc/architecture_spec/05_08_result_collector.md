## 5.8 Result Collector (结果收集单元)

鉴于 S-COPU 主要用于快速剔除无效轨迹，系统不再回传逐个球体的检测结果，而是采用 **“全批次聚合 (Batch Aggregation)”** 策略。Result Collector 的职责简化为实时维护当前批次（Batch/Trajectory）的全局安全状态，并在所有任务完成后向主机报告唯一的 **最终结果 (Final Pass/Fail Result)**。

### 5.7.1 Design Strategy (设计策略)

- Boolean Reduction (布尔归约):

  忽略具体的 sphere_id，利用逻辑 OR 运算将所有 CDU Core 的 is_coll 信号聚合成一个全局的 "Sticky Collision Flag" (粘滞碰撞标志)。

- In-Flight Tracking (在途任务追踪):

  使用一个 Up/Down Counter (加减计数器) 来跟踪当前硬件流水线中剩余的任务数量，以精确判断批次是否结束。

  - Dispatcher 发出任务 $\rightarrow$ 计数器 +1。
  - CDU 返回结果 $\rightarrow$ 计数器 -1。
  - 计数器归零 $\rightarrow$ 批次完成。

### 5.7.2 Internal Logic (内部逻辑)

Result Collector 主要包含三个寄存器逻辑块：

#### 1. Collision Sticky Bit (粘滞碰撞位)

这是一个“一旦置位，必须显式清除”的标志位。

- **Reset**: 在新批次开始前（由主机写寄存器或 Dispatcher 信号触发）清零。

- **Update**: 每个时钟周期，检查所有 CDU 的反馈。

  $$Global\_Coll\_Reg \Leftarrow Global\_Coll\_Reg \ | \ (cdu\_valid[0] \& cdu\_result[0].is\_coll) \ | \ ... \ | \ (cdu\_valid[3] \& cdu\_result[3].is\_coll)$$

- **Effect**: 只要任何一个球体报告了碰撞，该位就变为 `1` 并保持，直到批次结束。

#### 2. Task In-Flight Counter (在途计数器)

用于判断何时产生中断。

- **Increment**: 当 Dispatcher 成功分发一个任务时 (`dispatcher_fire_i`)。
- **Decrement**: 当任意 CDU 完成一个任务时 (`PopCount(cdu_valid_i)`)。
- **Completion**: 当 `Dispatcher_Done` 信号有效 **且** `Counter == 0` 时，触发 `batch_done_o`。

#### 3. Interrupt Generation (中断生成)

- **Done Interrupt**: 正常完成所有计算，CPU 读取 `Global_Coll_Reg` 获取最终结果。
- **Fail-Fast Interrupt (Optional)**: (可选) 如果 `Global_Coll_Reg` 变高，立即触发中断。允许 CPU 提前终止后续的轨迹生成（无需等待当前批次剩下的球体跑完）。

### 5.7.3 Module Interface (接口定义)

接口变得极其简单，不再有流式数据总线，只有一个状态接口。

```
module result_collector import scopu_pkg::* (
    input  logic           clk,
    input  logic           rst_n,

    // ---------------------------------------------------------
    // 1. Control Signals (From Controller/Dispatcher)
    // ---------------------------------------------------------
    input  logic           batch_start_i,    // Reset internal flags
    input  logic           dispatcher_fire_i,// Increment Counter (+1 task)
    input  logic           all_tasks_sent_i, // Dispatcher has finished its job

    // ---------------------------------------------------------
    // 2. Upstream: From 4 CDU Cores
    // ---------------------------------------------------------
    input  logic [3:0]     cdu_valid_i,      // Handshake Request
    input  cdu_result_t    cdu_result_i [3:0], // Result Payload {is_coll, center...}
    // Note: No 'ready' output needed. Collector allows simple fire-and-forget.

    // ---------------------------------------------------------
    // 3. System Interface (CSR / Interrupt)
    // ---------------------------------------------------------
    output logic           irq_done_o,       // Interrupt: Batch Complete
    output logic           final_result_o,   // 1=Collision (Fail), 0=Safe (Pass)
    output logic           is_busy_o         // 1=Tasks still running
);
```