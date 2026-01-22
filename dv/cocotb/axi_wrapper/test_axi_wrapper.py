import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, FallingEdge
from cocotbext.axi import AxiLiteBus, AxiLiteMaster

class GenericBusMonitor:
    """
    Simple monitor for the internal Generic Bus (m_cfg_*)
    """
    def __init__(self, dut, name, clock):
        self.dut = dut
        self.name = name
        self.clock = clock
        self.log = dut._log

    async def monitor(self):
        while True:
            await RisingEdge(self.clock)
            # Capture signal values at Rising Edge
            en = self.dut.m_cfg_en.value
            we = self.dut.m_cfg_we.value
            addr = self.dut.m_cfg_addr.value
            wdata = self.dut.m_cfg_wdata.value
            
            # Simple logging or checking
            if en == 1:
                action = "WRITE" if we == 1 else "READ"
                self.log.info(f"[GenericBus] {action} Addr=0x{int(addr):08x} Data=0x{int(wdata):08x}")

async def reset_dut(dut):
    dut.rst_n.value = 0
    await Timer(20, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    dut._log.info("Reset complete")

@cocotb.test()
async def test_axi_write_read(dut):
    """
    Test basic AXI Write and Read sequences converted to Generic Bus
    """
    # 1. Setup Clock
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    # 2. Setup AXI Master
    axi_master = AxiLiteMaster(AxiLiteBus.from_prefix(dut, "s_axi"), dut.clk, dut.rst_n, reset_active_level=False)

    # 3. Setup Generic Bus Monitor
    mon = GenericBusMonitor(dut, "m_cfg", dut.clk)
    cocotb.start_soon(mon.monitor())

    # 4. Reset
    await reset_dut(dut)

    # -------------------------------------------------------
    # Test Case 1: Simple Write
    # -------------------------------------------------------
    dut._log.info("Test Case 1: AXI Write -> Generic Write")
    
    # Send AXI Write
    addr = 0x1000
    wdata = 0xDEADBEEF
    
    # Initiate write (non-blocking call, but we wait for result)
    # Note: cocotbext-axi write returns a result object
    write_task = cocotb.start_soon(axi_master.write(addr, wdata.to_bytes(4, 'little')))
    
    # Wait for the Generic Bus Pulse
    # We expect m_cfg_en=1, m_cfg_we=1, addr=0x1000, wdata=0xDEADBEEF
    await RisingEdge(dut.clk) 
    while dut.m_cfg_en.value == 0:
        await RisingEdge(dut.clk)
    
    # Check values on the bus
    assert dut.m_cfg_en.value == 1
    assert dut.m_cfg_we.value == 1
    assert dut.m_cfg_addr.value == addr
    assert dut.m_cfg_wdata.value == wdata
    dut._log.info("  -> Verified Generic Bus Write Pulse")

    await write_task # Wait for AXI handshake completion
    dut._log.info("  -> AXI Write Handshake Complete")
    
    await Timer(50, units="ns")

    # -------------------------------------------------------
    # Test Case 2: Simple Read
    # -------------------------------------------------------
    dut._log.info("Test Case 2: AXI Read -> Generic Read")
    
    # Drive return data on the Generic Bus side (Mocking a slave)
    mock_rdata = 0xCAFEBABE
    
    # Logic to drive m_cfg_rdata one cycle after read request (simulating 1 cycle latency)
    async def mock_slave_response():
        while True:
            await FallingEdge(dut.clk)
            if dut.m_cfg_en.value == 1 and dut.m_cfg_we.value == 0:
                dut.m_cfg_rdata.value = mock_rdata
            else:
                dut.m_cfg_rdata.value = 0
    
    cocotb.start_soon(mock_slave_response())

    # Send AXI Read
    read_addr = 0x2000
    read_res = await axi_master.read(read_addr, 4)
    
    rdata_int = int.from_bytes(read_res.data, byteorder='little')
    
    dut._log.info(f"  -> AXI Read Result: 0x{rdata_int:08x}")
    assert rdata_int == mock_rdata
    dut._log.info("  -> Verified Generic Bus Read & Data Return")

    await Timer(50, units="ns")
    
    # -------------------------------------------------------
    # Test Case 3: Back-to-Back Write (Stress Test)
    # -------------------------------------------------------
    dut._log.info("Test Case 3: Back-to-Back Writes")
    
    for i in range(5):
        addr = 0x3000 + (i*4)
        data = 0xA0 + i
        await axi_master.write(addr, data.to_bytes(4, 'little'))
        
    dut._log.info("  -> Back-to-Back Writes Complete")

