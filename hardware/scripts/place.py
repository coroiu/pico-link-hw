#!/usr/bin/env python3
"""Headless placement for pico-link-hw.kicad_pcb (pilink-7el.12, upright
desk-clock form factor).

Usage (from hardware/):  python3 scripts/place.py

Sets the board outline, mounting holes, design-rule minimums and every
footprint position. Idempotent: outline/holes it created earlier are removed
before being re-added, so re-running never duplicates them. It does NOT
touch tracks/vias/zones -- see the README's "PCB layout" section for the
scripts to run after it.

All coordinates below are millimetres in BOARD-LOCAL space: x increases
RIGHT, y increases DOWN THE FACE (y=0 is the board's top edge, y=BOARD_H is
the bottom edge -- so "Nmm up the face" in the ADR/proposal means
y = BOARD_H - N). ORIGIN shifts board-local (0,0) onto the KiCad page.

Supersedes PR #33 (pilink-7el.9)'s 100x55mm flat-slab placement, which is
incompatible with the upright desk-clock form factor decided in
.planning/decisions/2026-11-15-upright-desk-clock-form-factor.md: wrong
outline, encoder on the wrong side, wrong J501 orientation, no panel-shadow
keep-out. This script re-derives every position from that ADR and
docs/plans/2026-11-15-product-layout-proposal.md section 6c, cross-checked
against each footprint's own real pads/courtyard (queried from the board
pcbnew produced via create_board_from_schematic) rather than the ASCII
diagrams' approximate grid.
"""
import json
import os
import sys

import pcbnew

HERE = os.path.dirname(os.path.abspath(__file__))
BOARD = os.path.join(HERE, "..", "pico-link-hw.kicad_pcb")
PROJECT = os.path.join(HERE, "..", "pico-link-hw.kicad_pro")

# Net classes. Default clearance must stay below the RP2350B QFN-80's
# 0.18mm pad-to-pad gap, or every adjacent pin pair is a DRC error.
# "Power" is only for nets that never touch the 0.4mm-pitch QFN (the router
# cannot neck a wide track down into a 0.2mm pad).
DEFAULT_CLASS = {"clearance": 0.15, "track_width": 0.2,
                 "via_diameter": 0.6, "via_drill": 0.3}
POWER_CLASS = {"clearance": 0.2, "track_width": 0.5,
               "via_diameter": 0.8, "via_drill": 0.4}
# Net-(D501-K) (backlight anode rail, 40mA) is deliberately not here: a 0.5mm
# track cannot enter J501's 0.3mm pads at 0.5mm pitch. /USB-C/VBUS_RAW is
# also deliberately not here (unlike PR #33's flat-slab layout): J401's
# back-side flip puts its VBUS pads in a pocket already dense with
# CC1/CC2/USB_DP/USB_DM crossings, and Freerouting could not complete a
# 0.5mm VBUS_RAW connection there in any tested placement. Routed at the
# default 0.2mm width instead and widened post-route wherever DRC allows
# (scripts/widen.py), same as the QFN power-rail necking problem below.
POWER_NETS = ["Net-(D501-A)"]
# pilink-yt5: +5V (F401 -> U1, the whole board's input current, ~0.65A peak)
# gets its own 0.8mm class; it never touches a fine-pitch pad.
SUPPLY_CLASS = {"clearance": 0.2, "track_width": 0.8,
                "via_diameter": 0.8, "via_drill": 0.4}
SUPPLY_NETS = ["+5V"]

ORIGIN = (100.0, 100.0)
# NOTE: comments below that quote x:[28,87] y:[5,47], 59.4, (59,37), 118 etc. describe the
# pre-pilink-4qc geometry (history only); the constants/tables are authoritative.
# Face-mapping Q = 53 - board_y lives in enclosure/common.scad.
BOARD_W, BOARD_H = 122.5, 50.0  # pilink-4qc: 118 -> 122.5 (X-flange worst case + >=1mm SW306/knob courtyard to edge)
HOLE_D = 2.2  # M2 clearance, NPTH
# Back-shell boss mounting holes. Not at the board's bare corners; placed in
# the genuinely free pockets (the pre-pilink-2yw rationale about ESP32/encoder
# courtyards claiming the left edge is stale: U201 is now on B.Cu at the top
# right). The HOLES list below is authoritative.
# pilink-4qc: right holes follow the wider board (112 -> 116.5, same 6mm edge
# margin). H4: the panel top edge is now y=4 (was 5), so (59,2.5)'s 4.0mm
# screw head (reaches y=4.5) would overlap the 3.3mm-tall panel stack; there
# is no room above it (head needs y<=1.5, hole edge 0.4mm from the board
# edge), so H4 moves LEFT of the panel (panel x starts 34.12): head reaches
# x=31, 3.1mm clear.
HOLES = [(10, 44), (116.5, 6), (116.5, 44), (29, 2.5)]

# Display panel shadow, per the ADR/proposal 6c panel-shadow rule: 59x42mm,
# centred on the face window. Derived from J501's own anchor math below (not
# the other way round): J501's insertion face sits 24mm in from the panel's
# RIGHT edge, and its anchor x=59.4 puts that face at x=63 (anchor + half the
# footprint's 7.25mm-wide courtyard), so the panel's right edge is x=87 and
# (width 59mm) its left edge is x=28 -- i.e. x:[28,87], NOT x:[27,86] (an
# earlier draft of this comment had the off-by-one that README.md's own
# table never had; this constant is now the single source either way).
# y:[5,47] (height 42mm) centred on y=26, matching J501's own target
# centreline.
# pilink-4qc: moved so the ACTIVE AREA (insets L 2.65 / R 7.39 / T,B 2.64 in
# the 59x42 outline -> centre 27.13 in from the panel's left edge, 21 down)
# is centred on the board: x-centre BOARD_W/2 = 61.25 -> left edge 34.12,
# right edge 93.12; knob/diamond are +/-47.0 from the active-area centre (61.25):
# X flange (R4.5) to the front_shell ledge (panel right + 2.0 = 95.12) is
# 0.63mm nominal / 0.43mm worst case (0.2mm bore play), SW306 and the knob
# courtyard sit >=1.0mm from the board edge; y-centre 25 -> y:[4,46]. (Older comment text above that
# says x:[28,87] y:[5,47] is the pre-pilink-4qc geometry.)
# pilink-jro: the panel as the enclosure really mounts it. Since pilink-crd
# (PR #118) the panel is flipped, ribbon/COG edge on the KNOB side, so it sits
# 2.37mm left of the window centre, and PANEL_DROP (0.85) below it:
# enclosure/common.scad PANEL_BOARD_X0/X1/Y0/Y1 = x:[29.38,88.38]
# y:[4.85,46.85]. common.scad is the source; check_fit.py --orientation-only
# compares this rectangle (drawn on User.Comments below) with it. The old
# x:[34.12,93.12] y:[4,46] was the un-flipped panel.
PANEL = {"x": (29.38, 88.38), "y": (4.85, 46.85)}
# The panel's ribbon tail as mounted (display_mount.scad ribbon-relief
# comment, photo of a real panel, +/-0.5): 3.5..24mm up from the panel's
# bottom edge, i.e. board y 22.85..43.35, centre 33.10.
PANEL_TAIL_FROM_BOTTOM = (3.5, 24.0)
PANEL_TAIL_CY = PANEL["y"][1] - sum(PANEL_TAIL_FROM_BOTTOM) / 2
# J-fold reach: the FPC has 33.05mm of free length from the frame edge to the
# tail end; the fold takes ~5.5mm, so J501's insertion face sits ~24mm in from
# the panel's ribbon edge, +/-2mm of slack in the fold (product-layout
# proposal 6c, pilink-0o2). The ribbon edge is the knob-side edge (PANEL x0).
J501_INSET = 24.0
# FC-05B40P21H20 at rot 270: its Fab outline's cable-entry (west) face is
# 3.02mm left of the footprint anchor; the contact row runs along y,
# centred on the anchor (pins 1..40 at anchor y +9.75 .. -9.75).
J501_ANCHOR_TO_ENTRY = 3.02

