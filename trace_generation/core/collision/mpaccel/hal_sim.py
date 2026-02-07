import struct
from .hal import MPAccelHAL

class CocotbHALAdapter(MPAccelHAL):
    """
    Adapter that hooks MPAccelDriver into cocotb simulation.
    Overrides hardware MMAP access with cocotbext-axi Master transactions.
    """
    def __init__(self, axi_master):
        # We don't call super().__init__ because we don't want to open /dev/mem
        self.axi_master = axi_master

    async def write32(self, offset: int, value: int):
        """cocotb-compatible write."""
        await self.axi_master.write(offset, struct.pack("<I", value & 0xFFFFFFFF))

    async def read32(self, offset: int) -> int:
        """cocotb-compatible read."""
        res = await self.axi_master.read(offset, 4)
        return struct.unpack("<I", res.data)[0]

    async def write_block(self, offset: int, data: bytes):
        """cocotb-compatible block write utilizing AXI Burst capability."""
        await self.axi_master.write(offset, data)

    async def wait_for_irq(self):
        """In simulation, we wait for a short duration."""
        await self.sleep(1e-8) # 10ns

    async def sleep(self, seconds: float):
        """cocotb-compatible sleep using Timer."""
        from cocotb.triggers import Timer
        await Timer(int(seconds * 1e9), units='ns')

    def close(self):
        pass
