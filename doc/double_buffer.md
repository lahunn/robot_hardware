#### 4.4 双通道预测与任务预加载机制 (Dual-Channel Prediction & Preloading)

> **设计意图：** 利用 CDU 执行当前 **Edge ()** 的时间窗口，预先启动 **Edge ()** 的生成与预测，实现计算与预取的完全重叠。

* **4.4.1 运动级流水线 (Motion-Level Pipelining)**
* **概念定义：** 将碰撞检测任务流划分为连续的 **Edges**（即算法中的 Edges）。
* **并行策略：**
* **执行阶段 (Execute Phase):** CDU 正在处理 Edge  的精细检测。
* **预取阶段 (Prefetch Phase):** 同时，SGU 和 Predictor 正在生成 Edge  的球体，计算哈希并填入影子队列。


* **收益目标：** 掩盖 SGU 生成与 Predictor 查表的前端延迟，使得 CDU 在完成当前任务后能零等待地切换到下一任务。


* **4.4.2 双通道 Ping-Pong 交互逻辑与状态机**
* **通道定义：** Channel A (Active) 处理当前 Edge ，Channel B (Shadow) 预加载 Edge 。
* **切换触发条件 (Switching Trigger Logic):** 硬件状态机监控以下两种互斥的终止条件，任意一种满足即触发 **Channel Swap**：
* **Case 1: 快速碰撞退出 (Early Exit on Collision)**
* **逻辑：** 当 CDU 在检测 Edge  的任意球体时发现碰撞。
* **硬件行为：** CDU 发出 `COLLISION_FOUND` 信号  立即终止当前 Edge 的剩余任务  状态机翻转，切换至 Edge 。
* *注：此时前端可能还未完成 Edge  的所有球体分发，剩余未处理球体将被直接丢弃（Flush）。*


* **Case 2: 穷尽安全确认 (Exhaustive Safe Completion)**
* **逻辑：** 前端已分发完 Edge  的所有球体 **且** CDU 已执行完所有球体的检测 **且** 未发现任何碰撞。
* **硬件信号：** `(Predictor_Done && Q_Active_Empty && CDU_Idle)`。
* **硬件行为：** 确认为无碰撞路径  状态机翻转，切换至 Edge 。


* **下溢处理 (Underrun Handling):** **(核心修正)**
* 若切换时前端尚未完成 Edge  的生成（即后端太快），CDU 切换到新通道后将自动进入**“流式处理”模式**——即 CDU 处理速度受限于前端生成速度（Consumer waits for Producer），直到前端追平或该 Edge 结束。


* **4.4.3 影子队列与流控机制**
* **Payload 定义：** **(核心修正)** 队列直接存储完整的球体几何信息 **** 及哈希预测结果。
* *设计理由：* 虽然占用了更多 SRAM，但这避免了 CDU 在检测阶段回读 SGU 的二次访存延迟，符合“空间换时间”的设计哲学。


* **上溢流控 (Back-pressure):** **(核心修正)**
* 当 SGU 生成速度过快，填满了 Shadow Queue (Edge  数据)，而 CDU 仍陷于 Edge  的复杂计算时，SGU **暂停流水线 (Stall)** 并保持低功耗待机，直到 Ping-Pong 切换发生。

