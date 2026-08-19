# i/o, Pad_name, bits, Core_port_name, Chip_port_name/Pad_pin_name
# for multi-bit pad, using pad_name_i, core_port[i], chip_port[i]/pad_pin[i]

pad_info = [
    (1, "clk"),
    (1, "rst_n"),
    (1, "stall_1"),
    (1, "stall_2"),

    (4,  "arid_w_inf_inst_1"), 
    (32, "araddr_w_inf_inst_1"),
    (7,  "arlen_w_inf_inst_1"),
    (3,  "arsize_w_inf_inst_1"), 
    (2,  "arburst_w_inf_inst_1"), 
    (1,  "arvalid_w_inf_inst_1"),
    (1,  "arready_w_inf_inst_1"),

    (4,  "rid_w_inf_inst_1"), 
    (16, "rdata_w_inf_inst_1"),
    (2,  "rresp_w_inf_inst_1"), 
    (1,  "rlast_w_inf_inst_1"),
    (1,  "rvalid_w_inf_inst_1"),
    (1,  "rready_w_inf_inst_1"),

    (4,  "arid_w_inf_inst_2"), 
    (32, "araddr_w_inf_inst_2"),
    (7,  "arlen_w_inf_inst_2"),
    (3,  "arsize_w_inf_inst_2"), 
    (2,  "arburst_w_inf_inst_2"), 
    (1,  "arvalid_w_inf_inst_2"),
    (1,  "arready_w_inf_inst_2"),

    (4,  "rid_w_inf_inst_2"), 
    (16, "rdata_w_inf_inst_2"),
    (2,  "rresp_w_inf_inst_2"), 
    (1,  "rlast_w_inf_inst_2"),
    (1,  "rvalid_w_inf_inst_2"),
    (1,  "rready_w_inf_inst_2"),

    (4,  "awid_w_inf_data"), 
    (32, "awaddr_w_inf_data"),
    (3,  "awsize_w_inf_data"), 
    (2,  "awburst_w_inf_data"), 
    (7,  "awlen_w_inf_data"),
    (1,  "awvalid_w_inf_data"),
    (1,  "awready_w_inf_data"),

    (16, "wdata_w_inf_data"),
    (1,  "wlast_w_inf_data"),
    (1,  "wvalid_w_inf_data"),
    (1,  "wready_w_inf_data"),

    (4,  "bid_w_inf_data"), 
    (2,  "bresp_w_inf_data"), 
    (1,  "bvalid_w_inf_data"),
    (1,  "bready_w_inf_data"),

    (4,  "arid_w_inf_data"), 
    (32, "araddr_w_inf_data"),
    (7,  "arlen_w_inf_data"),
    (3,  "arsize_w_inf_data"), 
    (2,  "arburst_w_inf_data"), 
    (1,  "arvalid_w_inf_data"),
    (1,  "arready_w_inf_data"),

    (4,  "rid_w_inf_data"), 
    (16, "rdata_w_inf_data"),
    (2,  "rresp_w_inf_data"), 
    (1,  "rlast_w_inf_data"),
    (1,  "rvalid_w_inf_data"),
    (1,  "rready_w_inf_data"),
]

# TOP/BOTTOM 77, 76
# 75 + 75 + (77 + 75) + 4

top = [
    ("awid_w_inf_data"), 
    ("awaddr_w_inf_data"),
    ("awsize_w_inf_data"), 
    ("awburst_w_inf_data"), 
    ("awlen_w_inf_data"),
    ("awvalid_w_inf_data"),
    ("awready_w_inf_data"),
    ("wdata_w_inf_data"),
    ("wlast_w_inf_data"),
    ("wvalid_w_inf_data"),
    ("wready_w_inf_data"),
    ("bid_w_inf_data"), 
    ("bresp_w_inf_data"), 
    ("bvalid_w_inf_data"),
    ("bready_w_inf_data"),    
]

right = [
    ("arid_w_inf_inst_2"), 
    ("araddr_w_inf_inst_2"),
    ("rst_n"),
    ("arlen_w_inf_inst_2"),
    ("arsize_w_inf_inst_2"), 
    ("arburst_w_inf_inst_2"), 
    ("arvalid_w_inf_inst_2"),
    ("arready_w_inf_inst_2"),
    ("rid_w_inf_inst_2"), 
    ("rdata_w_inf_inst_2"),
    ("rresp_w_inf_inst_2"), 
    ("rlast_w_inf_inst_2"),
    ("rvalid_w_inf_inst_2"),
    ("rready_w_inf_inst_2"),
]