MM = pcbnew.FromMM


def pt(x, y):
    return pcbnew.VECTOR2I(MM(ORIGIN[0] + x), MM(ORIGIN[1] + y))


# --- RP2350B and its ring of decoupling -----------------------------------
# Cluster sits under the display panel shadow (see PANEL above; pre-4qc
# x:[28,87] y:[5,47], now x:[34.12,93.12] y:[4,46]): every part in this ring is a QFN/0402/SOIC/USON/crystal, all
# comfortably <=2.5mm tall, so it's allowed under the glass per the
# panel-shadow rule. Shifted left of J501's column (x:[56,63]) to leave it
# clear.
CX, CY = 44.0, 24.0
RING = 7.2  # decoupling cap centre distance from U101 centre
# L101 (VREG inductor, pilink-7sb): courtyard half-length along its pads
# (footprint L_Abracon_AOTA-B201610: pads to +/-1.5 plus 0.25), and where its
# courtyard's bottom edge sits, just above C104's (the DMBJ part's edge).
L101_CRT = 1.75
L101_CRT_BOTTOM = CY - 7.71

# USB-C group anchor (pilink-jro): J401 was (61.25, 37) from pilink-4qc until
# J501 moved into the panel tail band; see J401's entry in P.
# pilink-d3o (user request 2026-12-09): raised J401_RAISE up the back face
# (board y decreases), so the cable's table-contact point is further from the
# desk: Q 16 -> 23.5 up the back. The whole USB group and the boost cluster
# above it move up with it (BOOST_Y). Rev B only: the Rev A boards keep
# (61.25, 37) (git tag rev-a; back_shell.scad J401_BOARD_REV_A).
J401_DX = 10.0
J401_RAISE = 7.5
J401_X, J401_Y = 61.25 + J401_DX, 37.0 - J401_RAISE

# Backlight boost cluster (pilink-jro). Same internal layout as before
# (pilink-4qc / pilink-rqd: L501 1.5mm further from U501 for the
# backlight_sw_vs_fb rule), turned 180 degrees as a rigid group and moved up
# beside J501's top pins (38 +3V3, 39 LED_K, 40 LED_A, now at board y
# ~23.4-24.4), into the strip J501 used to occupy. Turned so the feedback
# side (R501, U501 FB, C502, D501 K) faces J501 and the switching node
# (L501, D501 A, U501 SW) faces away from it, as before. BOOST_DXY: offsets
# from C501 in the old (unturned) layout, with each part's old rotation;
# BOOST_X/Y: where C501 goes. BOOST_Y - 1 = 23.35 puts C502 and D501 level
# with J501 pin 40 (LED_A), so LED_A runs straight across (preroute.py).
# pilink-d3o: the raised USB group lands on the cluster's pilink-jro spot
# (C401 would sit on U501, U401 on D501), so the cluster goes above the USB
# group, x 61..77, y 12.1..20.7. A first cut moved the turned cluster up
# 7.5mm as it was: R501 then sat at the top (y 9.85), 14mm above J501 pin 39,
# and LED_K / LED_A climbed a wall of F.Cu up to it; 30 Freerouting attempts
# gave no accepted routing. Now the cluster is placed UNTURNED (BOOST_DXY as
# is), so the feedback resistor R501 is at the BOTTOM, just above C401
# (courtyards 0.32mm apart) and ~4mm from pin 39: LED_K is one short 45-degree
# run plus a level stub. U501 (rot 0) has FB at its south-west corner next to
# R501, SW at its north-west corner toward L501, so the switching node is
# still the far side from LED_K (L501 nudged up L501_DY for >= 1.2mm,
# backlight_sw_vs_fb). LED_A goes east under the cluster and up its east side
# into C502 / D501 K / U501 OV (preroute.py). R501 and C502 are turned so
# their LED_K / LED_A pad faces west, toward their links.
# BOOST_X/Y: C501's position, from R501's: R501_Y = C401's y - 1.25.
R501_Y = (J401_Y - 8.1) - 1.25
BOOST_X, BOOST_Y = 65.0, R501_Y - 7.0
L501_DY = -0.65
BOOST_DXY = {"C501": (0.0, 0.0, 0), "L501": (-1.5, 4.0, 180), "D501": (5.0, 1.0, 180),
             "U501": (5.0, 4.0, 0), "C502": (10.0, 1.0, 0), "R501": (5.0, 7.0, 0)}
BOOST_ROT = {"R501": 180, "C502": 180}   # pilink-d3o overrides (pad 2 west)

