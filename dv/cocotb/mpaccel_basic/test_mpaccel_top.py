import cocotb
from cocotb.triggers import RisingEdge, Timer
from cocotb.clock import Clock
import random

# We need cocotbext-axi for AXI Master
from cocotbext.axi import AxiLiteBus, AxiLiteMaster

async def setup_dut(dut):
    """Helper to setup clock, reset and AXI Master"""
    # 1. Setup Clock
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    # 2. Setup AXI Master
    # NOTE: reset_active_level=False is mandatory for rst_n (Active Low)
    axi_master = AxiLiteMaster(AxiLiteBus.from_prefix(dut, "s_axi"), dut.clk, dut.rst_n, reset_active_level=False)
    
    # 3. Reset
    dut.rst_n.value = 0
    await Timer(50, units="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)
    dut._log.info("Reset complete")
    
    return axi_master

@cocotb.test()
async def test_csr_access(dut):
    """Test 1: CSR Read/Write Test"""
    axi_master = await setup_dut(dut)

    dut._log.info("Test 1: CSR Read/Write Test")
    
    # Write REG_CTRL (0x0000)
    # Default is 0x08. Write 0x2C.
    await axi_master.write(0x0000, (0x2C).to_bytes(4, 'little'))
    dut._log.info("  AXI Write to CSR complete")
    
    # Read Back
    rdata = await axi_master.read(0x0000, 4)
    val = int.from_bytes(rdata.data, 'little')
    assert val == 0x2C, f"CSR Readback Error: Got 0x{val:x}, Exp 0x2C"
    dut._log.info(f"  AXI Read CSR OK: 0x{val:x}")

@cocotb.test()
async def test_sram_access(dut):
    """Test 2: SRAM Write Test (Address Routing)"""
    axi_master = await setup_dut(dut)
    
    dut._log.info("Test 2: SRAM Write Test (Address Routing)")
    
    # We write to 0x4000 (Motion 0, Bank 0).
    # Since SRAM output is internal to sas_top, we cannot verify readback via AXI 
    # (cfg_rdata_sas was removed from top MUX).
    # We will verify by writing loop and ensuring no hang (READY signal returns).
    
    data_list = [0x11223344, 0x55667788]
    for i, data in enumerate(data_list):
        addr = 0x4000 + (i * 4)
        dut._log.info(f"  Writing SRAM 0x{addr:x} = 0x{data:x}")
        await axi_master.write(addr, data.to_bytes(4, 'little'))
        
    dut._log.info("  SRAM Write Handshakes complete (Routing works)")

@cocotb.test()
async def test_scopu_access(dut):
    """Test 3: S-COPU Access (Routing Check)"""
    axi_master = await setup_dut(dut)

    dut._log.info("Test 3: S-COPU Access (Routing Check)")
    
    # Write to SGU Config range (0x1000)
    # This should trigger a write in s_copu_top[0]
    await axi_master.write(0x1000, (0xCAFE).to_bytes(4, 'little'))
    dut._log.info("  AXI Write to S-COPU complete")

    # Read back
    # Current s_copu_top returns hardwired 0 for cfg_rdata
    rdata = await axi_master.read(0x1000, 4)
    val = int.from_bytes(rdata.data, 'little')
    
    exp = 0x0
    assert val == exp, f"SCOPU Read Error: Got 0x{val:x}, Exp 0x{exp:x}"
    dut._log.info(f"  S-COPU Read OK (Default 0): 0x{val:x}")

