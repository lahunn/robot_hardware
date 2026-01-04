  先读包与常量：看 include/scopu_pkg.sv 和 fixed_point_pkg.sv，核对与规格书的数值格式、数据包定义一致性，列出缺口与 TODO。
  明确顶层接口：快速通读 top/s_copu_top.sv 与 s_copu_axi_wrapper.sv，核对 AXI4-Lite、rx/tx 流接口、irq 与文档 3.x 的要求，补全端口占位与寄存器映射框架。
  定义全局寄存器框架：在 global_csr.sv 搭好寄存器地址表和复位值（G_CTRL/G_STATUS/...）,也能保证顶层端口与后续模块对齐。
  从无外设依赖的流控模块入手：common/skid_buffer.sv、sync_fifo.sv、arbiter_rr.sv，确认时序/握手范式，便于在后续模块复用。
  优先实现/梳理前端数据路径骨架：sgu/sphere_gen_top.sv + fk_engine.sv + parallel_transform_engine.sv + local_geom_sram.sv。先把状态机、握手和宽度打通，算术可以用占位或简化版，确保 4-lane 流水线和 valid mask 路径跑通。
  Dispatcher & 队列：dispatcher_unit.sv、priority_queue.sv、asymmetric_fifo.sv，先实现路由与反压，再细化策略。
  Predictor 骨架：predictor_subsystem.sv、cht_memory_controller.sv、spatial_hasher.sv、prediction_logic.sv。先拉通接口与 CHT 存取协议，评分/阈值可先固定值。
  CDU 与结果回收：cdu_core.sv/cdu_cluster_top.sv、result_collector.sv。先实现最小求交路径或占位（始终“安全/无碰撞”），验证整体流程。
  
  早建仿真支撑：dv/cocotb/tests 下挑一个最小 top（比如 s_copu_top 包装的烟雾测试），先把 AXI 写寄存器、喂一帧 rx_data、观察 tx_valid/irq 行为。
  持续校对地址映射：对照 spec 3.6 的 0x0000/0x1000/0x2000 区，确保全局 CSR、SGU 配置、DEM 区在 RTL 中占位一致。
  版本化 TODO：在各模块顶部列出实现阶段（占位/功能/优化），逐步替换占位逻辑。