# ref: (x, y, rot) ; rot None/str => auto-orient so pad 1 faces `face`
P = {
    "U101": (CX, CY, 0),
    "C106": (CX - RING, CY - 2.2, "chip"),
    "C116": (CX - RING, CY - 0.2, "chip"),
    "C107": (CX - RING, CY + 1.8, "chip"),
    "C108": (CX - RING, CY + 3.8, "chip"),
    "C119": (CX - 10.6, CY + 0.8, 90),
    "C109": (CX - 2.6, CY + RING, "chip"),
    "C110": (CX - 0.8, CY + RING, "chip"),
    "C117": (CX + 0.8, CY + RING, "chip"),
    "C111": (CX + RING, CY + 3.8, "chip"),
    "C112": (CX + RING, CY + 0.75, "chip"),
    "C118": (CX + RING, CY - 0.75, "chip"),
    "C113": (CX + RING, CY - 3.6, "chip"),
    "C114": (CX - 2.4, CY - RING, "chip"),
    "C115": (CX + 0.7, CY - RING, "chip"),
    # pilink-2x7 (RP2350 DS 6.3.8.1 / Fig. 26): the VREG stack above pins
    # 65..61 (FB, VIN, LX, PGND, AVDD, x 46.2..47.8). C103 (C_IN) right above
    # the pins and C104 (C_OUT) above it both straddle the VREG_LX column
    # (pin 63, x 47.0): west pad (+3V3 / +1V1) over VIN/FB, east pad (GND)
    # over PGND, so the VIN -> C_IN -> PGND loop is ~1mm and LX runs up
    # between the pads. L101 (pilink-7sb: Abracon AOTA-B201610, 2.0 x 1.6mm,
    # stood vertical at rot 90) right above C104: pad 1 (VREG_LX) at the
    # bottom, centred on the LX column (pin 63) as in Fig. 26, and pad 2
    # (+1V1, the polarity-dot end, see the footprint) at the top. Its
    # courtyard bottom stays where the DMBJ part's was (L101_CRT_BOTTOM), so
    # the LX run is no longer than before; the narrower body (x 46.2-47.8)
    # still leaves room west of it for the +1V1 link and C115's GND via
    # between that link and the QSPI_SCLK run. C105 (C_FILT) and R104 (AVDD
    # filter) east of the stack, C105 next to AVDD (pin 61). Every y is the
    # tightest the courtyards allow (U101's top edge at y 18.41, 0402
    # courtyard +/-0.505, L101's L101_CRT along its pads). preroute.py lays
    # the copper.
    "C103": (CX + 3.0, CY - 6.1, 0),
    "C104": (CX + 3.0, CY - 7.12, 0),
    "L101": (CX + 3.0, L101_CRT_BOTTOM - L101_CRT, 90),
    "C105": (CX + 5.6, CY - 6.11, 0),
    "R104": (CX + 5.6, CY - 7.14, 180),
    "Y101": (CX, CY + 11.5, 0),
    "C101": (CX - 3.5, CY + 11.5, 90),
    "C102": (CX + 3.5, CY + 11.5, 90),
    "R101": (CX + 2.0, CY + 9.0, 180),
    # QSPI flash + PSRAM, above-left of the QSPI pins
    "U102": (35.0, 11.5, 0),
    "C120": (35.0, 7.4, 0),
    "U103": (42.5, 13.7, 0),
    "C121": (42.2, 11.0, 0),
    "R105": (39.5, 16.6, 0),
    # --- BOOTSEL / RESET: side-actuated SMD tacts at the TOP edge ---------
    # (pilink-7el.10/ADR consequence #4) -- the ~5mm strip between the
    # board's top edge and the panel's top edge (panel starts y=5), laid
    # out laterally over the RP2350B/flash cluster above, clear of the
    # ESP32 (x<24) and the button zone (x>86). Pull-ups follow to keep the
    # QSPI_SS/RUN stubs short.
    "SW101": (42.0, 2.7, 0),
    "SW102": (52.0, 2.7, 0),
    "R102": (42.0, 8.0, 0),
    "R103": (52.0, 8.0, 0),
    # --- USB-C: vertical receptacle on the BACK side, low, centred -------
    # between the rear legs (board-centre x=59, legs at +/-40mm -> x=19/99).
    # Flipped to B.Cu in main() (pcbnew FOOTPRINT.Flip, not expressible as
    # a plain (x,y,rot) tuple).
    # pilink-hdl (user decision, 2026-11-16): raised from y=45.5 to y=37.
    # The proposal (6c) wants the plug exiting ~15mm up the back; with the
    # shell's face mapping Qface = 52 - board_y (back_shell.scad) the old
    # anchor was Qface 6.5, and pilink-8ry (PR #55) found a real 5-6.5mm
    # cable boot would hit the table ~10-13mm behind the case from there.
    # y=37 gives Qface 15 exactly. Real clearance probe (every footprint's
    # bounding box, margin 1mm around J401's 9.05x5.35mm courtyard): nothing
    # within 1mm at y=37 on either layer; the only neighbour that closes in
    # higher up is J501 (courtyard bottom edge y=31.53) -- J401's courtyard
    # top edge is y=34.32 here, 2.8mm clear, left as margin for the FPC
    # fold rather than pushing to y=35 (0.8mm clear, Qface 17).
    # x stays 59 (between the rear legs); that is inside the panel shadow
    # either way, so J401's front-side THT leg protrusion flag is NOT
    # resolved by moving it up (only moving it past x=87 would).
    # pilink-4qc: x re-centred on the wider board (BOARD_W/2).
    # pilink-jro: J501 now sits in the panel tail band (see J501 below),
    # x 53.05..60.04 / y 20.54..45.66 incl. courtyard, which covers J401's old
    # spot (61.25, 37). The whole USB group (J401, U401, C401, F401, D401)
    # moves east as one rigid block by J401_DX, so every relative geometry
    # preroute.py relies on is unchanged; y stays 37 (Q = 16 up the back,
    # pilink-hdl/pilink-ipr's cable-to-table figure). dx = 10 leaves a ~1.8mm
    # channel between J501's GND fan-out via column (x 60.78) and D401's
    # courtyard for the J501 signal pins' escapes. J401's courtyard is then
    # x 66.71..75.79, 10mm right of the board centre: still well inside the
    # rear fins (board x ~31 / ~91, back_shell.scad FIN_OFFSET_X 30). The
    # back shell's USB opening (USBC_PFACE) has to follow: enclosure
    # follow-up bead, not changed here.
    "J401": (J401_X, J401_Y, 0),
    # --- USB-C protection and termination (pilink-audit-a) -------------------
    # pilink-e63: U401 (USBLC6-2SC6) on B.Cu right above J401 (courtyards
    # touch, no overlap), rot 90 so D-/D+ flow straight through it north-south:
    # west column pins 3/4 = USB_DM (from J401 B7), east column 1/6 = USB_DP
    # (from B6), GND (pin 2) on the J401 side, VBUS (pin 5) away from it.
    # pilink-d3o: y relative to J401_Y (was 32.2 = 37 - 4.8), so the group
    # stays rigid when J401 moves.
    "U401": (J401_X, J401_Y - 4.8, 90),
    # pilink-uqt: C401 100nF on U401's VBUS pin (ST DocID 11265 Fig. 18), on
    # F.Cu right over U401, pad 1 (VBUS_RAW) east on the VBUS via preroute.py
    # drops from pin 5. B.Cu has no room: the USB pair's lanes and U401's
    # courtyard box the via in, and east of U401 the D+ column is in the way.
    # x 61.05 kept its courtyard off J501's (x >= 62.17) before pilink-jro;
    # it now moves with the USB group.
    "C401": (J401_X - 0.2, J401_Y - 8.1, 180),
    # pilink-8rz: 27R series resistors on B.Cu under U101, next to the vias
    # that take pins 67 (DP) / 66 (DM) down from F.Cu; pad 1 (MCU side) west.
    # preroute.py lays the copper; the via/pad geometry is derived there.
    "R107": (46.85, 21.2, 0),
    "R106": (47.6, 22.3, 0),
    # pilink-yt5: F401 moved from the CC pocket (x 90) to J401's west side so
    # the unfused VBUS_RAW run is ~2mm instead of ~28mm; pad 2 (VBUS_RAW) east
    # toward J401's VBUS column, pad 1 (+5V) west toward U1.
    "F401": (J401_X - 6.25, J401_Y, 0),
    # pilink-e63: D401 (SMF5.0A TVS) on +5V directly below F401 pad 1,
    # cathode (pad 1) north.
    "D401": (J401_X - 7.19, J401_Y + 3.6, 270),
    # R401-404 (CC Rd pull-downs / ADC taps) stay in their old pocket.
    "R401": (90.12, 32.0, 0),
    "R402": (90.12, 30.0, 0),
    "R403": (94.12, 32.0, 0),
    "R404": (94.12, 30.0, 0),
    # --- 3V3 LDO + bulk caps -----------------------------------------------
    # pilink-2yw relocated this cluster from the free pocket below the
    # button diamond (90-106,42-47.5) into the column U201 used to occupy
    # at the top-left, to make room for U201's (then front-side) move.
    # pilink-hdl: left here rather than moved back -- U201 is now on B.Cu
    # (see below) and no longer needs any front-side column at all, but
    # this spot is still clear of the recentred encoder (SW303, >=1.3mm
    # gap, unchanged) and moving it again would just be more front-side
    # churn for no placement benefit. Anchors keep the same internal
    # geometry as the original cluster (U1 as the reference point, C1/C2/
    # C3 at their original offsets from it).
    "C1": (4.0, 10.0, 0),
    "U1": (14.0, 10.0, 0),
    "C2": (14.0, 15.5, 0),
    # pilink-r1h: rot 180 puts C3's GND pad on the east, outside U1's +3V3
    # heat spreader (zones.py notches the spreader there), and its +3V3 pad
    # next to the tab.
    "C3": (20.0, 10.0, 180),
    # --- ESP32: relocated to the BACK side (B.Cu) (pilink-hdl) --------------
    # pilink-2yw (2026-11-16) moved U201 from upper-left (14,12.5) to a
    # front-side pocket above the A/B/X/Y diamond at (99,11.6), to free the
    # knob's column so SW303 could re-centre on true board y=25 -- but that
    # forced the diamond itself 9mm off board-centre (y=34, not y=25) as a
    # side effect. Andreas rejected that compromise (pilink-hdl): he wants
    # BOTH the knob AND the diamond centred on y=25 simultaneously.
    #
    # A read-only feasibility scan (pilink-hdl's own investigation) found no
    # front-side-only arrangement works: centring the diamond at (102,25)
    # leaves only ~13.1mm clear above/below it to the board edge, short of
    # U201's real courtyard (measured off this board: 19.55 x 20.25mm, local
    # x:[-9.78,9.78] y:[-9.88,10.38]) by about 6-7mm in every front-side
    # column tried. The only arrangement that lets both the knob and the
    # diamond sit on y=25 at once is moving U201 off the front side
    # entirely, onto B.Cu.
    #
    # Checked before committing to this (not assumed):
    # - Real back-side obstructions: only J401 (B.Cu, x:[54.47,63.53]
    #   y:[42.82,48.18]) and the through-hole LEAD positions of SW303 (the
    #   encoder's 7 THT pins span x:[8.5,23] y:[19.4,30.6] -- much smaller
    #   than its 17.55x14.25mm F.CrtYd) and J101 (THT, at (20,46)) poke
    #   through to the back. Every other populated front-side footprint in
    #   this project (SW101/SW102, SW305-308, J501, the ESP32 decoupling
    #   network, all resistors/caps) is pure SMD (pad attribute SMD, 0mm
    #   drill, confirmed by reading every pad on the board, not assumed from
    #   part type) -- nothing else protrudes to the back. The whole
    #   top-right quadrant (x>87, y<25ish), where U201 used to sit on the
    #   front per pilink-2yw, is therefore completely free on B.Cu: no THT
    #   protrusion, and H2 (112,6) clears U201's B.Cu courtyard at this same
    #   anchor by >=3.2mm (same geometry pilink-2yw already DRC-verified
    #   clean on the front -- flipping the layer doesn't change the XY
    #   footprint or the H2/edge clearances it already passed).
    # - Module height vs. the back-shell's own flat cavity (the real check
    #   this bead asked for, same class as J401's own boss precedent, PR
    #   #52): ESP32-WROOM-32UE's real datasheet-confirmed envelope (external-
    #   antenna variant, both the 32D/U and 32E/UE datasheets agree,
    #   .research/findings/2026-11-14-esp32-wroom-32ue-swap-eval.md point 3)
    #   is 18.0 x 19.2 x 3.2mm -- the footprint's own F.Fab outline here
    #   (18 x 19.2mm) matches that exactly, confirming 3.2mm is the real
    #   mounted height above the PCB surface, not a guess. enclosure/
    #   back_shell.scad's REAR_CLEARANCE (the flat cavity depth behind the
    #   PCB before the back wall) is 3.0mm. 3.2mm > 3.0mm by only 0.2mm --
    #   U201 overhangs the bare cavity by 0.2mm, the same class of problem
    #   J401 had (which needed a 2.0mm local boss for its own 1.5mm
    #   overhang), smaller for the module body alone. But 0.2mm understates
    #   it: the mated U.FL plug (Hirose: max 2.5mm above the module PCB,
    #   so roughly 3.3mm above the host PCB, module PCB ~0.8mm inferred) and
    #   the Ø1.13mm pigtail also face the back shell and must exit/bend in
    #   the same 3.0mm cavity -- real local relief, not a 0.2mm boss (see
    #   README Known gap 8). This is a real, non-zero finding -- U201 needs
    #   its own local relief on B.Cu at this spot -- flagged as a follow-up
    #   for back_shell.scad (see the discovered-from bead filed alongside
    #   this placement), not fixed in this PCB-only bead.
    #
    # Anchor kept at pilink-2yw's own (99,11.6) -- same XY, now on B.Cu
    # (FOOTPRINT.Flip in main(), via BACK_SIDE below) instead of F.Cu. Since
    # the courtyard/edge/H2 geometry at this XY was already DRC-verified
    # clean on the front, and a B.Cu footprint occupying the same XY as a
    # front-side SMD part (the recentred diamond, see below) is electrically
    # and physically fine -- opposite sides of a double-sided board, no
    # courtyard-overlap DRC rule spans layers -- reusing it needs no further
    # geometric re-derivation, only the layer change. Antenna orientation
    # (rot=0) unchanged; whether the U.FL->antenna-mount run is still
    # sensible from the BACK of the board (not just a different front-side
    # column) is pilink-8hx.4's own geometry to re-check, not re-derived
    # here -- flagged as a follow-up, same as pilink-2yw flagged its own
    # front-side move.
    # rot column for B.Cu parts (BACK_SIDE) = the orientation the board
    # STORES after the flip (U201: 180, what Flip gives a rot-0 module).
    "U201": (99.0, 11.6, 180),
    # Decoupling/strap passives on B.Cu with U201 (pilink-hdl).
    # pilink-fvz: moved from the far (left) side of the module, ~20mm of
    # copper away, to its right edge next to pin 2 (3V3) / pin 3 (EN) /
    # pin 1 (GND), clear of H2 (116.5,6). C202 100nF 0.8mm from pin 2,
    # C201 10uF just above it, C203 1uF on EN next to pin 3, R201
    # 10k (3V3 -> EN) below it. preroute.py lays these short links and the
    # GND via; all courtyards stay outside U201's (x <= 108.8).
    "C202": (109.75, 4.46, 0),     # pad 1 (+3V3) west, toward pin 2
    # C201 horizontal above C202: a vertical C201 right of C202 put its
    # courtyard 0.22mm from the back shell's H2 boss (OD 7.0, check_fit.sh);
    # here it keeps ~1.1mm.
    "C201": (111.2, 2.0, 0),       # pad 1 (+3V3) west
    "C203": (110.4, 6.2, 0),       # pad 1 (EN) west, toward pin 3
    "R201": (110.4, 7.85, 180),    # pad 2 (EN) west, pad 1 (+3V3) east
    "R202": (111.0, 11.1, 180),
    # --- bring-up test pads (pilink-brf), bare B.Cu pads, no assembly -------
    # ESP32 UART0 flashing row, 2.54mm pitch, in the column the old C201-C203
    # spot left free, beside U201's pins 34/35 (RXD0/TXD0) and 25 (IO0).
    # Order top-down: GND, 3V3, TXD0, RXD0, EN, IO0 (see esp32_bt.kicad_sch).
    "TP201": (86.5, 5.5, 0),
    "TP202": (86.5, 8.04, 0),
    "TP203": (86.5, 10.58, 0),
    "TP204": (86.5, 13.12, 0),
    "TP205": (86.5, 15.66, 0),
    "TP206": (86.5, 18.2, 0),
    # rails: +5V / +3V3 / GND below U1, +1V1 / GND east of the VREG block
    # (outside l101_keepout PLANE_B and away from the QSPI/USB copper).
    "TP1": (9.0, 17.0, 0),
    "TP2": (11.54, 17.0, 0),
    "TP3": (14.08, 17.0, 0),
    "TP101": (56.0, 12.0, 0),
    "TP102": (56.0, 14.54, 0),
    # --- display FPC + backlight boost, under the panel (all <=2.5mm) ----
    # J501 rotated 270 deg: puts the 40-pin row (local y=-9.75..9.75) along
    # board Y (long axis vertical, per the ADR) and the pad-row/insertion
    # side (local offset +2.68 after this rotation) toward +X, i.e. facing
    # the panel's right edge the FPC folds in from. Anchor x=59.4 puts the
    # insertion-face edge (courtyard max x = anchor+3.625) at x=63, 24mm in
    # from the panel's right edge at x=87 (pilink-0o2's concrete rule).
    # Anchor y=19 puts J501's centre 7.0mm up from the panel's own vertical
    # centreline (y=26, from PANEL above) -- matching the ADR's "~7mm"
    # summary figure exactly; pilink-0o2's own refined measurement was
    # 7.2mm, so this placement is 0.2mm off that figure, right at the edge
    # of (not inside) the finding's own +/-0.2mm tolerance band. Not
    # re-tuned here: the difference is sub-pad-pitch and doesn't change any
    # DRC/netlist result, but say the real built number rather than quoting
    # the finding's number as if it were hit exactly.
    # pilink-4qc: (65.52, 18.0), moved with the then-unflipped panel.
    # pilink-jro: that spot was laid out for the un-flipped panel (ribbon on
    # the button side). With the flipped panel (pilink-crd) J501's rotation
    # and pad-to-net order are already right (pilink-ebd audit: cable entry
    # toward the knob-side ribbon, LED_A / panel pin 1 at the top end), so
    # the rotation stays 270 and only the position changes: the pad row is
    # centred on the panel's tail band (y PANEL_TAIL_CY = 33.10, was 18.0,
    # 15.1mm off) and the entry face sits J501_INSET (24mm) in from the
    # ribbon edge (x 53.38, was 62.50 = 33.1mm in, which is why the bench
    # needed an FPC extension). Do NOT apply pilink-xaq's old "rotate J501
    # 180" note: it predates the flip and would reverse the pin order again.
    "J501": (PANEL["x"][0] + J501_INSET + J501_ANCHOR_TO_ENTRY, PANEL_TAIL_CY, 270),
    # Backlight boost cluster C501/L501/D501/U501/C502/R501: added below from
    # BOOST_DXY (unturned since pilink-d3o, placed at BOOST_X/Y).
    # pilink-4qc history: L501 shifted 1.5mm further from U501 than a naive
    # mirror of the older layout would put it: at (70,41) its own pin 1 (SW
    # node) landed only 1.0mm from U501 pin 3 (FB), short of the custom DRU
    # keepout (1.2mm) -- caught by DRC, not assumed.
    # --- user controls -----------------------------------------------------
    # Knob (SW303): the footprint's anchor is pad A (the solder side), NOT
    # the shaft -- the shaft/knob centre sits at local (+7.5,+2.5) from the
    # anchor (confirmed from the footprint's own F.Fab/silkscreen shaft
    # circle, centred at local (7.5,2.5), radius 3mm).
    # pilink-2yw: re-centred now that U201 no longer shares this column
    # (see U201 above). Anchor solved backwards from the TRUE board-
    # vertical-centre shaft target (16, board y=25) -- not the ADR's old
    # "19mm up the face" figure (board y=31, lower third), which was itself
    # only a consequence of U201 stacking above the encoder, not a target
    # worth preserving. Achieved shaft centre: board y=25 EXACTLY (anchor
    # (8.5, 22.5) = (16,25) - (7.5,2.5)) -- no compromise was needed to
    # clear a real courtyard this time (U201 is gone from the column, the
    # LDO cluster placed above it leaves >=1.3mm clearance).
    # Re the README's own board-to-face mapping caveat (corrected here,
    # pilink-2yw code review, 2026-11-16 -- the two conventions below were
    # previously swapped): under the README's stated (unverified)
    # BOTTOM-ALIGNED default (board's bottom edge flush with the face's
    # bottom edge), the face's own vertical centre (28mm up the ~56mm
    # face) falls at board y=22, so this placement (board y=25) sits 3mm
    # BELOW the face's visual centre under that convention -- not exactly
    # centred on it. If instead the face is CENTRED on the board (6mm of
    # slack split evenly top/bottom), the face's visual centre reads as
    # board y=25 -- exactly matching this placement; "exactly centred" is
    # only true under that second convention. Still flagged for
    # pilink-8hx.1/.2 to confirm which convention the real boss/standoff
    # geometry actually uses. Either way this is a real improvement over
    # the old placement (board y=31), which was 9mm below face-centre
    # under the bottom-aligned convention or 6mm under the centred one --
    # there was never a single "~12mm-ish" figure.
    #
    # pilink-hdl: unchanged -- the knob was already exactly on board y=25
    # as of pilink-2yw; this bead's own job was restoring the DIAMOND to
    # y=25 too (see below) without re-opening the knob's own placement.
    "SW303": (6.75, 22.5, 0),  # pilink-4qc: shaft x 14.25 = 61.25 - 47.0, mirror of the diamond centre x=108.25
    "R304": (34.0, 30.0, 0),   # encoder A pull-up (GPIO22)
    "R303": (34.0, 32.0, 0),   # encoder B pull-up (GPIO23)
    "R309": (34.0, 34.0, 0),   # encoder push-switch pull-up (GPIO28)
    # A/B/X/Y diamond, button zone (x>86): caps Ø8mm, +/-8mm centres,
    # standard gamepad layout (Y top/X left/B right/A bottom), matching the
    # proposal's own diagram annotation order. The exact SW305-308 <->
    # physical-position mapping is a layout choice, not schematic-
    # constrained (firmware maps GPIO24-27 to logical buttons separately,
    # see pilink-otf); documented here, not inferred.
    # pilink-2yw shifted the whole group DOWN 9mm as a rigid block, centre
    # (102,25) -> (102,34), to open enough clear height above it for U201's
    # (then front-side) relocation. pilink-hdl restores centre (102,25)
    # EXACTLY -- true board-vertical-centre, same target as the knob above
    # -- now that U201 has moved to B.Cu (see U201's own comment above) and
    # no longer needs any front-side room above or beside this diamond at
    # all. Both the knob and the diamond now sit on board y=25
    # simultaneously, which is what this bead was asked to achieve.
    "SW308": (108.25, 17.0, 0),  # Y (top)
    "SW307": (100.25, 25.0, 0),   # X (left)
    "SW306": (116.25, 25.0, 0),  # B (right)
    "SW305": (108.25, 33.0, 0),  # A (bottom)
    # Pull-ups: pilink-hdl restores these to their pre-pilink-2yw spot
    # (90, 6.0-10.8) -- the sliver right of U201's OLD front-side footprint
    # that pilink-2yw had to vacate them from is irrelevant now that U201
    # isn't on the front there at all; this original spot is clear again
    # (nothing else claims x=90, y=6-10.8 on F.Cu).
    "R308": (90.0, 6.0, 0),
    "R307": (90.0, 7.6, 0),
    "R306": (90.0, 9.2, 0),
    "R305": (90.0, 10.8, 0),
    # --- SWD debug header (pilink-2ar), free pocket below the encoder ----
    # Rotated 180 so the pin-1-anchored courtyard extends UP from the
    # anchor instead of down -- lets it clear both the board's bottom edge
    # and the encoder's courtyard above it in the same ~12mm-tall pocket.
    "J101": (20.0, 46.0, 180),
    # --- GPIO expansion header (pilink-ogk), 2x6 2.54mm, DNP like J101 ----
    # Anchor = pin 1 (+3V3), pins run down the board: GPIO12/13 on row 2 to
    # GPIO18/19 on row 5, +3V3/GND on rows 1 and 6. In the strip between the
    # encoder and the display panel, opposite U101's west edge where
    # GPIO12-19 come out. x: KiCad's courtyard is pin 1 - 1.8, so 24.7 keeps
    # 0.1mm off SW303's courtyard (x <= 22.8); the right column (27.24, pad
    # edge 28.09) stays outside the panel shadow (x >= 29.38). y: as low as
    # the locked 0.8mm +5V diagonal allows (preroute.py, (31, 39.7) ->
    # (10.8, 19.5); bottom pads 0.31mm clear of it), so the GPIO rows
    # (21.0..28.7) sit as level as they can with U101's west-edge exits
    # (board y 24.2..27.4) and the escapes stay short.
    "J102": (24.7, 18.5, 0),
}
# boost cluster, unturned since pilink-d3o (see BOOST_DXY)
for _ref, (_dx, _dy, _rot) in BOOST_DXY.items():
    P[_ref] = (BOOST_X + _dx, BOOST_Y + _dy + (L501_DY if _ref == "L501" else 0.0),
               BOOST_ROT.get(_ref, _rot))