left = [
    ("arid_w_inf_data"), 
    ("araddr_w_inf_data"),
    ("clk"),
    ("arlen_w_inf_data"),
    ("arsize_w_inf_data"), 
    ("arburst_w_inf_data"), 
    ("arvalid_w_inf_data"),
    ("arready_w_inf_data"),
    ("rid_w_inf_data"), 
    ("rdata_w_inf_data"),
    ("rresp_w_inf_data"), 
    ("rlast_w_inf_data"),
    ("rvalid_w_inf_data"),
    ("rready_w_inf_data"),
]

bot = [
    ("arid_w_inf_inst_1"), 
    ("araddr_w_inf_inst_1"),
    ("stall_1"),
    ("stall_2"),
    ("arlen_w_inf_inst_1"),
    ("arsize_w_inf_inst_1"), 
    ("arburst_w_inf_inst_1"), 
    ("arvalid_w_inf_inst_1"),
    ("arready_w_inf_inst_1"),
    ("rid_w_inf_inst_1"), 
    ("rdata_w_inf_inst_1"),
    ("rresp_w_inf_inst_1"), 
    ("rlast_w_inf_inst_1"),
    ("rvalid_w_inf_inst_1"),
    ("rready_w_inf_inst_1"),
]

# ----------------------------------------------------------------------
# Human string sorting
# ----------------------------------------------------------------------
import re

def atoi(text):
    return int(text) if text.isdigit() else text

def natural_keys(text):
    return [ atoi(c) for c in re.split(r'(\d+)', text) ]

# ----------------------------------------------------------------------
# Pad helpers
# ----------------------------------------------------------------------

PAD_INFO_BY_CORE = {signal: ("I", signal, bits, signal, signal)
                    for bits, signal in pad_info}

# Power pad uses pad_name VDDPi, GNDPi, VDDCi, GNDCi. Filled by sides in order.
# io/co means normal order, oi/oc means reversed order.
POWER_PAIR = {
    "io": ("VDDP", "GNDP", "VCC3IOD", "GNDIOD"),
    "oi": ("GNDP", "VDDP", "GNDIOD", "VCC3IOD"),
    "co": ("VDDC", "GNDC", "VCCKD",   "GNDKD"),
    "oc": ("GNDC", "VDDC", "GNDKD",   "VCCKD"),
}


def fmt_pin(port_name: str, bit_idx: int | None, bits: int) -> str:
    """Return scalar port or bit-select port."""
    if bits == 1:
        return port_name
    return f"{port_name}[{bit_idx}]"


def pad_name(core_port: str, bit_idx: int | None = None) -> str:
    """Return pad instance name.

    Examples:
      clk       -> I_CLK
      i_data[3] -> I_DATA_3
      o_data[7] -> O_DATA_7
    """
    direction, pad_base, bits, _core, _chip = PAD_INFO_BY_CORE[core_port]

    if bits == 1:
        return f"{pad_base}"

    if bit_idx is None:
        raise ValueError(f"bit_idx is required for multi-bit pad {core_port}")

    return f"{pad_base}[{bit_idx}]"


def iter_signal_pads(core_port: str, lo: int, hi: int):
    """Yield expanded signal pad data from lo to hi, inclusive."""
    if core_port not in PAD_INFO_BY_CORE:
        raise KeyError(f"Unknown core port: {core_port}")

    direction, pad_base, bits, core, chip = PAD_INFO_BY_CORE[core_port]

    if not (0 <= lo <= hi < bits):
        raise ValueError(f"Invalid bit range for {core_port}: {lo}..{hi}, width={bits}")

    for bit_idx in range(lo, hi + 1):
        bit = None if bits == 1 else bit_idx
        yield {
            "type": "signal",
            "direction": direction,
            "pad_name": pad_name(core_port, bit),
            "core_pin": fmt_pin(core, bit, bits),
            "chip_pin": fmt_pin(chip, bit, bits),
        }


def iter_side(side_items, power_count=None):
    """Yield ordered pads for a side, including expanded power pairs.

    power_count is shared across sides so power pad names are globally unique.
    """
    if power_count is None:
        power_count = {"P": 0, "C": 0}

    for item in side_items:
        if isinstance(item, str):
            item = (item,)

        # Signal marker: ("i_data", 2, 3)
        if len(item) == 1:
            yield from iter_signal_pads(item[0], 0, PAD_INFO_BY_CORE[item[0]][2] - 1)
            continue

        raise ValueError(f"Unsupported side item: {item}")


