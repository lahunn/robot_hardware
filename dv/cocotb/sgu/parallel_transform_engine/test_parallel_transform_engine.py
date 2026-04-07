import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
import random
import sys
import os
import numpy as np

# Add common directory to path
sys.path.append(
    os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "common"))
)
from utils import float_to_q2_14, q2_14_to_float


class PTEngineTester:
    def __init__(self, dut):
        self.dut = dut
        self.pose_w = len(dut.pose_i)
        # pose_t width = 12*16 (R+T) + LINK_IDX_W + 4 padding
        self.link_idx_w = self.pose_w - 196

        self.spheres_w = len(dut.spheres_o)
        self.lane_w = self.spheres_w // 4
        # sphere_geo_t width per lane = 2 padding + 4*16 + SPHERE_IDX_W + LINK_IDX_W + 1
        self.sphere_idx_w = self.lane_w - 67 - self.link_idx_w
        self.low_ctrl_w = 1 + self.link_idx_w + self.sphere_idx_w

        self.dut.valid_i.value = 0
        self.dut.ready_i.value = 1
        self.dut.pose_i.value = 0
        self.dut.local_spheres_i.value = 0
        self.dut.valid_mask_i.value = 0
        self.dut.base_sphere_idx_i.value = 0
        self.dut.soft_rst_n_i.value = 1

    async def reset(self):
        self.dut.rst_n.value = 0
        await Timer(20, units="ns")
        self.dut.rst_n.value = 1
        await RisingEdge(self.dut.clk)

    def pack_pose(self, R, t, link_id):
        # pose_t: {r00..r22, tx, ty, tz, link_id, padding}
        p = 0
        # R is 3x3
        for i in range(3):
            for j in range(3):
                p = (p << 16) | float_to_q2_14(R[i][j])
        # t is 3
        for i in range(3):
            p = (p << 16) | float_to_q2_14(t[i])
        p = (p << self.link_idx_w) | (link_id & ((1 << self.link_idx_w) - 1))
        p = (p << 4) | 0  # padding
        return p

    def pack_local_spheres(self, spheres):
        # local_spheres_i: [Lane 3] ... [Lane 0]
        # Each lane (local_pkg_t): {r2, cz, cy, cx}
        val = 0
        for i in reversed(range(4)):
            s = spheres[i]
            lane = 0
            lane = (lane << 16) | float_to_q2_14(s["r2"])
            lane = (lane << 16) | float_to_q2_14(s["z"])
            lane = (lane << 16) | float_to_q2_14(s["y"])
            lane = (lane << 16) | float_to_q2_14(s["x"])
            val = (val << 64) | lane
        return val

    def unpack_sphere_geo(self, val):
        # sphere_geo_t: {cx, cy, cz, r2, sphere_idx, link_id, valid}
        res = {}
        res["valid"] = val & 0x1
        link_lsb = 1
        sphere_lsb = link_lsb + self.link_idx_w
        r2_lsb = sphere_lsb + self.sphere_idx_w
        cz_lsb = r2_lsb + 16
        cy_lsb = cz_lsb + 16
        cx_lsb = cy_lsb + 16

        res["link_id"] = (val >> link_lsb) & ((1 << self.link_idx_w) - 1)
        res["sphere_idx"] = (val >> sphere_lsb) & ((1 << self.sphere_idx_w) - 1)
        res["r2"] = q2_14_to_float((val >> r2_lsb) & 0xFFFF)
        res["cz"] = q2_14_to_float((val >> cz_lsb) & 0xFFFF)
        res["cy"] = q2_14_to_float((val >> cy_lsb) & 0xFFFF)
        res["cx"] = q2_14_to_float((val >> cx_lsb) & 0xFFFF)
        return res


@cocotb.test()
async def test_pt_engine_random(dut):
    """Randomized test for Parallel Transform Engine"""

    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    tester = PTEngineTester(dut)
    await tester.reset()

    # Track expected results with latency of 4
    results_queue = []

    num_batches = 20
    for b in range(num_batches + 4):
        if b < num_batches:
            # 1. Generate Random Inputs
            R = np.random.uniform(-1, 1, (3, 3))
            # Normalize R to be semi-realistic rotation or just random data
            # For testing math, random is fine as long as within Q2.14 range
            t = np.random.uniform(-1, 1, 3)
            link_id = random.randint(0, (1 << tester.link_idx_w) - 1)

            spheres = []
            for i in range(4):
                spheres.append(
                    {
                        "x": random.uniform(-0.5, 0.5),
                        "y": random.uniform(-0.5, 0.5),
                        "z": random.uniform(-0.5, 0.5),
                        "r2": random.uniform(0, 0.1),
                    }
                )

            mask = random.randint(1, 15)
            base_idx = random.randint(0, (1 << tester.sphere_idx_w) - 4)

            # 2. Drive Inputs
            tester.dut.pose_i.value = tester.pack_pose(R, t, link_id)
            tester.dut.local_spheres_i.value = tester.pack_local_spheres(spheres)
            tester.dut.valid_mask_i.value = mask
            tester.dut.base_sphere_idx_i.value = base_idx
            tester.dut.valid_i.value = 1

            # 3. Calculate Expected
            expected_batch = []
            for i in range(4):
                if (mask >> i) & 1:
                    p_local = np.array(
                        [spheres[i]["x"], spheres[i]["y"], spheres[i]["z"]]
                    )
                    p_world = R @ p_local + t
                    expected_batch.append(
                        {
                            "cx": p_world[0],
                            "cy": p_world[1],
                            "cz": p_world[2],
                            "r2": spheres[i]["r2"],
                            "sphere_idx": base_idx + i,
                            "link_id": link_id,
                            "valid": 1,
                        }
                    )
                else:
                    expected_batch.append({"valid": 0})
            results_queue.append(expected_batch)
        else:
            tester.dut.valid_i.value = 0

        await RisingEdge(dut.clk)

        # 4. Check Outputs (Latency 4)
        # Cycle 0: Input In
        # Cycle 1: S1 registers (Input Reg)
        # Cycle 2: S2 registers (Mul)
        # Cycle 3: S3 registers (Sum)
        # Cycle 4: Output Out
        if b >= 4:
            exp = results_queue.pop(0)
            assert dut.valid_o.value == 1

            raw_out = int(dut.spheres_o.value)
            for i in range(4):
                lane_val = (raw_out >> (i * tester.lane_w)) & ((1 << tester.lane_w) - 1)
                actual = tester.unpack_sphere_geo(lane_val)

                if exp[i]["valid"]:
                    assert actual["valid"] == 1
                    assert actual["link_id"] == exp[i]["link_id"]
                    assert actual["sphere_idx"] == exp[i]["sphere_idx"]
                    # Tolerance: 2^-14 ~= 6e-5. Use larger due to intermediate rounding.
                    tol = 0.005
                    assert abs(actual["cx"] - exp[i]["cx"]) < tol, (
                        f"Batch {b - 4} Lane {i} CX error: {actual['cx']} vs {exp[i]['cx']}"
                    )
                    assert abs(actual["cy"] - exp[i]["cy"]) < tol, (
                        f"Batch {b - 4} Lane {i} CY error: {actual['cy']} vs {exp[i]['cy']}"
                    )
                    assert abs(actual["cz"] - exp[i]["cz"]) < tol, (
                        f"Batch {b - 4} Lane {i} CZ error: {actual['cz']} vs {exp[i]['cz']}"
                    )
                    assert abs(actual["r2"] - exp[i]["r2"]) < tol
                else:
                    assert actual["valid"] == 0

    dut._log.info("Parallel Transform Engine Test Passed!")
