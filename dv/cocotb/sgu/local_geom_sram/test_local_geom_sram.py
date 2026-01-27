import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import random
import sys
import os

# Add common directory to path
sys.path.append(
    os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "common"))
)
from utils import float_to_q2_14, q2_14_to_float

class LocalGeomSRAMTester:
    def __init__(self, dut):
        self.dut = dut
        self.dut.cfg_we_i.value = 0
        self.dut.cfg_addr_i.value = 0
        self.dut.cfg_wdata_i.value = 0
        self.dut.read_req_i.value = 0
        self.dut.link_id_i.value = 0
        self.dut.row_idx_i.value = 0

    async def reset(self):
        self.dut.rst_n.value = 0
        await Timer(20, units="ns")
        self.dut.rst_n.value = 1
        await RisingEdge(self.dut.clk)

    async def write_llut(self, link_id, start_row, count):
        """Write Link Look-Up Table entry"""
        addr = link_id * 4
        # llut_entry_t in scopu_pkg.sv is packed {count[5:0], start_row[3:0]}
        # count is MSB [9:4], start_row is LSB [3:0]
        data = ((count & 0x3F) << 4) | (start_row & 0xF)
        self.dut.cfg_we_i.value = 1
        self.dut.cfg_addr_i.value = addr
        self.dut.cfg_wdata_i.value = data
        await RisingEdge(self.dut.clk)
        self.dut.cfg_we_i.value = 0

    async def write_sram_row(self, row_idx, spheres):
        """Write a 256-bit row (4 spheres) to SRAM"""
        # spheres is a list of 4 dicts: {'x', 'y', 'z', 'r2'}
        # Each sphere is 64 bits: {r2[15:0], z[15:0], y[15:0], x[15:0]}

        base_addr = 0x500 + (row_idx * 32)

        for word_idx in range(8):
            addr = base_addr + (word_idx * 4)
            # Calculate which sphere and which half-sphere we are writing
            # word 0,1 -> sphere 0
            # word 2,3 -> sphere 1 ...
            sphere_idx = word_idx // 2
            s = spheres[sphere_idx]

            if word_idx % 2 == 0:
                # low 32 bits: {y[15:0], x[15:0]}
                data = (float_to_q2_14(s["y"]) << 16) | float_to_q2_14(s["x"])
            else:
                # high 32 bits: {r2[15:0], z[15:0]}
                data = (float_to_q2_14(s["r2"]) << 16) | float_to_q2_14(s["z"])

            self.dut.cfg_we_i.value = 1
            self.dut.cfg_addr_i.value = addr
            self.dut.cfg_wdata_i.value = data
            await RisingEdge(self.dut.clk)
            
        self.dut.cfg_we_i.value = 0

    async def read_link_row(self, link_id, row_idx):
        """Read a row of spheres for a specific link"""
        self.dut.read_req_i.value = 1
        self.dut.link_id_i.value = link_id
        self.dut.row_idx_i.value = row_idx
        await RisingEdge(self.dut.clk)
        self.dut.read_req_i.value = 0
        
        # Wait for SRAM output. 
        # Note: If a write just happened, sram_we stays high for 1 cycle, blocking the read addr.
        # We need:
        # Cycle 1 (above): sram_we=1 (Write occurs), Addr=WriteAddr
        # Cycle 2: sram_we=0, Addr=ReadAddr (SRAM samples ReadAddr)
        # Cycle 3: Data valid at output
        await RisingEdge(self.dut.clk)
        await RisingEdge(self.dut.clk) # Extra wait for SRAM latency/pipeline flush

        raw_data = int(self.dut.rdata_o.value)
        count = int(self.dut.count_o.value)
        
        # Debug print
        self.dut._log.info(f"Read Link {link_id} Row {row_idx}: RawData={hex(raw_data)} Count={count}")

        spheres = []
        for i in range(4):
            sphere_data = (raw_data >> (i * 64)) & 0xFFFFFFFFFFFFFFFF
            x = q2_14_to_float(sphere_data & 0xFFFF)
            y = q2_14_to_float((sphere_data >> 16) & 0xFFFF)
            z = q2_14_to_float((sphere_data >> 32) & 0xFFFF)
            r2 = q2_14_to_float((sphere_data >> 48) & 0xFFFF)
            spheres.append({"x": x, "y": y, "z": z, "r2": r2})

        return spheres, count


@cocotb.test()
async def test_local_geom_sram_basic(dut):
    """Basic Write/Read test for local_geom_sram"""

    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    tester = LocalGeomSRAMTester(dut)
    await tester.reset()

    # 1. Configure LLUT for Link 0: StartRow=0, Count=3
    await tester.write_llut(0, 0, 3)
    # Configure LLUT for Link 1: StartRow=1, Count=5
    await tester.write_llut(1, 1, 5)

    # 2. Write Data for Link 0 (Row 0)
    spheres_l0 = [
        {"x": 0.1, "y": 0.2, "z": 0.3, "r2": 0.01},
        {"x": 0.4, "y": 0.5, "z": 0.6, "r2": 0.02},
        {"x": 0.7, "y": 0.8, "z": 0.9, "r2": 0.03},
        {"x": 0.0, "y": 0.0, "z": 0.0, "r2": 0.00},  # Padding
    ]
    await tester.write_sram_row(0, spheres_l0)

    # 3. Write Data for Link 1 (Row 1 and 2)
    spheres_l1_r0 = [
        {"x": -0.1, "y": -0.2, "z": -0.3, "r2": 0.11},
        {"x": -0.4, "y": -0.5, "z": -0.6, "r2": 0.12},
        {"x": -0.7, "y": -0.8, "z": -0.9, "r2": 0.13},
        {"x": 1.1, "y": 1.2, "z": 1.3, "r2": 0.14},
    ]
    spheres_l1_r1 = [
        {"x": 1.4, "y": 1.5, "z": 1.6, "r2": 0.15},
        {"x": 0.0, "y": 0.0, "z": 0.0, "r2": 0.00},
        {"x": 0.0, "y": 0.0, "z": 0.0, "r2": 0.00},
        {"x": 0.0, "y": 0.0, "z": 0.0, "r2": 0.00},
    ]
    await tester.write_sram_row(1, spheres_l1_r0)
    await tester.write_sram_row(2, spheres_l1_r1)

    # 4. Read back and verify Link 0
    read_l0, count_l0 = await tester.read_link_row(0, 0)
    assert count_l0 == 3
    for i in range(3):
        for key in ["x", "y", "z", "r2"]:
            dut._log.info(f"Verifying Link 0 Sphere {i} {key}: Read {read_l0[i][key]}, Expected {spheres_l0[i][key]}")
            assert abs(read_l0[i][key] - spheres_l0[i][key]) < 0.001

    # 5. Read back and verify Link 1
    read_l1_r0, count_l1 = await tester.read_link_row(1, 0)
    assert count_l1 == 5
    for i in range(4):
        for key in ["x", "y", "z", "r2"]:
            assert abs(read_l1_r0[i][key] - spheres_l1_r0[i][key]) < 0.001

    read_l1_r1, _ = await tester.read_link_row(1, 1)
    for key in ["x", "y", "z", "r2"]:
        assert abs(read_l1_r1[0][key] - spheres_l1_r1[0][key]) < 0.001

    dut._log.info("Local Geom SRAM Test Passed!")