REF_TEXT = {"L101": (CX + 3.0, L101_CRT_BOTTOM - 2 * L101_CRT - 0.8),
            "R104": (CX + 7.4, CY - 7.14), "C105": (CX + 7.4, CY - 6.11),
            "U401": (J401_X + 3.75, J401_Y - 5.4),
            # pilink-d3o: R501's default reference (under the part) lands on
            # C401's pads; read vertically in the gap west of R501 instead.
            "R501": (P["R501"][0] - 2.8, P["R501"][1], 90)}
# B.Cu parts packed too tightly for a readable reference on B.SilkS (every
# spot overlaps a neighbour's pad or silk): reference hidden on silk, it is
# still on B.Fab and in the CPL.
HIDE_REF = {"R106", "R107", "C201", "C202", "C203", "R201",
            # pilink-2x7: the stacked VREG caps, no free silk spot
            "C103", "C104"}

FACE = {"chip": (CX, CY), "l101": (CX + 6.5, CY - 10.6)}

# Footprints that must end up on the back side (B.Cu): vertical-mount J401
# mates perpendicular to the PCB and exits the rear wall, so it is a
# back-side part (pilink-7el.11 / pilink-0do). pilink-hdl adds U201 (moved
# to B.Cu so both the knob and the A/B/X/Y diamond can sit on board y=25 at
# once, see U201's own placement comment above) and its decoupling/strap
# network (C201/C202/R201/C203/R202), moved with it so their traces to
# U201's pads stay direct rather than crossing layers.
BACK_SIDE = {"J401", "U201", "C201", "C202", "R201", "C203", "R202",
             # pilink-audit-a: USB ESD/termination on J401's side, test pads
             "U401", "R106", "R107",
             "TP1", "TP2", "TP3", "TP101", "TP102",
             "TP201", "TP202", "TP203", "TP204", "TP205", "TP206"}

