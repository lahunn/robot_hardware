import mmap
import os
import struct
import asyncio

class MPAccelHAL:
    """
    Async MPAccel Hardware Abstraction Layer.
    Compatible with asyncio on Linux and cocotb in simulation.
    """
    def __init__(self, base_addr: int, size: int = 0x10000):
        self.base_addr = base_addr
        self.size = size
        self.fd = None
        self.mem = None
        
        try:
            self.fd = os.open("/dev/mem", os.O_RDWR | os.O_SYNC)
            self.mem = mmap.mmap(
                self.fd, 
                self.size, 
                mmap.MAP_SHARED, 
                mmap.PROT_READ | mmap.PROT_WRITE, 
                offset=self.base_addr
            )
        except PermissionError:
            print("[Error] Access to /dev/mem requires root privileges.")
            raise
        except Exception as e:
            # Fallback or silent fail for simulation environments where /dev/mem doesn't exist
            pass

    async def write32(self, offset: int, value: int):
        """Write a 32-bit unsigned integer."""
        self.mem[offset:offset+4] = struct.pack("<I", value & 0xFFFFFFFF)

    async def read32(self, offset: int) -> int:
        """Read a 32-bit unsigned integer."""
        return struct.unpack("<I", self.mem[offset:offset+4])[0]

    async def write_block(self, offset: int, data: bytes):
        """Write a block of bytes."""
        self.mem[offset:offset+len(data)] = data

    async def wait_for_irq(self):
        """
        On real hardware, this would wait for a UIO interrupt.
        """
        # Placeholder for Linux UIO/Poll logic
        await self.sleep(0.001)

    async def sleep(self, seconds: float):
        """
        Generic sleep abstraction to support both asyncio and cocotb.
        """
        await asyncio.sleep(seconds)

    def close(self):
        if self.mem:
            self.mem.close()
        if self.fd:
            os.close(self.fd)