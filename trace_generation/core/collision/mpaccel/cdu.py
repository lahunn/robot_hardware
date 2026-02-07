import struct
from .hal import MPAccelHAL
from .defs import MPAccelDefs

class CDUManager:
    """
    Manages the Collision Detection Unit (CDU) environment memory.
    Handles Octree data packing and distribution to hardware cores.
    """
    def __init__(self, hal: MPAccelHAL):
        self.hal = hal

    def pack_node(self, child_status: list, child_base_idx: int) -> int:
        """
        Pack octree node data into a 32-bit integer.
        
        Ref: octree_node_t in scopu_pkg.sv
        Structure: [child_status(16 bits), padding(6 bits), child_base_idx(10 bits)]
        
        child_status: List of 8 status integers (2 bits each)
            00: Empty
            01: Mixed (Has children)
            10: Occupied (Leaf node)
        """
        if len(child_status) != 8:
            raise ValueError("Octree node must have exactly 8 child status entries.")

        # 1. Pack child status bitmap (16 bits)
        status_bitmap = 0
        for i, status in enumerate(child_status):
            status_bitmap |= (status & 0x03) << (i * 2)
        
        # 2. Assemble the 32-bit word
        # Note: child_base_idx is 10 bits for DEM_LARGE (1024 depth)
        node_word = 0
        node_word |= (status_bitmap & 0xFFFF) << 16
        node_word |= (child_base_idx & 0x03FF)
        
        return node_word

    async def load_octree(self, octree_data: list):
        """
        Load a complete octree into the CDU environment memory using AXI Burst.
        octree_data: List of dicts {'status': [8x ints], 'base_idx': int}
        """
        if len(octree_data) > 1024:
             raise ValueError("Octree size exceeds hardware DEM capacity (1024 nodes).")

        # 1. Convert all octree nodes to hardware binary format in one byte block
        packed_payload = b""
        for node in octree_data:
            word = self.pack_node(node['status'], node['base_idx'])
            packed_payload += struct.pack("<I", word)

        # 2. Single AXI Burst write to CDU configuration space
        # Hardware handles broadcasting to all CDU cores internally.
        await self.hal.write_block(MPAccelDefs.OFFSET_CDU, packed_payload)

    async def clear_environment(self):
        """Reset all environment memory to empty nodes."""
        # Write 0 to all 1024 slots
        empty_node = self.pack_node([0]*8, 0)
        packed_payload = struct.pack("<I", empty_node) * 1024
        await self.hal.write_block(MPAccelDefs.OFFSET_CDU, packed_payload)