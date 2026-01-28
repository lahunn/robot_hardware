
async def configure_dem(bus, base_addr, octree_data):
    """
    Configures the Distributed Environment Memory (DEM) via a bus driver.

    Args:
        bus: A bus driver object with a .write(addr, data) async method.
             Supports both AxiLiteMaster (needs bytes) and GenericBusDriver (needs int).
        base_addr (int): The base address of the DEM in the memory map.
        octree_data (list): List of data words to write. Can be int or hex strings.
    """
    is_axi = hasattr(bus, "write") and hasattr(bus, "read")  # Heuristic

    for i, val in enumerate(octree_data):
        int_val = val
        if isinstance(val, str):
            int_val = int(val, 16)

        addr = base_addr + i * 4

        # Check if bus expects bytes (cocotbext-axi) or int (GenericBusDriver)
        try:
            # Try passing bytes (standard AXI)
            await bus.write(addr, int_val.to_bytes(4, "little"))
        except TypeError:
            # Fallback to int (GenericBusDriver)
            await bus.write(addr, int_val)


def generate_octree_data(obstacles):
    """
    Wrapper to call the project's octree generation script.
    Ensure 'scripts' is in sys.path.
    """
    try:
        from gen_scopu_octree import generate_octree

        return generate_octree(obstacles)
    except ImportError:
        # Fallback or re-raise
        raise ImportError(
            "Could not import generate_octree. Ensure 'scripts' directory is in PYTHONPATH."
        )


def load_hex_file(filepath):
    """
    Reads a hex file containing one hex string per line and returns a list of integers.
    """
    import os
    if not os.path.exists(filepath):
        raise FileNotFoundError(f"Hex file not found: {filepath}")
    
    data = []
    with open(filepath, "r") as f:
        for line in f:
            stripped = line.strip()
            if stripped:
                data.append(int(stripped, 16))
    return data


async def configure_dem_via_port(dut, clk, data_list):
    """
    Configures DEM by driving DUT configuration ports directly.
    Assumes dut has cfg_we_i, cfg_addr_i, and cfg_data_i ports.
    """
    from cocotb.triggers import RisingEdge
    
    dut.cfg_we_i.value = 0
    await RisingEdge(clk)
    
    for i, val in enumerate(data_list):
        dut.cfg_we_i.value = 1
        dut.cfg_addr_i.value = i
        dut.cfg_data_i.value = val
        await RisingEdge(clk)
        
    dut.cfg_we_i.value = 0
    await RisingEdge(clk)
