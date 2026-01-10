import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge, Timer
import random

class PredictorDriver:
    def __init__(self, dut):
        self.dut = dut
        self.dut.update_we_i.value = 0
        self.dut.sgu_valid_i.value = 0
        self.dut.q_coll_full_i.value = 0
        self.dut.q_noncoll_full_i.value = 0
        self.dut.cfg_shift_i.value = 1 # S=1 -> ratio 0.5

    async def reset(self):
        self.dut.rst_n.value = 0
        await RisingEdge(self.dut.clk)
        await RisingEdge(self.dut.clk)
        self.dut.rst_n.value = 1
        await RisingEdge(self.dut.clk)

    async def update_cht(self, bank, addr, data):
        self.dut.update_we_i.value = 1
        self.dut.update_bank_i.value = bank
        self.dut.update_addr_i.value = addr
        self.dut.update_wdata_i.value = data
        await RisingEdge(self.dut.clk)
        self.dut.update_we_i.value = 0

def pack_sphere(cx, cy, cz, r2, sid, lid, valid):
    # sphere_geo_t: {cx, cy, cz, r2, sid, lid, valid}
    # Bits: 16+16+16+16+6+4+1 = 75 bits
    res = 0
    res |= (int(cx) & 0xFFFF) << 59
    res |= (int(cy) & 0xFFFF) << 43
    res |= (int(cz) & 0xFFFF) << 27
    res |= (int(r2) & 0xFFFF) << 11
    res |= (sid & 0x3F) << 5
    res |= (lid & 0xF) << 1
    res |= (valid & 0x1)
    return res

@cocotb.test()
async def test_predictor_basic(dut):
    """Test basic predictor flow: Update CHT -> Input Sphere -> Output Task."""
    clock = Clock(dut.clk, 1, units="ns")
    cocotb.start_soon(clock.start())
    
    driver = PredictorDriver(dut)
    await driver.reset()

    # 1. Setup CHT: Mark a cell as high collision
    # Let's use cell (0,0,0) -> Index 0, Bank 0
    # Data format: 8-bit (e.g. 0xFF = 255 coll, 0 non-coll)
    await driver.update_cht(0, 0, 0xFF)
    
    # 2. Input a sphere that hashes to (0,0,0)
    # COORD hash: idx = {cx[15:12], cy[15:12], cz[15:12]}
    # If cx=0, cy=0, cz=0, index is 0.
    sphere_coll = pack_sphere(0, 0, 0, 100, 1, 0, 1)
    
    # Fill all 4 lanes
    dut.sgu_data_i.value = (sphere_coll << 225) | (sphere_coll << 150) | (sphere_coll << 75) | sphere_coll
    dut.sgu_valid_i.value = 1
    
    await RisingEdge(dut.clk)
    while not dut.sgu_ready_o.value:
        await RisingEdge(dut.clk)
    dut.sgu_valid_i.value = 0

    # 3. Monitor Output
    # Should see tasks in q_coll_wdata_o because CHT score is high
    timeout = 100
    found_coll = False
    for i in range(timeout):
        await RisingEdge(dut.clk)
        if dut.q_coll_we_o.value:
            found_coll = True
            dut._log.info(f"Detected collision task at T={cocotb.utils.get_sim_time('ns')}ns")
            break
            
    assert found_coll, "Should have predicted a collision for the high-score cell"
    dut._log.info("Predictor basic test passed!")