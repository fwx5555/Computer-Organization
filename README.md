# 计算机组成原理（研讨课）

中国科学院大学（UCAS） · 范万翔 · 2024 级 · 2025–2026 学年（大二）

从 ALU 和寄存器堆搭建简单 CPU，再用状态机实现多周期 MIPS 处理器。随后加入指令缓存和数据缓存，并通过卷积、池化及硬件加速实验研究性能。

## 实验与报告

| 实验 | 实现内容 | 报告 |
| --- | --- | --- |
| 1 | 算术逻辑运算和寄存器读写 | [基础部件](reports/prj1.pdf) |
| 2 | 将取指、译码、执行、访存和写回连成处理器数据通路 | [简单 CPU](reports/prj2.pdf) |
| 3 | 用状态机控制多周期执行，处理取指和访存等待 | [MIPS 处理器](reports/prj3.pdf) |
| 4 | 分离指令缓存与数据缓存，处理替换和脏块写回 | [高速缓存](reports/prj4-cache.pdf) |
| 4 | 实现卷积和池化，调用硬件加速器并测量性能 | [深度学习与硬件加速](reports/prj4-dnn.pdf) |

## 源码入口

- [硬件设计](fpga/design/ucas-cod/hardware/sources/) · [多周期 CPU](fpga/design/ucas-cod/hardware/sources/custom_cpu/mips/custom_cpu.v) · [缓存](fpga/design/ucas-cod/hardware/sources/custom_cpu/cache/)
- [仿真环境](fpga/design/ucas-cod/hardware/sim/) · [软件与测试程序](software/workload/ucas-cod/) · [卷积与池化](software/workload/ucas-cod/benchmark/simple_test/dnn_test/src/conv.c)

保留课程 GitLab 的 master 快照（41230f69），包括课程框架、参考实现、构建脚本和测试数据。部分构建与上板步骤依赖课程环境。