# pilink-brf: B.SilkS signal names beside the test pads (board-level text,
# removed and re-added on every run). (ref, label, dx, dy) from the pad.
TP_LABELS = [("TP201", "GND", -2.0, 0), ("TP202", "3V3", -2.0, 0),
             ("TP203", "TX", -2.0, 0), ("TP204", "RX", -2.0, 0),
             ("TP205", "EN", -2.0, 0), ("TP206", "IO0", -2.0, 0),
             ("TP1", "5V", 0, -1.5), ("TP2", "3V3", 0, -1.5), ("TP3", "GND", 0, -1.5),
             ("TP101", "1V1", 2.0, 0), ("TP102", "GND", 2.0, 0)]

# pilink-jo5: J102 (GPIO expansion header, pilink-ogk) pin names, in the same
# B.SilkS style as TP_LABELS: the back is where the DNP header's through-hole
# pins get soldered, and on the front there is no room (SW303's pads and silk
# leave ~1mm left of the header, the display panel shadow starts 1.3mm right
# of it). Each label is the pad's own net, shortened (+3V3 -> 3V3,
# GPIOnn -> GPnn), so it follows any pin re-assignment in the schematic.
# Odd pins (left column) are labelled on their left, even pins on their right.
J102_LABEL_NET = {"+3V3": "3V3", "GND": "GND"}  # plus GPIOnn -> GPnn
J102_LABEL_GAP = 0.25    # label edge to its own pad's copper, mm
# Minimum gap from a label to any other B-side copper pad. SW303's S1/S2
# through-hole pads sit 1.6mm left of J102's left column, level with the
# GP12-GP18 rows, so those labels are nudged up/down (least distance first,
# at most J102_LABEL_MAX_DY) until they clear them by this much.
J102_LABEL_CLEAR = 0.1
J102_LABEL_MAX_DY = 0.6  # keeps a label well inside its own 2.54mm row


