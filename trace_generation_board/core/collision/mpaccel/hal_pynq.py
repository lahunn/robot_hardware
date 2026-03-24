from .hal import MPAccelHAL
from .config import OFF_CTRL, OFF_STATUS
import asyncio
import time

class PynqHALAdapter(MPAccelHAL):
    def __init__(self, ip_handle, use_interrupt: bool = True):
        """
        Args:
            ip_handle: The IP object from pynq.Overlay
            use_interrupt: If False, force polling mode even if hardware supports IRQ.
        """
        self.ip = ip_handle
        self.use_interrupt = use_interrupt
        self.intr_name = None
        
        if self.use_interrupt:
            if hasattr(self.ip, 'irq_o'):
                self.intr_name = 'irq_o'
            elif hasattr(self.ip, 'interrupt'):
                self.intr_name = 'interrupt'
        
        if self.intr_name:
            print(f"[DEBUG] PynqHALAdapter: Using hardware interrupt via '.{self.intr_name}'")
        else:
            mode = "Forced" if not use_interrupt else "Fallback"
            print(f"[DEBUG] PynqHALAdapter: {mode} Polling mode active.")

    async def write(self, addr: int, data: int):
        """Writes a 32-bit word. Forces cast to int to avoid numpy type issues."""
        self.ip.write(int(addr), int(data))

    async def read(self, addr: int) -> int:
        """Reads a 32-bit word."""
        return int(self.ip.read(int(addr)))

    async def wait_for_irq(self, timeout: int = 1000000):
        """
        Wait for hardware completion.
        Args:
            timeout: Timeout in microseconds.
        """
        if self.intr_name:
            try:
                intr_obj = getattr(self.ip, self.intr_name)
                # Convert microseconds to seconds for asyncio.wait_for
                await asyncio.wait_for(intr_obj.wait(), timeout=timeout / 1e6)
                
                # Clear the interrupt in the IP (Bit 30 is irq_clear)
                ctrl_val = await self.read(OFF_CTRL)
                await self.write(OFF_CTRL, ctrl_val | (1 << 30))
                
            except asyncio.TimeoutError:
                raise TimeoutError(f"Hardware interrupt (.{self.intr_name}) timed out after {timeout}us")
        else:
            # High-performance Polling
            start_time = time.perf_counter()
            while True:
                status = await self.read(OFF_STATUS)
                # Check busy==0 and done==1
                if not (status & 0x1) and (status & 0x2):
                    break
                
                # Yield to the event loop without a fixed 1ms sleep.
                # This allows other async tasks to run but resumes polling immediately.
                await asyncio.sleep(0) 

                if (time.perf_counter() - start_time) * 1e6 > timeout:
                    raise TimeoutError(f"Hardware polling timed out after {timeout}us")