def side_pad_lists():
    """Return ordered side pad lists with globally unique power pad indices."""
    power_count = {"P": 0, "C": 0}
    return [
        ("top",    list(iter_side(top,   power_count))),
        ("right",  list(iter_side(right, power_count))),
        ("bottom", list(iter_side(bot,   power_count))),
        ("left",   list(iter_side(left,  power_count))),
    ]


def all_ordered_pads():
    """Yield all pads in physical order: top, right, bottom, left."""
    for side_name, pads in side_pad_lists():
        for pad in pads:
            yield side_name, pad


def pad_group(pad):
    """Return display group: input/output/power_io/core_io."""
    if pad["type"] == "signal":
        return "input" if pad["direction"] == "I" else "output"

    if pad["type"] == "power":
        if pad["cell"] in {"VCC3IOD", "GNDIOD"}:
            return "power_io"
        if pad["cell"] in {"VCCKD", "GNDKD"}:
            return "core_io"

    raise ValueError(f"Unknown pad group for pad: {pad}")


def grouped_pads(pads):
    """Return pads grouped as input/output/power_io/core_io, preserving order inside each group."""
    groups = {"input": [], "output": [], "power_io": [], "core_io": []}
    for pad in pads:
        groups[pad_group(pad)].append(pad)
    return groups


def print_one_chip_shell_pad(pad, max_cell, max_name, max_core, max_chip):
    """Print one CHIP_SHELL pad instance."""
    if pad["type"] == "power":
        print(f'{pad["cell"]:<{max_cell}} {pad["pad_name"]:<{max_name}} ();')
    elif pad["direction"] == "I":
        print(
            f'{"XMD":<{max_cell}} {pad["pad_name"]:<{max_name}} '
            f'( .O({pad["core_pin"]:<{max_core}}), '
            f'.I({pad["chip_pin"]:<{max_chip}}), '
            f".PU(1'b0), .PD(1'b0), .SMT(1'b0));"
        )
    elif pad["direction"] == "O":
        print(
            f'{"YA2GSD":<{max_cell}} {pad["pad_name"]:<{max_name}} '
            f'(.I({pad["core_pin"]:<{max_core}}), '
            f'.O({pad["chip_pin"]:<{max_chip}}), '
            f".E(1'b1), .E2(1'b1), .E4(1'b1), .E8(1'b0), .SR(1'b0));"
        )
    else:
        raise ValueError(f'Unknown pad direction: {pad["direction"]}')


def print_chip_shell():
    """Print all pads for CHIP_SHELL, grouped by input/output/power_io/core_io."""
    pads = [pad for _side, pad in all_ordered_pads()]
    pads.sort(key = lambda x: natural_keys(x["pad_name"]))

    max_cell = max(len(pad.get("cell", "YA2GSD" if pad.get("direction") == "O" else "XMD"))
                   for pad in pads)
    max_name = max(len(pad["pad_name"]) for pad in pads)
    max_core = max((len(pad.get("core_pin", "")) for pad in pads), default=0)
    max_chip = max((len(pad.get("chip_pin", "")) for pad in pads), default=0)

    for group_name, group in grouped_pads(pads).items():
        print(f"// {group_name}")
        for pad in group:
            print_one_chip_shell_pad(pad, max_cell, max_name, max_core, max_chip)
        print()


def print_io_side(side_name: str, pads):
    """Print one side for CHIP.io."""
    # Align the whole name="..." field.
    # Padding is inserted after the closing quote, not inside the quoted name.
    max_name_field = max(len(f'pin name="{pad["pad_name"]}"') for pad in pads)

    print(f"# {side_name}, count = {len(pads)}")
    for pad in pads:
        name_field = f'pin name="{pad["pad_name"]}"'
        print(f'({name_field:<{max_name_field}}	 layer=1 place_status=unplaced  )')


def print_chip_io():
    """Print each side for CHIP.io."""
    for side_name, pads in side_pad_lists():
        print_io_side(side_name, pads)
        print()


if __name__ == "__main__":
    print("// ---------------- CHIP_SHELL pads ----------------")
    print_chip_shell()
    print()
    print("# ---------------- CHIP.io pads ----------------")
    print_chip_io()
