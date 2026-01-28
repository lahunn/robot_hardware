
def pack_llut_entry(count, start_row):
    """
    Packs count and start_row into a 10-bit LLUT entry.
    Format: {count[5:0], start_row[3:0]}
    """
    return ((count & 0x3F) << 4) | (start_row & 0xF)

async def configure_llut_entry(bus, base_addr, link_id, count, start_row):
    """
    Configures an LLUT entry via AXI bus.
    Address: base_addr + link_id * 4
    """
    addr = base_addr + link_id * 4
    val = pack_llut_entry(count, start_row)
    
    try:
        await bus.write(addr, val.to_bytes(4, "little"))
    except TypeError:
        await bus.write(addr, val)

async def configure_llut_entry_via_port(dut, clk, link_id, count, start_row):
    """
    Configures an LLUT entry via DUT configuration ports.
    Address: link_id * 4
    """
    from cocotb.triggers import RisingEdge
    
    addr = link_id * 4
    val = pack_llut_entry(count, start_row)
    
    dut.cfg_we_i.value = 1
    dut.cfg_addr_i.value = addr
    dut.cfg_wdata_i.value = val
    await RisingEdge(clk)
    dut.cfg_we_i.value = 0
