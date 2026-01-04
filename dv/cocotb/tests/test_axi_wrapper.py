import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer

class AxiLiteDriver:
    def __init__(self, dut, name, clock):
        self.dut = dut
        self.name = name
        self.clock = clock
        
    async def reset(self):
        self.dut.s_axi_awaddr.value = 0
        self.dut.s_axi_awvalid.value = 0
        self.dut.s_axi_wdata.value = 0
        self.dut.s_axi_wstrb.value = 0
        self.dut.s_axi_wvalid.value = 0
        self.dut.s_axi_bready.value = 0
        self.dut.s_axi_araddr.value = 0
        self.dut.s_axi_arvalid.value = 0
        self.dut.s_axi_rready.value = 0

    async def write(self, addr, data):
        # Drive Address and Data
        self.dut.s_axi_awaddr.value = addr
        self.dut.s_axi_awvalid.value = 1
        self.dut.s_axi_wdata.value = data
        self.dut.s_axi_wstrb.value = 0xF
        self.dut.s_axi_wvalid.value = 1
        self.dut.s_axi_bready.value = 1

        # Wait for handshake
        aw_done = False
        w_done = False
        
        while not (aw_done and w_done):
            await RisingEdge(self.clock)
            if self.dut.s_axi_awready.value:
                aw_done = True
                self.dut.s_axi_awvalid.value = 0
            if self.dut.s_axi_wready.value:
                w_done = True
                self.dut.s_axi_wvalid.value = 0
        
        # Wait for BVALID
        while not self.dut.s_axi_bvalid.value:
            await RisingEdge(self.clock)
            
        self.dut.s_axi_bready.value = 0
        
    async def read(self, addr):
        # Drive Read Address
        self.dut.s_axi_araddr.value = addr
        self.dut.s_axi_arvalid.value = 1
        self.dut.s_axi_rready.value = 1
        
        # Wait for AR handshake
        while not self.dut.s_axi_arready.value:
            await RisingEdge(self.clock)
            
        self.dut.s_axi_arvalid.value = 0
        
        # Wait for RVALID
        while not self.dut.s_axi_rvalid.value:
            await RisingEdge(self.clock)
            
        data = self.dut.s_axi_rdata.value
        resp = self.dut.s_axi_rresp.value
        
        self.dut.s_axi_rready.value = 0
        return data, resp

@cocotb.test()
async def test_axi_wrapper_basic(dut):
    """Test AXI Wrapper Read/Write functionality"""
    clock = Clock(dut.clk, 10, units="ns")
    cocotb.start_soon(clock.start())
    
    driver = AxiLiteDriver(dut, "s_axi", dut.clk)
    
    # Reset
    dut.rst_n.value = 0
    await driver.reset()
    dut.cfg_rdata_i.value = 0
    
    await RisingEdge(dut.clk)
    await RisingEdge(dut.clk)
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    
    dut._log.info("Test 1: Write Transaction")
    # Monitor internal interface
    write_addr = 0x100
    write_data = 0xDEADBEEF
    
    write_task = cocotb.start_soon(driver.write(write_addr, write_data))
    
    # Wait for cfg_we_o
    while not dut.cfg_we_o.value:
        await RisingEdge(dut.clk)
        
    assert dut.cfg_addr_o.value == write_addr
    assert dut.cfg_wdata_o.value == write_data
    dut._log.info("Write passed verification on internal bus")
    
    await write_task
    dut._log.info("Write transaction completed on AXI bus")
    
    await RisingEdge(dut.clk)
    
    dut._log.info("Test 2: Read Transaction")
    read_addr = 0x200
    expected_data = 0xCAFEBABE
    
    from cocotb.triggers import Edge

    # Set up internal mock response
    # When address appears, we provide data
    async def internal_mem_responder():
        # Initial check
        if int(dut.cfg_addr_o.value) == read_addr:
             dut.cfg_rdata_i.value = expected_data

        while True:
            await Edge(dut.cfg_addr_o)
            addr_val = int(dut.cfg_addr_o.value)
            
            if addr_val == read_addr:
                 dut.cfg_rdata_i.value = expected_data
            else:
                 dut.cfg_rdata_i.value = 0 # Noise
                 
    cocotb.start_soon(internal_mem_responder())
    
    read_data, read_resp = await driver.read(read_addr)
    
    # Convert to int for comparison
    read_data_int = int(read_data)
    read_resp_int = int(read_resp)
    
    assert read_data_int == expected_data, f"Read mismatch: got {read_data_int:x}, exp {expected_data:x}"
    assert read_resp_int == 0, "Read response error"
    
    dut._log.info("Read transaction completed successfully")
    
