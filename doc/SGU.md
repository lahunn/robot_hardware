SGU 全速流水线 (The "Link-a-Cycle" Pipeline)
  为了达成目标，我们规划如下流水线对齐方式：
  阶段 1：FK 矩阵链（单周期迭代）
   * 资源：实例化 1 组高性能组合逻辑矩阵乘法器（36个乘法器核）。
   * 行为：
       * T1：$T_0^1 = T_{base} \cdot T_{local\_1}$ (寄存器锁存)
       * T2：$T_0^2 = T_0^1 \cdot T_{local\_2}$ (锁存)
       * ...
       * T7：$T_0^7 = T_0^6 \cdot T_{local\_7}$ (全部完成)
   * 结果：仅需 7 个周期，Frame N+1 的所有位姿就绪。

  阶段 2：SGU 零停顿发射 (Zero-Overhead Streaming)
  要实现每个周期输出一个 Link，SGU 的控制逻辑必须预见性地从 Pose Buffer 读取数据。
  ┌──────┬────────────────┬────────────────┬────────────────┬────────────────┬───────────────┐
  │ 周期 │ S1: 寻址 (AGU) │ S2: 读取 (MEM) │ S3: 旋转 (MUL) │ S4: 累加 (ADD) │ S5: 输出 (WB) │
  ├──────┼────────────────┼────────────────┼────────────────┼────────────────┼───────────────┤
  │ T    │ Link 1 addr    │ -              │ -              │ -              │ -             │
  │ T+1  │ Link 2 addr    │ Link 1 data    │ -              │ -              │ -             │
  │ T+2  │ Link 3 addr    │ Link 2 data    │ Link 1 calc    │ -              │ -             │
  │ T+3  │ Link 4 addr    │ Link 3 data    │ Link 2 calc    │ Link 1 sum     │ -             │
  │ T+4  │ Link 5 addr    │ Link 4 data    │ Link 3 calc    │ Link 2 sum     │ Link 1 DONE   │
  │ T+5  │ Link 6 addr    │ Link 5 data    │ Link 4 calc    │ Link 3 sum     │ Link 2 DONE   │
  └──────┴────────────────┴────────────────┴────────────────┴────────────────┴───────────────┘

  结果：从 T+4 开始，流水线进入“满载”状态，每个时钟周期抛出一个连杆的所有球体。

  4. 最终技术方案确定

   1. Trig Unit (sin_cos_unit.sv)：分时复用（1路），7周期产出 7 组 $\sin/\cos$。
   2. FK Multiplier (fk_engine.sv)：单周期延迟高性能矩阵乘法器。
   3. Pose Buffer：双缓冲，确保 SGU 可以在 FK 计算下一帧时，以 1/cycle 的速度无缝读取当前帧矩阵。
   4. SGU Controller：实现 地址预跳变逻辑，在当前连杆最后一行数据读出的同时，地址总线立即指向下一连杆，消除切换气泡。