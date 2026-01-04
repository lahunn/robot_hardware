import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer

class PredictorDriver:
    def __init__(self, dut):
        self.dut = dut
        self.dut.cfg_we_i.value = 0
        self.dut.cfg_addr_i.value = 0
        self.dut.cfg_wdata_i.value = 0
        self.dut.sgu_valid_i.value = 0
        self.dut.sgu_data_i.value = 0
        self.dut.task_ready_i.value = 0

    async def reset(self):
        self.dut.rst_n.value = 0
        await RisingEdge(self.dut.clk)
        await RisingEdge(self.dut.clk)
        self.dut.rst_n.value = 1
        await RisingEdge(self.dut.clk)

    async def write_cht(self, addr, data):
        await RisingEdge(self.dut.clk)
        self.dut.cfg_we_i.value = 1
        self.dut.cfg_addr_i.value = addr * 4 # Byte address
        self.dut.cfg_wdata_i.value = data
        await RisingEdge(self.dut.clk)
        self.dut.cfg_we_i.value = 0

    async def send_spheres(self, spheres):
        # spheres is a list of 4 sphere objects or packed integers
        # For simplicity, assume packed integer for now
        await RisingEdge(self.dut.clk)
        self.dut.sgu_valid_i.value = 1
        self.dut.sgu_data_i.value = spheres
        
        # Wait for ready
        while True:
            await RisingEdge(self.dut.clk)
            if self.dut.sgu_ready_o.value:
                break
        
        self.dut.sgu_valid_i.value = 0

@cocotb.test()
async def test_predictor_basic(dut):
    """Test basic predictor flow: Config CHT -> Input Sphere -> Output Task"""
    
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    driver = PredictorDriver(dut)
    await driver.reset()
    
    dut._log.info("Step 1: Configure CHT")
    # Write to CHT at index 0x10 (arbitrary)
    # Hash function is (x^y^z) & mask.
    # Let's pick coordinates that hash to 0x10.
    # 0x10 = 16.
    # x[15:4] = 16 => x = 16 << 4 = 256.
    # y=0, z=0.
    
    target_hash = 0x10
    cht_data = 0xDEADBEEF
    await driver.write_cht(target_hash, cht_data)
    
    dut._log.info("Step 2: Send Sphere")
    # Construct sphere that hashes to 0x10
    # cx = 256 (0x0100), cy=0, cz=0.
    # valid=1.
    # sphere_geo_t:
    # cx, cy, cz, r2, idx, link, valid
    # 16, 16, 16, 16, 6, 4, 1
    
    # cx = 0x0100
    sphere_val = (1 << 0) # Valid bit at LSB? No, let's check struct.
    # typedef struct packed {
    #     fp16_q214_t              cx;
    #     fp16_q214_t              cy;
    #     fp16_q214_t              cz;
    #     fp16_q214_t              radius_sq;
    #     logic [SPHERE_IDX_W-1:0] sphere_idx;
    #     logic [LINK_IDX_W-1:0]   link_id;
    #     logic                    valid;
    # } sphere_geo_t;
    
    # Packed: cx is MSB?
    # SystemVerilog packed struct: First field is MSB.
    # So cx is at top.
    # Total bits: 16*4 + 6 + 4 + 1 = 64 + 11 = 75 bits.
    
    # cx = 0x0100 (256)
    # cy = 0
    # cz = 0
    # r2 = 0
    # idx = 0
    # link = 0
    # valid = 1
    
    # Layout:
    # [74:59] cx
    # [58:43] cy
    # [42:27] cz
    # [26:11] r2
    # [10:5]  idx
    # [4:1]   link
    # [0]     valid
    
    cx = 0x0100
    sphere_int = (cx << 59) | 1 # Valid=1
    
    # We need to send 4 spheres. Put this in lane 0.
    # sgu_data_i is [3:0][74:0]
    # Packed: Lane 3 (MSB) ... Lane 0 (LSB)
    
    spheres_packed = sphere_int # Lane 0
    
    await driver.send_spheres(spheres_packed)
    
    dut._log.info("Step 3: Wait for Task Output")
    
    # Predictor pipeline latency:
    # 1. Input Buffer (1 cycle)
    # 2. Serializer (Lane 0 processed first)
    # 3. Hasher (Comb) -> CHT Read Req
    # 4. CHT Read (1 cycle) -> Pipeline Stage 1
    # 5. Prediction Logic (Comb) -> Output
    
    # So expect output a few cycles after send.
    
    for _ in range(10):
        await RisingEdge(dut.clk)
        if dut.task_valid_o.value:
            dut._log.info("Task Received!")
            # Check data
            # task_data_o should have padding = cht_data[4:0] = 0x0F (from DEADBEEF -> F)
            # 0xDEADBEEF & 0x1F = 0x0F = 15.
            
            # cdu_task_t:
            # valid, link, sphere, cx, cy, cz, r2, padding
            # padding is LSB [4:0]
            
            task_val = dut.task_data_o.value.integer
            padding = task_val & 0x1F
            assert padding == (cht_data & 0x1F), f"Padding mismatch: {hex(padding)}"
            return

    assert False, "Timeout waiting for task"
