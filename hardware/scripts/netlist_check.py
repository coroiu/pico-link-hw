#!/usr/bin/env python3
"""Diff the board's pad->net map pin-for-pin against the schematic netlist.

Usage (from hardware/):  python3 scripts/netlist_check.py

Exports a fresh netlist from the root schematic with kicad-cli and compares
every (ref, pin) -> net against the pads in pico-link-hw.kicad_pcb. Also
lists nets that reach only one pad (legal for ERC, but each one is either a
deliberately spare pin or a connection somebody forgot).

Polarity (pilink-ebd): a pin-for-pin match says nothing about whether a
polarised part's symbol pins land on the right footprint pads -- a symbol
with A and K swapped is still self-consistent. So every diode/LED (footprint
library Diode_* / LED_*, where KiCad puts the cathode on pad 1) must have
the symbol's K pin on pad 1, and the parts in POLARITY must have their
marked pad on the named net.
Exits non-zero on any pin mismatch or polarity failure.
"""
import collections
import os
import re
import subprocess
import sys
import tempfile

import pcbnew

HERE = os.path.dirname(os.path.abspath(__file__))
HW = os.path.normpath(os.path.join(HERE, ".."))
BOARD = os.path.join(HW, "pico-link-hw.kicad_pcb")
SCH = os.path.join(HW, "pico-link-hw.kicad_sch")

# Footprint libraries whose pad 1 is the cathode (KiCad library convention
# for D_* and LED_* footprints, marked by the silkscreen bar/notch).
CATHODE_PAD1_LIBS = re.compile(r"^(Diode_|LED_)")
# Polarised parts that are not diodes: (ref, marked pad) -> net that pad must
# be on, and where the rule comes from.
POLARITY = {
    # Abracon AOTA-B201610 polarity dot = footprint pad 2; it goes on VOUT
    # (+1V1) per RP2350 datasheet Figure 26 (hardware/BOM.md flag 2).
    ("L101", "2"): ("+1V1", "L101 polarity dot on +1V1 (RP2350 DS Fig. 26, BOM.md flag 2)"),
}


def schematic_nets():
    """(ref, pin) -> net, (ref, pin) -> symbol pin name, ref -> footprint."""
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, "netlist.net")
        subprocess.run(["kicad-cli", "sch", "export", "netlist", "-o", out, SCH],
                       check=True, stdout=subprocess.DEVNULL)
        text = open(out).read()
    pins, funcs = {}, {}
    nets = text[text.index("(nets"):]
    for block in re.split(r"\(net\s+\(code", nets)[1:]:
        name = re.search(r'\(name "([^"]*)"\)', block).group(1)
        for n in re.finditer(r'\(node\s+\(ref "([^"]+)"\)\s+\(pin "([^"]+)"\)'
                             r'(?:\s+\(pinfunction "([^"]*)"\))?', block):
            pins[(n.group(1), n.group(2))] = name
            if n.group(3) is not None:
                funcs[(n.group(1), n.group(2))] = n.group(3)
    fps = dict(re.findall(r'\(comp\s+\(ref "([^"]+)"\)\s+\(value "[^"]*"\)\s+\(footprint "([^"]*)"\)',
                          text[:text.index("(nets")]))
    return pins, funcs, fps


def polarity_check(funcs, fps, brd):
    """Count polarity failures (see the module docstring); prints each part."""
    bad = 0
    for ref, fp in sorted(fps.items()):
        if not CATHODE_PAD1_LIBS.match(fp):
            continue
        # kicad-cli suffixes pin names with the pin number ("K_1")
        name = re.sub(r"_\d+$", "", funcs.get((ref, "1"), "?"))
        ok = name == "K"
        print(f"POLARITY {'OK  ' if ok else 'FAIL'} {ref} ({fp}): pad 1 (cathode) is symbol pin {name!r}"
              f" on {sorted(brd.get((ref, '1'), {'?'}))}")
        bad += not ok
    for (ref, pad), (net, why) in sorted(POLARITY.items()):
        got = brd.get((ref, pad), set())
        ok = got == {net}
        print(f"POLARITY {'OK  ' if ok else 'FAIL'} {why}: {ref}.{pad} on {sorted(got) or 'no such pad'}")
        bad += not ok
    return bad


def main():
    sch, funcs, fps = schematic_nets()
    board = pcbnew.LoadBoard(BOARD)
    brd = {}
    for fp in board.GetFootprints():
        for pad in fp.Pads():
            if pad.GetNumber():
                brd.setdefault((fp.GetReference(), pad.GetNumber()), set()).add(pad.GetNetname())

    bad = 0
    for key, net in sorted(sch.items()):
        got = brd.get(key)
        if got is None:
            print(f"MISSING PAD  {key[0]}.{key[1]} (schematic net {net})")
            bad += 1
        elif got != {net}:
            print(f"NET MISMATCH {key[0]}.{key[1]}: schematic {net!r} board {sorted(got)}")
            bad += 1
    for key, nets in sorted(brd.items()):
        if key not in sch and nets != {""}:
            print(f"EXTRA NET    {key[0]}.{key[1]}: board {sorted(nets)} not in schematic")
            bad += 1
    print(f"{len(sch)} schematic pins compared, {bad} mismatches")
    pol = polarity_check(funcs, fps, brd)
    print(f"{pol} polarity failures")
    bad += pol

    by_net = collections.defaultdict(set)
    for (ref, pin), net in sch.items():
        by_net[net].add(f"{ref}.{pin}")
    single = sorted(n for n, p in by_net.items()
                    if len(p) == 1 and not n.startswith("unconnected-"))
    print(f"{len(single)} single-pad nets (not marked no-connect):")
    print("  " + " ".join(single))

    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
