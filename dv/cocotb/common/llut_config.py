
import os
import re


def _clog2(value):
    if value <= 1:
        return 1
    return (value - 1).bit_length()


def _load_scopu_dims():
    max_spheres = 32
    max_links = 8
    llut_count_w = None
    llut_row_w = None
    pkg_path = os.path.abspath(
        os.path.join(os.path.dirname(__file__), "..", "..", "..", "rtl", "include", "scopu_pkg.sv")
    )

    try:
        with open(pkg_path, "r", encoding="utf-8") as f:
            text = f.read()

        sph_m = re.search(r"localparam\s+int\s+MAX_SPHERES\s*=\s*(\d+)\s*;", text)
        lnk_m = re.search(r"localparam\s+int\s+MAX_LINKS\s*=\s*(\d+)\s*;", text)
        cnt_m = re.search(r"localparam\s+int\s+LLUT_COUNT_W\s*=\s*\$clog2\(([^)]+)\)\s*;", text)
        row_m = re.search(r"localparam\s+int\s+LLUT_ROW_W\s*=", text)

        if sph_m:
            max_spheres = int(sph_m.group(1))
        if lnk_m:
            max_links = int(lnk_m.group(1))
        if cnt_m:
            expr = cnt_m.group(1).strip()
            if expr == "MAX_SPHERES":
                llut_count_w = _clog2(max(1, max_spheres))
            elif expr == "MAX_SPHERES/2":
                llut_count_w = _clog2(max(1, max_spheres // 2))
        if row_m:
            llut_row_w = _clog2(max(1, max_links))
    except OSError:
        pass

    return max_spheres, max_links, llut_count_w, llut_row_w


_MAX_SPHERES, _MAX_LINKS, _LLUT_COUNT_W_CFG, _LLUT_ROW_W_CFG = _load_scopu_dims()
_LLUT_COUNT_W = _LLUT_COUNT_W_CFG if _LLUT_COUNT_W_CFG is not None else _clog2(max(1, _MAX_SPHERES))
_LLUT_START_ROW_W = _LLUT_ROW_W_CFG if _LLUT_ROW_W_CFG is not None else _clog2(max(1, _MAX_LINKS))


def pack_llut_entry(count, start_row):
    """
    Packs count and start_row into LLUT entry.
    Format: {count[LLUT_COUNT_W-1:0], start_row[LLUT_START_ROW_W-1:0]}
    """
    count_mask = (1 << _LLUT_COUNT_W) - 1
    row_mask = (1 << _LLUT_START_ROW_W) - 1
    return ((count & count_mask) << _LLUT_START_ROW_W) | (start_row & row_mask)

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
