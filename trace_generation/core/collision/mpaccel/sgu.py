import struct
import numpy as np
from .hal import MPAccelHAL
from .primitives import MPAccelMath
from .defs import MPAccelDefs

class SGUManager:
    """
    Manages the Sphere Generation Unit (SGU) configuration.
    Optimized for AXI Full / Burst model with aggregated configuration loading.
    """
    def __init__(self, hal: MPAccelHAL):
        self.hal = hal

    def pack_link_param(self, rot_id: int, tx: float, ty: float, tz: float, 
                        active: bool, is_last: bool, axis_type: int, joint_idx: int, invert_axis: bool) -> bytes:
        """
        Pack link_param_t into an 8-byte (64-bit) binary block.
        Ref: scopu_pkg.sv
        """
        tx_fixed = int(MPAccelMath.float_to_q214(tx))
        ty_fixed = int(MPAccelMath.float_to_q214(ty))
        tz_fixed = int(MPAccelMath.float_to_q214(tz))

        val64 = 0
        val64 |= (rot_id & 0x1F) << 57
        val64 |= (tx_fixed & 0xFFFF) << 41
        val64 |= (ty_fixed & 0xFFFF) << 25
        val64 |= (tz_fixed & 0xFFFF) << 9
        val64 |= (1 if active else 0) << 8
        val64 |= (1 if is_last else 0) << 7
        val64 |= (axis_type & 0x03) << 5
        val64 |= (joint_idx & 0x0F) << 1
        val64 |= (1 if invert_axis else 0) << 0
        
        return struct.pack("<Q", val64)

    async def write_sphere_batch(self, row_addr: int, spheres: list):
        """
        Write a batch of 4 spheres into the SGU Geometry SRAM using AXI Burst.
        """
        if len(spheres) > 4:
            raise ValueError("A single SRAM row can only hold 4 spheres.")

        base_addr = MPAccelDefs.SGU_REG_OFFSET_GEOM + (row_addr * 32)
        packed_data = b""

        for i in range(4):
            if i < len(spheres):
                s = spheres[i]
                cx, cy, cz, r2 = [int(v) for v in MPAccelMath.float_to_q214(s)]
                packed_data += struct.pack("<HHHH", cx, cy, cz, r2)
            else:
                packed_data += struct.pack("<HHHH", 0, 0, 0, 0)

        await self.hal.write_block(base_addr, packed_data)

    async def load_robot_model(self, model_data: dict):
        """
        High-performance robot model loader. 
        Aggregates parameters to use AXI Full Burst for LLUT and URDF regions.
        """
        num_links = len(model_data['links'])
        if num_links > MPAccelDefs.MAX_LINKS:
            raise ValueError(f"Too many links: {num_links}")

        # 1. Prepare aggregated LLUT and URDF data
        llut_payload = bytearray(MPAccelDefs.MAX_LINKS * 4) # 16 * 4 bytes
        urdf_payload = bytearray(MPAccelDefs.MAX_LINKS * 8) # 16 * 8 bytes
        
        current_sram_row = 0
        sphere_write_tasks = []

        for i, link in enumerate(model_data['links']):
            is_last = (i == num_links - 1)
            
            # URDF Packing
            t = link.get('t', [0, 0, 0])
            link_bin = self.pack_link_param(
                rot_id=link.get('rot_id', 0),
                tx=t[0], ty=t[1], tz=t[2],
                active=link.get('active', True),
                is_last=is_last,
                axis_type=link.get('axis_type', 3),
                joint_idx=link.get('joint_idx', 0),
                invert_axis=link.get('invert_axis', False)
            )
            urdf_payload[i*8 : (i+1)*8] = link_bin

            # LLUT Packing: [9:4] count, [3:0] start_row
            spheres = link.get('spheres', [])
            count = len(spheres)
            llut_entry = ((count & 0x3F) << 4) | (current_sram_row & 0x0F)
            llut_payload[i*4 : (i+1)*4] = struct.pack("<I", llut_entry)

            # Sphere Geometry setup (to be written in sequence)
            for j in range(0, count, 4):
                batch = spheres[j : j + 4]
                sphere_write_tasks.append((current_sram_row + (j // 4), batch))
            
            current_sram_row += (count + 3) // 4

        # 2. Burst Write LLUT and URDF
        await self.hal.write_block(MPAccelDefs.SGU_REG_OFFSET_LLUT, bytes(llut_payload))
        await self.hal.write_block(MPAccelDefs.SGU_REG_OFFSET_URDF, bytes(urdf_payload))

        # 3. Sequential Burst Write for all sphere rows
        for row_addr, batch in sphere_write_tasks:
            await self.write_sphere_batch(row_addr, batch)