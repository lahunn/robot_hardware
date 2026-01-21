import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer

class AxiLiteMaster:
    def __init__(self, dut, prefix="s_axi"):
        self.dut = dut
        self.prefix = prefix
        self.clk = dut.clk
        
        # AW channel
        self.awaddr = getattr(dut, f"{prefix}_awaddr")
        self.awvalid = getattr(dut, f"{prefix}_awvalid")
        self.awready = getattr(dut, f"{prefix}_awready")
        
        # W channel
        self.wdata = getattr(dut, f"{prefix}_wdata")
        self.wstrb = getattr(dut, f"{prefix}_wstrb")
        self.wvalid = getattr(dut, f"{prefix}_wvalid")
        self.wready = getattr(dut, f"{prefix}_wready")
        
        # B channel
        self.bresp = getattr(dut, f"{prefix}_bresp")
        self.bvalid = getattr(dut, f"{prefix}_bvalid")
        self.bready = getattr(dut, f"{prefix}_bready")
        
        # AR channel
        self.araddr = getattr(dut, f"{prefix}_araddr")
        self.arvalid = getattr(dut, f"{prefix}_arvalid")
        self.arready = getattr(dut, f"{prefix}_arready")
        
        # R channel
        self.rdata = getattr(dut, f"{prefix}_rdata")
        self.rresp = getattr(dut, f"{prefix}_rresp")
        self.rvalid = getattr(dut, f"{prefix}_rvalid")
        self.rready = getattr(dut, f"{prefix}_rready")

    async def write(self, address, value):
        await RisingEdge(self.clk)
        self.awaddr.value = address
        self.awvalid.value = 1
        self.wdata.value = value
        self.wstrb.value = 0xF
        self.wvalid.value = 1
        self.bready.value = 1
        
        while True:
            await RisingEdge(self.clk)
            if self.awready.value and self.wready.value:
                break
        
        self.awvalid.value = 0
        self.wvalid.value = 0
        
        while True:
            if self.bvalid.value:
                break
            await RisingEdge(self.clk)
        
        self.bready.value = 0
        await RisingEdge(self.clk)

    async def read(self, address):
        await RisingEdge(self.clk)
        self.araddr.value = address
        self.arvalid.value = 1
        self.rready.value = 1
        
        while True:
            await RisingEdge(self.clk)
            if self.arready.value:
                break
        
        self.arvalid.value = 0
        
        while True:
            if self.rvalid.value:
                res = int(self.rdata.value)
                break
            await RisingEdge(self.clk)
            
        self.rready.value = 0
        await RisingEdge(self.clk)
        return res

async def reset_dut(dut):
    dut.rst_n.value = 0
    await Timer(20, units="ns")
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)

@cocotb.test()
async def test_axi_lite_regs(dut):
    """Verify AXI4-Lite register access for SAS Top."""
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    axi = AxiLiteMaster(dut)
    await reset_dut(dut)
    
    # Test REG_CTRL (0x00)
    test_val = 0x12345678
    await axi.write(0x0000, test_val)
    read_val = await axi.read(0x0000)
    
    dut._log.info(f"REG_CTRL Write: {hex(test_val)}, Read: {hex(read_val)}")
    assert read_val == test_val, "REG_CTRL readback failed"
    
    # Test RO registers (should return defaults or placeholders)
    status = await axi.read(0x0004)
    dut._log.info(f"REG_STATUS: {hex(status)}")
    
    bitmap = await axi.read(0x0008)
    dut._log.info(f"REG_COLLISION_BITMAP: {hex(bitmap)}")
    
    motion_status = await axi.read(0x000C)
    dut._log.info(f"REG_MOTION_STATUS: {hex(motion_status)}")
    
    # Test invalid address
    invalid = await axi.read(0xDEAD)
    dut._log.info(f"Invalid Address Read: {hex(invalid)}")
    assert invalid == 0xDEADBEEF, "Invalid address should return DEADBEEF"