def auto_orient(fp, target):
    """Rotate fp (0/90/180/270) so its pad 1 is the pad nearest target."""
    best = None
    for rot in (0, 90, 180, 270):
        fp.SetOrientationDegrees(rot)
        pad = next(p for p in fp.Pads() if p.GetNumber() == "1")
        d = (pad.GetPosition() - target).EuclideanNorm()
        if best is None or d < best[0]:
            best = (d, rot)
    fp.SetOrientationDegrees(best[1])


# Project-library footprints whose pad geometry has been corrected after the
# board was created: place.py reloads them when the board's copy drifts
# (it otherwise only moves footprints, never refreshes their pads).
# pilink-2wq: L101 land pattern; pilink-7sb: L101 is now the Abracon part.
# pilink-912: J401 signal drill 0.7 -> 0.5mm.
RESYNC = {"L101": ("Inductor_SMD_Custom", "L_Abracon_AOTA-B201610"),
          "J401": ("Connector_USB_Custom", "USB_C_Receptacle_HRO_TYPE-C-31-D-09")}


def resync(board, ref, libname, fpname):
    """Reload `ref` from the project footprint library when the board's copy
    has drifted from it. Keeps reference, value, position, rotation, side,
    the schematic link and every pad's net."""
    old = board.FindFootprintByReference(ref)
    if old is None:
        return
    lib = os.path.join(HERE, "..", "footprints", libname + ".pretty")
    new = pcbnew.FootprintLoad(lib, fpname)
    # Place the library copy exactly like the board copy, then compare the
    # pads in board coordinates (pad-relative positions of a flipped part are
    # mirrored, so comparing those would reload a B.Cu part on every run).
    # Flip first, then orientation and position: Flip() changes the
    # orientation, so setting it afterwards reproduces the old part exactly.
    # (Flip() on a footprint that is not on a board segfaults: add it first.)
    board.Add(new)
    if old.GetLayer() != new.GetLayer():
        new.Flip(new.GetPosition(), pcbnew.FLIP_DIRECTION_LEFT_RIGHT)
    new.SetOrientation(old.GetOrientation())
    new.SetPosition(old.GetPosition())
    sig = lambda f: sorted((p.GetNumber(), round(p.GetPosition().x, -3),
                            round(p.GetPosition().y, -3), p.GetSize().x,
                            p.GetSize().y, p.GetDrillSize().x,
                            p.GetDrillSize().y) for p in f.Pads())
    if sig(old) == sig(new) and str(old.GetFPID().GetLibNickname()):
        board.Remove(new)
        return
    if sorted(p.GetNumber() for p in old.Pads()) != sorted(p.GetNumber() for p in new.Pads()):
        sys.exit(f"resync {ref}: library footprint has different pad numbers")
    # keep the schematic link (path + sheet) so Update-PCB-from-Schematic
    # still pairs this footprint with its symbol
    new.SetPath(old.GetPath())
    new.SetSheetname(old.GetSheetname())
    new.SetSheetfile(old.GetSheetfile())
    new.SetFPID(pcbnew.LIB_ID(libname, fpname))
    new.SetReference(ref)
    new.SetValue(old.GetValue())
    for p in new.Pads():
        op = old.FindPadByNumber(p.GetNumber())
        if op is not None:
            p.SetNet(op.GetNet())
    for name in ("Description", "LCSC", "LCSC Part", "Datasheet", "Manufacturer"):
        if old.HasField(name):
            new.GetField(name).SetText(old.GetField(name).GetText())
    board.Remove(old)
    print(f"{ref}: reloaded from {libname}:{fpname}")


