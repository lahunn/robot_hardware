from .hal import MPAccelHAL
import cocotb
from cocotb.triggers import RisingEdge, Timer

class CocotbHALAdapter(MPAccelHAL):
    def __init__(self, axi_master, dut=None):
        """
        Cocotb 仿真环境下的硬件抽象层适配器
        Args:
            axi_master: cocotbext-axi 的 AxiMaster 实例
            dut: 顶层 DUT 实例 (用于直接观察 irq_o 信号)
        """
        self.axi = axi_master
        self.dut = dut

    async def write(self, addr: int, data: int):
        """通过 AXI-Lite 写入一个 32-bit 字"""
        # data 转换为 4 字节的小端序字节流
        await self.axi.write(int(addr), int(data).to_bytes(4, byteorder='little'))

    async def read(self, addr: int) -> int:
        """通过 AXI-Lite 读取一个 32-bit 字"""
        resp = await self.axi.read(int(addr), 4)
        return int.from_bytes(resp.data, byteorder='little')

    async def wait_for_irq(self, timeout: int = 1000000):
        """
        在仿真中等待硬件中断 (irq_o)
        Args:
            timeout: 最大等待的周期数 (而非微秒)
        """
        if self.dut is not None and hasattr(self.dut, 'irq_o'):
            for _ in range(timeout):
                await RisingEdge(self.dut.clk)
                if self.dut.irq_o.value:
                    return
            raise TimeoutError("Simulation timeout waiting for IRQ")
        else:
             # 如果无法访问引脚，降级为轮询状态寄存器
             start_time = cocotb.utils.get_sim_time('ns')
             while True:
                 status = await self.read(0x0004) # ADDR_STATUS
                 if not (status & 0x1) and (status & 0x2):
                     break
                 await RisingEdge(self.dut.clk)
                 # 粗略的超时检查 (假设 10ns 一个周期)
                 if (cocotb.utils.get_sim_time('ns') - start_time) > timeout * 10:
                     raise TimeoutError("Simulation timeout during polling")
