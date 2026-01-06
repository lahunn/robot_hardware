import cocotb
from cocotb.triggers import Timer
import random

def pack_sphere(cx, cy, cz, r2, sphere_idx, link_id, valid):
    # SystemVerilog Packed Struct Layout (First member is MSB):
    # typedef struct packed {
    #     fp16_q214_t              cx;
    #     fp16_q214_t              cy;
    #     fp16_q214_t              cz;
    #     fp16_q214_t              radius_sq;
    #     logic [SPHERE_IDX_W-1:0] sphere_idx;
    #     logic [LINK_IDX_W-1:0]   link_id;
    #     logic                    valid;
    # } sphere_geo_t;
    #
    # Total bits: 16*4 + 6 + 4 + 1 = 64 + 11 = 75 bits.
    # 
    # Bit Mapping:
    # cx:        [74:59]
    # cy:        [58:43]
    # cz:        [42:27]
    # radius_sq: [26:11]
    # sphere_idx:[10:5]
    # link_id:   [4:1]
    # valid:     [0]

    def to_q2_14(val):
        val = int(val)
        return val & 0xFFFF

    packed_val = 0
    packed_val |= to_q2_14(cx) << 59
    packed_val |= to_q2_14(cy) << 43
    packed_val |= to_q2_14(cz) << 27
    packed_val |= to_q2_14(r2) << 11
    packed_val |= (sphere_idx & 0x3F) << 5
    packed_val |= (link_id & 0xF) << 1
    packed_val |= (1 if valid else 0) << 0
    
    return packed_val

def model_hasher(cx, cy, cz):
    # Model behavior from Spec 5.2.2 and spatial_hasher.sv
    
    # Input is Q2.14, so we extract bits [15:12]
    # Note: cx, cy, cz inputs here are raw 16-bit integers
    
    idx_x = (cx >> 12) & 0xF
    idx_y = (cy >> 12) & 0xF
    idx_z = (cz >> 12) & 0xF
    
    # Bank ID = {idx_x[0], idx_y[0], idx_z[0]}
    bank_id = ((idx_x & 1) << 2) | ((idx_y & 1) << 1) | (idx_z & 1)
    
    # Row Addr = {idx_x[3:1], idx_y[3:1], idx_z[3:1]}
    row_addr = (((idx_x >> 1) & 0x7) << 6) | (((idx_y >> 1) & 0x7) << 3) | ((idx_z >> 1) & 0x7)
    
    return bank_id, row_addr

@cocotb.test()
async def test_spatial_hasher_random(dut):
    """Test Spatial Hasher with random inputs"""
    
    num_tests = 1000
    
    for i in range(num_tests):
        # Generate random Q2.14 inputs (0 to 65535 representing full range)
        cx = random.randint(0, 0xFFFF)
        cy = random.randint(0, 0xFFFF)
        cz = random.randint(0, 0xFFFF)
        r2 = random.randint(0, 0xFFFF)
        sphere_idx = random.randint(0, 63)
        link_id = random.randint(0, 15)
        valid = 1
        
        packed_input = pack_sphere(cx, cy, cz, r2, sphere_idx, link_id, valid)
        
        dut.sphere_i.value = packed_input
        
        await Timer(1, units='ns')
        
        # Calculate expected values
        expected_bank, expected_row = model_hasher(cx, cy, cz)
        
        # Check output
        try:
            dut_bank = int(dut.bank_id_o.value)
            dut_row = int(dut.row_addr_o.value)
        except ValueError:
             assert False, f"DUT output contains X or Z: bank={dut.bank_id_o.value}, row={dut.row_addr_o.value}"

        assert dut_bank == expected_bank, \
            f"Bank ID Mismatch! Input:({cx:04x},{cy:04x},{cz:04x}) Exp:{expected_bank:03b} Got:{dut_bank:03b}"
            
        assert dut_row == expected_row, \
            f"Row Addr Mismatch! Input:({cx:04x},{cy:04x},{cz:04x}) Exp:{expected_row:09b} Got:{dut_row:09b}"

    dut._log.info(f"Passed {num_tests} random vectors")

@cocotb.test()
async def test_spatial_hasher_boundary(dut):
    """Test Spatial Hasher with boundary conditions"""
    
    test_vectors = [
        (0,0,0),
        (0xFFFF, 0xFFFF, 0xFFFF), # -epsilon
        (0x1000, 0x2000, 0x3000), # idx=1, 2, 3
        (0x8000, 0, 0),           # Negative max
    ]
    
    for (cx, cy, cz) in test_vectors:
        packed_input = pack_sphere(cx, cy, cz, 0, 0, 0, 1)
        dut.sphere_i.value = packed_input
        await Timer(1, units='ns')
        
        expected_bank, expected_row = model_hasher(cx, cy, cz)
        
        assert int(dut.bank_id_o.value) == expected_bank, \
            f"Bank ID Mismatch Boundary! Input:({cx:04x},{cy:04x},{cz:04x}) Exp:{expected_bank:03b} Got:{int(dut.bank_id_o.value):03b}"
        assert int(dut.row_addr_o.value) == expected_row, \
             f"Row Addr Mismatch Boundary! Input:({cx:04x},{cy:04x},{cz:04x}) Exp:{expected_row:09b} Got:{int(dut.row_addr_o.value):09b}"
        
    dut._log.info(f"Passed boundary tests")