def back_silk_text(board, label, pos):
    """A B.SilkS label in the board's pin-label style (0.8mm, 0.12mm stroke,
    mirrored so it reads from the back), centred on pos."""
    t = pcbnew.PCB_TEXT(board)
    t.SetText(label)
    t.SetLayer(pcbnew.B_SilkS)
    t.SetMirrored(True)
    t.SetTextSize(pcbnew.VECTOR2I(MM(0.8), MM(0.8)))
    t.SetTextThickness(MM(0.12))
    t.SetPosition(pos)
    return t


def label_j102(board):
    """pilink-jo5: one B.SilkS label beside each J102 pad (see J102_LABEL_*)."""
    fp = board.FindFootprintByReference("J102")
    pads = list(fp.Pads())
    mid_x = sum(p.GetPosition().x for p in pads) / len(pads)
    # other copper exposed on the back (the labels' own pads are handled by
    # J102_LABEL_GAP; tented vias are under solder mask, so silk may cross)
    blockers = [p.GetBoundingBox() for f in board.GetFootprints() if f is not fp
                for p in f.Pads() if p.IsOnLayer(pcbnew.B_Cu)]
    clear = MM(J102_LABEL_CLEAR)
    step = MM(0.02)
    dys = sorted((s * i * step for i in range(int(J102_LABEL_MAX_DY / 0.02) + 1)
                  for s in (1, -1)), key=abs)
    for pad in pads:
        net = pad.GetNetname()
        label = J102_LABEL_NET.get(net) or (
            "GP" + net[4:] if net.startswith("GPIO") and net[4:].isdigit() else None)
        if label is None:
            sys.exit(f"J102 pad {pad.GetNumber()}: no silk label for net {net!r}")
        t = back_silk_text(board, label, pad.GetPosition())
        box, pb = t.GetEffectiveTextShape().BBox(), pad.GetBoundingBox()
        if pad.GetPosition().x < mid_x:   # left column: label ends left of the pad
            dx = pb.GetLeft() - MM(J102_LABEL_GAP) - box.GetRight()
        else:                             # right column: label starts right of it
            dx = pb.GetRight() + MM(J102_LABEL_GAP) - box.GetLeft()
        for dy in dys:
            b = pcbnew.BOX2I(box.GetPosition() + pcbnew.VECTOR2I(int(dx), int(dy)),
                             box.GetSize())
            b.Inflate(clear)
            if not any(b.Intersects(k) for k in blockers):
                break
        else:
            sys.exit(f"J102 pad {pad.GetNumber()}: no clear spot for its {label!r} label")
        t.Move(pcbnew.VECTOR2I(int(dx), int(dy)))
        board.Add(t)


