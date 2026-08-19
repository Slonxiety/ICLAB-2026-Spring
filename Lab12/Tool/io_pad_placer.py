# i/o, Pad_name, bits, Core_port_name, Chip_port_name/Pad_pin_name
# for multi-bit pad, using pad_name_i, core_port[i], chip_port[i]/pad_pin[i]

pad_info = [
    ("I", "CLK"   , 1, "C_clk"     , "clk"     ),
    ("I", "RESET" , 1, "C_rst_n"   , "rst_n"   ),
    ("I", "VALID" , 1, "C_i_valid" , "i_valid" ),
    ("I", "ITER"  , 3, "C_i_iter"  , "i_iter"  ),
    ("I", "MODE"  , 2, "C_i_mode"  , "i_mode"  ),
    ("I", "DATA"  , 8, "C_i_data"  , "i_data"  ),
    ("I", "WEIGHT", 4, "C_i_weight", "i_weight"),
    ("O", "VALID" , 1, "C_o_valid" , "o_valid" ),
    ("O", "DATA"  , 8, "C_o_data"  , "o_data"  ),
]


top = [
    ("io"), 
    ("co"), ("C_i_mode",  0, 0),
    ("co"), ("C_i_mode",  1, 1),
    ("co"), 
    ("io"), ("C_clk",     0, 0),
    ("oi"), ("C_rst_n",   0, 0),
    ("oi"),
    ("oc"), ("C_i_valid", 0, 0),
    ("oc"), ("C_i_data",  0, 0),
    ("oc"), 
    ("oi"),
]

right = [
    ("io"),
    ("co"), ("C_i_data",  1, 1),
    ("co"), ("C_i_data",  2, 2),
    ("co"), ("C_i_data",  3, 3),
    ("co"), ("C_i_data",  4, 4),
    ("co"), ("C_i_data",  5, 5),
    ("co"), ("C_i_data",  6, 6),
    ("co"), ("C_i_data",  7, 7),
    ("co"),
    ("io"),
]

left = [
    ("io"),
    ("co"), ("C_i_iter",    0, 0),
    ("co"), ("C_i_iter",    1, 1),
    ("co"), ("C_i_iter",    2, 2),
    ("co"), ("C_i_weight",  0, 0),
    ("co"), ("C_i_weight",  1, 1),
    ("co"), ("C_i_weight",  2, 2),
    ("co"), ("C_i_weight",  3, 3),
    ("co"),
    ("io"),
]

bot = [
    ("io"), ("C_o_valid",  0, 0),
    ("co"), ("C_o_data",   0, 0),
    ("co"), ("C_o_data",   1, 1),
    ("io"), ("C_o_data",   2, 2),
    ("co"), ("C_o_data",   3, 3),
    ("co"), ("C_o_data",   4, 4),
    ("co"), ("C_o_data",   5, 6),
    ("co"), ("C_o_data",   7, 7),
    ("io"),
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

PAD_INFO_BY_CORE = {core: (direction, pad_base, bits, core, chip)
                    for direction, pad_base, bits, core, chip in pad_info}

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
        return f"{direction}_{pad_base}"

    if bit_idx is None:
        raise ValueError(f"bit_idx is required for multi-bit pad {core_port}")

    return f"{direction}_{pad_base}_{bit_idx}"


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

        # Power-pair marker: ("io"), ("oi"), ("co"), ("oc")
        if len(item) == 1 and item[0] in POWER_PAIR:
            key = item[0]
            name0, name1, cell0, cell1 = POWER_PAIR[key]
            domain = "P" if "P" in name0 or "P" in name1 else "C"

            idx = power_count[domain]
            power_count[domain] += 1

            for base, cell in ((name0, cell0), (name1, cell1)):
                yield {
                    "type": "power",
                    "pad_name": f"{base}{idx}",
                    "cell": cell,
                }
            continue

        # Signal marker: ("i_data", 2, 3)
        if len(item) == 3:
            core_port, lo, hi = item
            yield from iter_signal_pads(core_port, lo, hi)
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
    max_name_field = max(len(f'name="{pad["pad_name"]}"') for pad in pads)

    print(f"# {side_name}, count = {len(pads)}")
    for pad in pads:
        name_field = f'name="{pad["pad_name"]}"'
        print(f'(inst  {name_field:<{max_name_field}}  place_status=placed )')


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

