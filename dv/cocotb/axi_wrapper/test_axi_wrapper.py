import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer, FallingEdge
from cocotbext.axi import AxiBus, AxiMaster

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
    dut.S_AXI_ARESETN.value = 0
    await Timer(20, units="ns")
    dut.S_AXI_ARESETN.value = 1
    await RisingEdge(dut.S_AXI_ACLK)
    dut._log.info("Reset complete")

@cocotb.test()
async def test_axi_write_read(dut):
    """
    Test basic AXI Write and Read sequences converted to Generic Bus
    """
    # 1. Setup Clock
    cocotb.start_soon(Clock(dut.S_AXI_ACLK, 10, units="ns").start())

    # 2. Setup AXI Master (Full)
    axi_master = AxiMaster(AxiBus.from_prefix(dut, "S_AXI"), dut.S_AXI_ACLK, dut.S_AXI_ARESETN, reset_active_level=False)

    # 3. Setup Generic Bus Monitor
    mon = GenericBusMonitor(dut, "m_cfg", dut.S_AXI_ACLK)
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
    
    await axi_master.write(addr, wdata.to_bytes(4, 'little'))
    
    # We can check monitor logs or internal signals if needed.
    # The GenericBusMonitor will log the access.

    await Timer(50, units="ns")

    # -------------------------------------------------------
    # Test Case 2: Simple Read
    # -------------------------------------------------------
    dut._log.info("Test Case 2: AXI Read -> Generic Read")
    
    # Drive return data on the Generic Bus side (Mocking a slave)
    mock_rdata = 0xCAFEBABE
    
    # Logic to drive m_cfg_rdata when read request is active
    async def mock_slave_response():
        while True:
            await FallingEdge(dut.S_AXI_ACLK)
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
    
    await Timer(50, units="ns")
    
    # -------------------------------------------------------
    # Test Case 3: Burst Write
    # -------------------------------------------------------
    dut._log.info("Test Case 3: Burst Write")
    
    burst_data = [0x11223344, 0x55667788, 0x99AABBCC, 0xDDEEFF00]
    burst_bytes = b"".join([d.to_bytes(4, 'little') for d in burst_data])
    
    await axi_master.write(0x3000, burst_bytes)
    
    dut._log.info("  -> Burst Write Complete")
    await Timer(100, units="ns")

    # -------------------------------------------------------
    # Test Case 4: Burst Read
    # -------------------------------------------------------
    dut._log.info("Test Case 4: Burst Read")
    
    # For burst read, we need a smarter mock slave that provides different data
    async def smart_mock_slave():
        counter = 0x100
        while True:
            await FallingEdge(dut.S_AXI_ACLK)
            if dut.m_cfg_en.value == 1 and dut.m_cfg_we.value == 0:
                dut.m_cfg_rdata.value = counter
                counter += 1
    
    # Stop the previous simple mock and start this one
    # (In a real test we'd manage this better)
    cocotb.start_soon(smart_mock_slave())
    
    read_res = await axi_master.read(0x4000, 16) # 4 words
    dut._log.info(f"  -> Burst Read Result: {read_res.data.hex()}")
    
    await Timer(100, units="ns")