def main():
    board = pcbnew.LoadBoard(BOARD)
    for ref, (libname, fpname) in RESYNC.items():
        resync(board, ref, libname, fpname)

    # -- design-rule minimums (JLCPCB, checked 2026-11-15; see README) -----
    ds = board.GetDesignSettings()
    ds.m_MinClearance = MM(0.127)
    ds.m_TrackMinWidth = MM(0.127)
    ds.m_ViasMinSize = MM(0.45)
    ds.m_MinThroughDrill = MM(0.2)
    ds.m_ViasMinAnnularWidth = MM(0.1)
    ds.m_HoleToHoleMin = MM(0.25)
    ds.m_HoleClearance = MM(0.2)
    ds.m_CopperEdgeClearance = MM(0.3)

    # -- outline + holes (remove earlier ones first: never duplicate) ------
    for d in list(board.GetDrawings()):
        if d.GetLayer() == pcbnew.Edge_Cuts:
            board.Remove(d)
    for fp in list(board.GetFootprints()):
        if fp.GetReference().startswith("H") and fp.GetReference()[1:].isdigit():
            board.Remove(fp)

    rect = pcbnew.PCB_SHAPE(board)
    rect.SetShape(pcbnew.SHAPE_T_RECT)
    rect.SetStart(pt(0, 0))
    rect.SetEnd(pt(BOARD_W, BOARD_H))
    rect.SetLayer(pcbnew.Edge_Cuts)
    rect.SetWidth(MM(0.1))
    board.Add(rect)

    # -- panel-shadow rectangle (documentation graphic, not a keepout rule) -
    # Drawn on User.Comments so it's a single authoritative, queryable
    # record of where the 59x42mm display-panel window sits on THIS board,
    # instead of only living in README/place.py prose that can drift out of
    # sync with each other (as the x:[27,86] vs x:[28,87] mismatch this
    # fixed did). Remove any earlier copy first so re-running this script
    # never duplicates it.
    for d in list(board.GetDrawings()):
        if d.GetLayer() == pcbnew.Cmts_User:
            board.Remove(d)
    panel = pcbnew.PCB_SHAPE(board)
    panel.SetShape(pcbnew.SHAPE_T_RECT)
    panel.SetStart(pt(PANEL["x"][0], PANEL["y"][0]))
    panel.SetEnd(pt(PANEL["x"][1], PANEL["y"][1]))
    panel.SetLayer(pcbnew.Cmts_User)
    panel.SetWidth(MM(0.1))
    board.Add(panel)

    for i, (x, y) in enumerate(HOLES, 1):
        fp = pcbnew.FOOTPRINT(board)
        fp.SetReference(f"H{i}")
        fp.SetValue("MountingHole_M2")
        fp.Reference().SetVisible(False)
        fp.Value().SetVisible(False)
        fp.SetAttributes(pcbnew.FP_BOARD_ONLY | pcbnew.FP_EXCLUDE_FROM_BOM
                         | pcbnew.FP_EXCLUDE_FROM_POS_FILES)
        pad = pcbnew.PAD(fp)
        pad.SetAttribute(pcbnew.PAD_ATTRIB_NPTH)
        pad.SetShape(pcbnew.PAD_SHAPE_CIRCLE)
        pad.SetSize(pcbnew.VECTOR2I(MM(HOLE_D), MM(HOLE_D)))
        pad.SetDrillSize(pcbnew.VECTOR2I(MM(HOLE_D), MM(HOLE_D)))
        pad.SetLayerSet(pcbnew.PAD.UnplatedHoleMask())
        fp.Add(pad)
        cy = pcbnew.PCB_SHAPE(fp)
        cy.SetShape(pcbnew.SHAPE_T_CIRCLE)
        cy.SetCenter(pcbnew.VECTOR2I(0, 0))
        cy.SetEnd(pcbnew.VECTOR2I(MM(HOLE_D / 2 + 0.6), 0))
        cy.SetLayer(pcbnew.F_CrtYd)
        cy.SetWidth(MM(0.05))
        fp.Add(cy)
        board.Add(fp)
        fp.SetPosition(pt(x, y))

    # -- footprints --------------------------------------------------------
    refs = {fp.GetReference() for fp in board.GetFootprints()}
    missing = sorted(r for r in refs if r not in P and not r.startswith("H"))
    extra = sorted(r for r in P if r not in refs)
    if missing or extra:
        sys.exit(f"placement table out of sync: unplaced={missing} unknown={extra}")

    for ref, (x, y, rot) in P.items():
        fp = board.FindFootprintByReference(ref)
        if ref in BACK_SIDE:
            # Flip once (F.Cu -> B.Cu), then set the orientation the board
            # stores for the flipped part. The `rot` column of a BACK_SIDE
            # part IS that stored B.Cu orientation (pilink-audit-a; before,
            # the column meant the pre-flip F.Cu rotation and was skipped on
            # re-runs, because re-applying it turned U201 round 180 deg,
            # pilink-hdl). Setting the absolute stored value is idempotent.
            if fp.GetLayer() == pcbnew.F_Cu:
                fp.Flip(fp.GetPosition(), pcbnew.FLIP_DIRECTION_LEFT_RIGHT)
            fp.SetOrientationDegrees(rot)
            fp.SetPosition(pt(x, y))
            continue
        fp.SetPosition(pt(x, y))
        if isinstance(rot, str):
            fx, fy = FACE[rot]
            auto_orient(fp, pt(fx, fy))
        else:
            fp.SetOrientationDegrees(rot)

    # pilink-brf: test pads carry their signal name on B.SilkS instead of
    # the TPnnn reference (which would only add silk clutter on the pads).
    for d in list(board.GetDrawings()):
        if isinstance(d, pcbnew.PCB_TEXT) and d.GetLayer() == pcbnew.B_SilkS:
            board.Remove(d)
    for ref, label, dx, dy in TP_LABELS:
        fp = board.FindFootprintByReference(ref)
        fp.Reference().SetVisible(False)
        c = fp.GetPosition()
        board.Add(back_silk_text(board, label, pcbnew.VECTOR2I(c.x + MM(dx), c.y + MM(dy))))
    label_j102(board)

    # pilink-2wq: reference-designator silk around the VREG block, set
    # absolutely so it clears L101's silk/outline and the neighbours' refs.
    for ref, (x, y, *ang) in ((r, tuple(v)) for r, v in REF_TEXT.items()):
        t = board.FindFootprintByReference(ref).Reference()
        t.SetTextAngleDegrees(ang[0] if ang else 0)
        t.SetPosition(pt(x, y))
    for ref in HIDE_REF:
        board.FindFootprintByReference(ref).Reference().SetVisible(False)

    pcbnew.SaveBoard(BOARD, board)

    # -- net classes (project file; SaveBoard has just rewritten it) -------
    with open(PROJECT) as fh:
        pro = json.load(fh)
    ns = pro["net_settings"]
    default = next(c for c in ns["classes"] if c["name"] == "Default")
    default.update(DEFAULT_CLASS)
    power = dict(default, name="Power", **POWER_CLASS)
    supply = dict(default, name="Supply", **SUPPLY_CLASS)
    ns["classes"] = [default, power, supply]
    ns["netclass_patterns"] = ([{"netclass": "Power", "pattern": n} for n in POWER_NETS]
                               + [{"netclass": "Supply", "pattern": n} for n in SUPPLY_NETS])
    with open(PROJECT, "w") as fh:
        json.dump(pro, fh, indent=2)
        fh.write("\n")
    print(f"placed {len(P)} footprints, {len(HOLES)} holes, outline {BOARD_W}x{BOARD_H}mm, "
          f"panel shadow x:{PANEL['x']} y:{PANEL['y']} on User.Comments")


if __name__ == "__main__":
    main()
