import cocotb
from cocotb.triggers import RisingEdge, Timer
import os
import sys

# Add path for common utils
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../"))
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'common')))

from test_utils import setup_dut

# Addresses
ADDR_CSR_CTRL = 0x0000
ADDR_STATUS = 0x0004
ADDR_CYCLE_COUNT = 0x0010

@cocotb.test()
async def test_cycle_counter_logic(dut):
    """
    Test cycle counter start, stop, and clear functionality.
    """
    axi = await setup_dut(dut)
    
    dut._log.info("Testing initial state...")
    data = await axi.read(ADDR_CYCLE_COUNT, 4)
    val = int.from_bytes(data.data, "little")
    assert val == 0, f"Initial cycle count should be 0, got {val}"

    # 1. Start system and check if counter increments
    dut._log.info("Starting system...")
    # Bit 0 is start
    await axi.write(ADDR_CSR_CTRL, (1).to_bytes(4, "little"))
    
    # Wait some cycles
    for _ in range(10):
        await RisingEdge(dut.clk)
        
    data = await axi.read(ADDR_CYCLE_COUNT, 4)
    val = int.from_bytes(data.data, "little")
    dut._log.info(f"Counter after 10+ cycles: {val}")
    assert val >= 10, f"Counter should have incremented to at least 10, got {val}"

    # 2. Test manual clear via cnt_clear (Bit 29)
    dut._log.info("Testing cnt_clear (Bit 29)...")
    await axi.write(ADDR_CSR_CTRL, (1 << 29).to_bytes(4, "little"))
    await RisingEdge(dut.clk) # Wait one cycle for logic to propagate
    
    data = await axi.read(ADDR_CYCLE_COUNT, 4)
    val = int.from_bytes(data.data, "little")
    assert val == 0, f"Counter should be 0 after cnt_clear, got {val}"

    # 3. Start again and test soft_rst (Bit 31)
    dut._log.info("Starting system again...")
    await axi.write(ADDR_CSR_CTRL, (1).to_bytes(4, "little"))
    for _ in range(10):
        await RisingEdge(dut.clk)
    
    data = await axi.read(ADDR_CYCLE_COUNT, 4)
    val = int.from_bytes(data.data, "little")
    assert val >= 10, f"Counter should have incremented again, got {val}"

    dut._log.info("Testing soft_rst (Bit 31)...")
    await axi.write(ADDR_CSR_CTRL, (1 << 31).to_bytes(4, "little"))
    await RisingEdge(dut.clk)
    
    data = await axi.read(ADDR_CYCLE_COUNT, 4)
    val = int.from_bytes(data.data, "little")
    assert val == 0, f"Counter should be 0 after soft_rst, got {val}"

    dut._log.info("Cycle counter logic test passed!")
