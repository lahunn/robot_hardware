根据目前的代码检查结果，以下模块仍处于 Placeholder（占位） 阶段，需要进一步细化实现以达到系统规格要求：

  1. 核心计算模块 (Execution Core)
   * `rtl/cdu/intersection_unit.sv` (求交单元):
       * 现状: 目前仅包含一个简单的状态机，始终返回“无碰撞”。
       * 细化需求: 实现真实的 Sphere-AABB 求交算法。包括计算球心到 AABB 的最近点、距离平方计算以及与半径平方的比较（Q2.14 定点数运算）。
   * `rtl/cdu/cdu_core.sv` (CDU 核心控制):
       * 现状: 使用 5 个周期的固定计数器模拟延迟，且使用硬编码的 Dummy AABB。
       * 细化需求: 实现完整的 八叉树遍历状态机 (DFS Traversal)。包括从 env_memory_wrapper 读取节点数据、解析节点状态位、维护遍历堆栈、以及根据 intersection_unit 的结果决定回溯或继续深入。

  2. 球体生成模块 (Front-End)
   * `rtl/sgu/parallel_transform_engine.sv` (并行变换引擎):
       * 现状: 目前仅实现了坐标平移 ($P_{global} = P_{local} + T$)，忽略了旋转矩阵 $R$。
       * 细化需求: 实现完整的 SIMD 矩阵乘加运算 ($P_{global} = R \cdot P_{local} + T$)。需要利用 DSP 资源高效执行 4 路并行的 3x3 矩阵与向量乘法。

  3. 任务调度与分发 (Back-End)
   * `rtl/dispatcher/load_balancer.sv` (负载均衡器):
       * 现状: 空模块。
       * 细化需求: 在 dispatcher_unit 内部或作为独立模块实现 Round-robin 或 Least-Busy 调度算法，确保 4 个 CDU 核心的负载均匀，提高系统整体吞吐率。
   * `rtl/dispatcher/task_filter.sv` (任务过滤器):
       * 现状: 空模块。
       * 细化需求: 实现基于 Predictor 结果的过滤逻辑（尽管目前部分逻辑已在 dispatcher_unit 中实现，但可能需要独立的模块化处理）。

  4. 预测与状态更新 (待补充)
   * `rtl/predictor/predictor_subsystem.sv`:
       * 现状: 虽然标记为 Functional，但其内部的 CHT 写回更新路径 (Query Update Unit, QUU) 尚未完全实现。目前仅支持读取预测，缺乏闭环更新历史表的功能。

  总结建议：
  接下来的开发重心应放在 `cdu_core.sv` 和 `intersection_unit.sv`，因为这两个模块决定了碰撞检测的正确性和硬件加速的实际性能。