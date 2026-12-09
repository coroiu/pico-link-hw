#!/usr/bin/env python3
"""Hand pre-route of USB D+/D-, the crystal, backlight and SW101/SW102 (pilink-rqd, pilink-a8i).

Usage (from hardware/):  python3 scripts/preroute.py

Run after scripts/place.py and before scripts/route.py. Adds LOCKED tracks
and vias; route.py keeps locked wiring (exported to Freerouting as fixed
wiring) and routes everything else around it. Adapted from PR #33's
preroute.py for the current placement (J401 on B.Cu, U101 on F.Cu).
Idempotent, also on a finished (routed) board: it first deletes only its own
items -- LOCKED tracks/vias on the nets it owns -- so the router's unlocked
copper on those nets (incl. all GND routing) and zones.py's locked +3V3
stitching vias are untouched (pilink-ggt).

  * USB_DP / USB_DM: J401's data pads alternate DP/DM/DP/DM and are plated
    through, so DM is linked A7->B7 on F.Cu and DP A6->B6 on B.Cu (the two
    links cross on different layers). Since pilink-8rz/e63 each net runs on
    B.Cu from B7/B6 through U401's flow-through pad pair (ESD), north and
    then as a 45-degree parallel pair to R106/R107 (27R, B.Cu under U101),
    and from the resistor to a via at pin 66/67 (the MCU-side nets
    USB_DM_MCU / USB_DP_MCU). U401's GND and VBUS pins get their own vias.
  * U201 decoupling / EN (pilink-fvz): pin 2 -> C202 -> C201, pin 3 ->
    C203 -> R201, two GND vias, all B.Cu.
  * +3V3 trunk (pilink-yt5): 0.8mm F.Cu from U1's tab to two vias at C202,
    along the empty strip above the panel.
  * +5V F401 -> U1 (pilink-jro): 0.8mm F.Cu round the bottom of J501.
  * XIN / XOUT: out of U101's bottom edge between decoupling caps C110/C117,
    then to Y101 pad 1 / R101 pad 2 (F.Cu), ending at each pad's centre
    (pilink-xzs: XIN used to stop 0.57mm short of Y101 pad 1 and leave the
    last bit to the router). XTAL2 (R101 pad 1 -> Y101 pad 3) is
    left to the router.

Geometry is derived from the pads' actual positions, so it follows the
parts if place.py moves them, but clearances to neighbours were only
checked for the current placement. DRC is the judge.
"""
import json
import os
import sys

import pcbnew

from gnd_fanout import fan_out, check_misses

HERE = os.path.dirname(os.path.abspath(__file__))
BOARD = os.path.join(HERE, "..", "pico-link-hw.kicad_pcb")
MM = pcbnew.FromMM
W = 0.2
VIA_D, VIA_DRILL = 0.6, 0.3

XIN = "/RP2350B + Memory/XIN"
XOUT = "/RP2350B + Memory/XOUT"
# Nets whose locked tracks/vias route.py must keep (it drops all other vias).
LED_K = "Net-(J501-LED_K)"
LED_A = "Net-(D501-K)"  # backlight anode rail J501 pin 40 -> D501 pad 1
BOOT_NET = "/RP2350B + Memory/BOOTSEL_NODE"
RESET_NET = "/RP2350B + Memory/RESET_NODE"
# GND is listed only for the SW101/SW102 pad-2 escape vias (below); route.py
# keeps locked GND wiring. preroute.py removes only LOCKED items on these
# nets (its own); unlocked router GND copper is never touched.
# pilink-2wq: the QSPI cluster (SCLK, SD0-3, SS) is locked, replayed from the
# master-branch Freerouting result (scripts/qspi_routes.json, board-local mm):
# the same placement of U101/U102/U103/R102/R105, so the same copper, and no
# more run-to-run variance on these nets. PSRAM_CS is not replayed (master's
# copper for it runs under U101's body, where the VREG/DVDD escapes now need
# the room); since pilink-93a it has its own locked route over the VREG
# block (see the VREG section), and only R105's link is left to the router.
LX_NET = "/RP2350B + Memory/VREG_LX"
AVDD_NET = "/RP2350B + Memory/VREG_AVDD"
PSRAM_CS = "/RP2350B + Memory/PSRAM_CS"
GPIO41 = "GPIO41_ADC1"
QSPI_NETS = ["/RP2350B + Memory/" + n for n in
             ("QSPI_SCLK", "QSPI_SD0", "QSPI_SD1", "QSPI_SD2", "QSPI_SD3", "QSPI_SS")]
# pilink-audit-a: USB MCU-side nets (U101 <-> R106/R107), the U401 VBUS via,
# the ESP32 EN/decoupling links and the +3V3 trunk. zones.py owns the locked
# +3V3 stitching vias inside its SPREADER box and re-creates them itself.
DP_MCU = "/RP2350B + Memory/USB_DP_MCU"
DM_MCU = "/RP2350B + Memory/USB_DM_MCU"
VBUS = "/USB-C/VBUS_RAW"
ORIGIN = 100.0   # board-local (0,0) on the KiCad page; keep in sync with place.py
PREROUTE_NETS = ["USB_DP", "USB_DM", DP_MCU, DM_MCU, VBUS, "/USB-C/CC2", "+5V",
                 XIN, XOUT, LED_K, LED_A,
                 BOOT_NET, RESET_NET, "GND", "+1V1", "+3V3", "ESP32_EN",
                 LX_NET, AVDD_NET, PSRAM_CS, GPIO41,
                 "GPIO12", "GPIO13", "GPIO14", "ESP32_HCI_RXD", "ESP32_HCI_TXD",
                 "ESP32_HCI_RTS", "ESP32_HCI_CTS", "ESP32_FLASH_TXD0",
                 "ESP32_FLASH_RXD0"] + QSPI_NETS


def main():
    board = pcbnew.LoadBoard(BOARD)
    for t in list(board.GetTracks()):
        # VREG_LX (pin 63 -> L101 pad 1) is wholly this script's, so router
        # copper on it goes too: a router stub into the old, larger L101 pad
        # was left dangling when L101 changed (pilink-7sb)
        if (t.IsLocked() and t.GetNetname() in PREROUTE_NETS) or t.GetNetname() == LX_NET:
            board.Remove(t)

    def pad(ref, num):
        fp = board.FindFootprintByReference(ref)
        p = next(p for p in fp.Pads() if p.GetNumber() == num)
        return p.GetPosition().x / 1e6, p.GetPosition().y / 1e6

    def pext(ref, num):
        """(x0, y0, x1, y1) of a pad's bounding box, board page mm."""
        fp = board.FindFootprintByReference(ref)
        p = next(p for p in fp.Pads() if p.GetNumber() == num)
        bb = p.GetBoundingBox()
        return (bb.GetLeft() / 1e6, bb.GetTop() / 1e6, bb.GetRight() / 1e6, bb.GetBottom() / 1e6)

    def path(net, layer, pts, width=W):
        code = board.FindNet(net).GetNetCode()
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            if (x0, y0) == (x1, y1):
                continue
            t = pcbnew.PCB_TRACK(board)
            t.SetStart(pcbnew.VECTOR2I(MM(x0), MM(y0)))
            t.SetEnd(pcbnew.VECTOR2I(MM(x1), MM(y1)))
            t.SetWidth(MM(width))
            t.SetLayer(layer)
            t.SetNetCode(code)
            t.SetLocked(True)
            board.Add(t)

    def via(net, x, y, d=VIA_D, drill=VIA_DRILL):
        v = pcbnew.PCB_VIA(board)
        v.SetPosition(pcbnew.VECTOR2I(MM(x), MM(y)))
        v.SetWidth(MM(d))
        v.SetDrill(MM(drill))
        v.SetViaType(pcbnew.VIATYPE_THROUGH)
        v.SetNetCode(board.FindNet(net).GetNetCode())
        v.SetLocked(True)
        board.Add(v)

    F, B = pcbnew.F_Cu, pcbnew.B_Cu

    # ---- USB (pilink-8rz / pilink-e63) ----------------------------------
    # J401 -> U401 (USBLC6-2SC6, B.Cu, flow-through) -> B.Cu pair -> R106/R107
    # (27R, B.Cu under U101) -> via -> U101 pins 66/67 on F.Cu. Everything
    # between the connector and the resistors is on B.Cu, one via per line.
    a6, a7 = pad("J401", "A6"), pad("J401", "A7")   # row nearer the board edge
    b6, b7 = pad("J401", "B6"), pad("J401", "B7")   # row nearer U401
    u_dp, u_dm = pad("U101", "67"), pad("U101", "66")
    e_dp_s, e_dp_n = pad("U401", "1"), pad("U401", "6")   # I/O1 = D+
    e_dm_s, e_dm_n = pad("U401", "3"), pad("U401", "4")   # I/O2 = D-
    e_gnd, e_vbus = pad("U401", "2"), pad("U401", "5")
    r_dp1, r_dp2 = pad("R107", "1"), pad("R107", "2")
    r_dm1, r_dm2 = pad("R106", "1"), pad("R106", "2")
    assert a6[0] < a7[0] and b7[0] < b6[0] and u_dp[0] < u_dm[0], \
        "USB pre-route assumes the current J401/U101 orientation"
    assert e_dm_s[0] < e_dp_s[0] and e_dp_n[1] < e_dp_s[1] and e_gnd[1] > e_vbus[1], \
        "USB pre-route assumes U401 rot 90 on B.Cu (D- west, GND toward J401)"
    assert r_dp1[0] < r_dp2[0] and r_dm1[0] < r_dm2[0], "R106/R107 pad 1 must face west"
    k = 0.25   # short stub that makes the J401 pad-to-pad link 45 degrees
    # J401's A/B rows: DM linked A7 -> B7 on F.Cu, DP A6 -> B6 on B.Cu.
    path("USB_DM", F, [a7, (b7[0], b7[1] + k), b7])
    path("USB_DP", B, [a6, (b6[0], b6[1] + k), b6])
    # J401 B-row -> U401 south pads, straight up the I/O columns, then
    # through each pad pair (pins 3->4, 1->6 are the same internal line).
    for b_pad, s_pad, n_pad, net in ((b7, e_dm_s, e_dm_n, "USB_DM"),
                                     (b6, e_dp_s, e_dp_n, "USB_DP")):
        jog = (s_pad[0], b_pad[1] - 1.025)
        path(net, B, [b_pad, (b_pad[0], b_pad[1] - 0.625), jog, s_pad, n_pad])
    # J401 VBUS_RAW (pilink-yt5, PR #102 review). J401's VBUS columns (A4/B9
    # at the west, A9/B4 at the east) are boxed in by the GND columns, the
    # shell slots and the 0.15mm in-row pad gaps; the only ways out are the
    # 0.5mm strips between each pad row and its slot pair, which CC2 (B5)
    # also needs. Freerouting cannot use those strips (it adds 10um to every
    # clearance), so these escapes are laid by hand:
    #  * VBUS: F.Cu bar along the north strip joining both columns and on
    #    to F401 pad 2, a second F.Cu bar from the west column along the
    #    south strip to F401, and 0.3mm row-to-row links in each column.
    #  * CC2 (B5): B.Cu stub east along the north strip, past B1, to a via.
    #  * CC1 (A5) needs no help: the B.Cu south strip stays free, and the
    #    router leaves A5 diagonally between the two south slots.
    # 0.18mm in the strips (0.16mm each side), 0.4mm once past the GND column.
    b9, a4 = pad("J401", "B9"), pad("J401", "A4")
    b4, a9 = pad("J401", "B4"), pad("J401", "A9")
    b5, b1 = pad("J401", "B5"), pad("J401", "B1")
    f2 = pad("F401", "2")
    assert b9[0] == a4[0] < b4[0] == a9[0] and f2[0] < b9[0], \
        "VBUS pre-route assumes F401 west of J401 and J401 rot 0 on B.Cu"
    yn, ys = b9[1] - 0.725, a4[1] + 0.725     # strip centres
    xw = b9[0] - 1.8                           # west of the GND column
    path(VBUS, F, [b4, (b4[0], yn), (b9[0], yn), b9], width=0.18)
    path(VBUS, F, [a4, (a4[0], ys)], width=0.18)
    for y, toward in ((yn, -0.36), (ys, 0.36)):
        path(VBUS, F, [(b9[0], y), (xw, y)], width=0.18)
        path(VBUS, F, [(xw, y), (f2[0] + 0.36, y), (f2[0], f2[1] + toward), f2], width=0.4)
    path(VBUS, F, [b9, a4], width=0.3)
    path(VBUS, F, [b4, a9], width=0.3)
    # ends on a via in open board so the router has a fixed point to pick up
    # (it would not reliably reach a bare track end this close to J401)
    cc2_v = (b1[0] + 1.4, yn - 0.6)
    path("/USB-C/CC2", B, [b5, (b5[0] + 0.3, yn), (b1[0] + 0.8, yn), cc2_v], width=0.18)
    via("/USB-C/CC2", *cc2_v)
    # U401 GND (pin 2) -> via between the J401 shell slots; VBUS (pin 5) ->
    # via to F.Cu (the router takes it on to VBUS_RAW from there).
    g = (e_gnd[0], e_gnd[1] + 1.21)
    path("GND", B, [e_gnd, g])
    via("GND", *g)
    vb = (e_vbus[0], e_vbus[1] - 1.11)
    path(VBUS, B, [e_vbus, vb])
    via(VBUS, *vb)
    # pilink-uqt: C401 (100nF, ST DocID 11265 Fig. 18) on F.Cu right above
    # that via, pad 1 east; its GND pad gets a fan-out via (gnd_fanout.py)
    c401_1 = pad("C401", "1")
    assert c401_1[1] < vb[1] and abs(c401_1[0] - vb[0]) < 0.6, \
        "C401 expected just north of U401's VBUS via"
    path(VBUS, F, [vb, (c401_1[0], vb[1] - (c401_1[0] - vb[0])), c401_1], width=0.3)
    # U401 north pads -> R106/R107: north, west along two lanes 0.8mm apart,
    # then the 45-degree run NW to the resistors. D- (west at U401) is the
    # inner track of every turn, so the pair never crosses.
    # pilink-d3o: the raised USB group puts the lanes (y ~20.9 / 21.7) level
    # with the PSRAM_CS / GPIO41 B.Cu hops east of R106/R107 (y 21.0 / 21.75,
    # x ~49.8..54.1, laid below), so they cannot run straight in. They drop
    # 45 degrees SW past the hops' east end to a V bottom USB_V_DEPTH below
    # R107's stub and come back up NW on the same final diagonal lines as
    # before (the GND fan-out / plane_keepout EP_E geometry round C111/C112
    # was tuned for those). D+ keeps the right-hand side of every turn: its
    # V sits inside D-'s, 0.6mm centre to centre on the 45-degree legs (as
    # on the old diagonals). USB_V_DEPTH 3.3: the D+ SW leg passes 0.74mm
    # (centre) from the GPIO41 hop's east via and D-'s V bottom stays clear
    # of C112's fan-out via (DRC is the judge).
    dm_lane, dp_lane = e_dm_n[1] - 1.86, e_dm_n[1] - 2.66
    dp_e = (r_dp2[0] + 1.44, r_dp2[1])            # east end of R107's stub
    dm_e = (r_dm2[0] + 0.94, r_dm2[1])
    if dp_lane > dp_e[1]:
        # lanes below the resistors (J401 at y 37 until pilink-d3o)
        path("USB_DP", B, [e_dp_n, (e_dp_n[0], dp_lane + 0.5), (e_dp_n[0] - 0.5, dp_lane),
                           (dp_e[0] + (dp_lane - dp_e[1]), dp_lane), dp_e, r_dp2])
        path("USB_DM", B, [e_dm_n, (e_dm_n[0], dm_lane + 0.5), (e_dm_n[0] - 0.5, dm_lane),
                           (dm_e[0] + (dm_lane - dm_e[1]), dm_lane), dm_e, r_dm2])
    else:
        USB_V_DEPTH = 3.3
        c_dp = dp_e[0] + dp_e[1] + 2 * USB_V_DEPTH       # D+ SW leg: x + y = c_dp
        c_dm = c_dp + 0.6 * 2 ** 0.5                     # D- SW leg, 0.6mm outside it
        k_dm = dm_e[0] - dm_e[1]                         # D- NW leg: x - y = k_dm
        vb_dp = (dp_e[0] + USB_V_DEPTH, dp_e[1] + USB_V_DEPTH)
        vb_dm = ((c_dm + k_dm) / 2, (c_dm - k_dm) / 2)
        assert c_dm - dm_lane < e_dm_n[0] - 0.5 and vb_dm[1] > dm_lane, \
            "USB pre-route V assumes the lanes reach the hops' east end before turning"
        path("USB_DP", B, [e_dp_n, (e_dp_n[0], dp_lane + 0.5), (e_dp_n[0] - 0.5, dp_lane),
                           (c_dp - dp_lane, dp_lane), vb_dp, dp_e, r_dp2])
        path("USB_DM", B, [e_dm_n, (e_dm_n[0], dm_lane + 0.5), (e_dm_n[0] - 0.5, dm_lane),
                           (c_dm - dm_lane, dm_lane), vb_dm, dm_e, r_dm2])
    # U101 end: DP drops through a via right below pin 67 and runs B.Cu to
    # R107; DM jogs right under the body on F.Cu (crossing over DP's B.Cu
    # stub) to a via beside R106, so DP stays the north-east track.
    v_dp = (u_dp[0], u_dp[1] + 1.1)
    path(DP_MCU, F, [u_dp, v_dp])
    via(DP_MCU, *v_dp)
    path(DP_MCU, B, [v_dp, r_dp1])
    v_dm = (u_dm[0] + 0.5, r_dm1[1])
    path(DM_MCU, F, [u_dm, (u_dm[0], u_dm[1] + 0.6), (u_dm[0] + 0.5, u_dm[1] + 1.1), v_dm])
    via(DM_MCU, *v_dm)
    path(DM_MCU, B, [v_dm, r_dm1])

    # ---- ESP32 decoupling / EN (pilink-fvz) --------------------------------
    # B.Cu, right edge of U201: pin 2 -> C202 -> C201, pin 3 -> C203 -> R201,
    # two GND vias. R201/R202's +3V3 ends (pull-up current only) are left to
    # the router.
    p2, p3 = pad("U201", "2"), pad("U201", "3")
    c202_1, c202_2 = pad("C202", "1"), pad("C202", "2")
    c201_1, c201_2 = pad("C201", "1"), pad("C201", "2")
    c203_1, c203_2 = pad("C203", "1"), pad("C203", "2")
    r201_2 = pad("R201", "2")
    assert c201_1[0] < c201_2[0] and abs(c201_1[1] - c201_2[1]) < 0.01, \
        "C201 expected horizontal, pad 1 west"
    path("+3V3", B, [p2, c202_1, (c202_1[0], c201_1[1]), c201_1], width=0.5)
    path("ESP32_EN", B, [p3, c203_1, r201_2], width=0.3)
    g1 = (c202_2[0] + 0.52, c202_2[1] + 0.79)
    g2 = (c201_2[0], c201_2[1] + 1.35)
    path("GND", B, [c202_2, g1, c203_2], width=0.4)
    path("GND", B, [c201_2, g2], width=0.4)
    via("GND", *g1)
    via("GND", *g2)

    # ---- +3V3 trunk U1 -> U201 (pilink-yt5) -------------------------------
    # 0.8mm F.Cu along the empty strip above the panel/RP2350B cluster (under
    # the SW101/SW102 strip, over the antenna keepout's lower edge), from U1's
    # tab to two vias beside C202/C201. Replaces the router's ~200 mOhm
    # 0.2mm path; the router still feeds every other +3V3 load.
    # U1 has two pads numbered "2" (leg and tab): use the tab (the larger)
    tab = max((p for p in board.FindFootprintByReference("U1").Pads()
               if p.GetNumber() == "2"), key=lambda p: p.GetSize().x * p.GetSize().y)
    tx, ty = tab.GetPosition().x / 1e6, tab.GetPosition().y / 1e6
    v3a = (c202_1[0], c202_1[1] - 1.01)       # both on C202 pad 1's vertical
    v3b = (c202_1[0], c202_1[1] - 1.91)       # +3V3 link to C201
    y1, y2 = ORIGIN + 6.0, ORIGIN + 4.0     # corridor y, board-local 6.0 / 4.0
    y_trunk = y1                            # (y1 is reused below; J102 taps this)
    # (pilink-ogk: a vertex at J102's x, so J102's +3V3 stub, below, ends on
    # a track end rather than mid-segment)
    path("+3V3", F, [(tx, ty - 1.4), (tx, y1), (pad("J102", "1")[0], y1),
                     (ORIGIN + 55.0, y1), (ORIGIN + 57.0, y2),
                     (v3a[0] - 0.55, y2), v3a, v3b], width=0.8)
    via("+3V3", *v3a)
    via("+3V3", *v3b)

    # ---- crystal --------------------------------------------------------
    xin, xout = pad("U101", "30"), pad("U101", "31")
    y_xin, r_xout = pad("Y101", "1"), pad("R101", "2")
    # XIN and XOUT both drop through the 0.8mm gap between decoupling caps
    # C110/C117 (GND pads at y~131.7) before turning towards their parts.
    # (the 0.1mm jog right keeps XIN 0.2mm off Y101's GND pad 4, below the
    # point where XOUT has already turned away from XIN)
    xr = xin[0] + 0.1
    path(XIN, F, [xin, (xin[0], 133.4), (xr, 133.5), (xr, y_xin[1] - 1.0),
                  (xr - 0.6, y_xin[1] - 0.4), y_xin])
    path(XOUT, F, [xout, (xout[0], r_xout[1] - 0.96),
                   (xout[0] + 0.93, r_xout[1] - 0.03), r_xout])

    # ---- backlight feedback (pilink-4qc, pilink-jro, pilink-d3o) ----------
    # J501 pin 39 (LED_K) -> R501 pad 2 (the FB divider) and pin 40 (LED_A)
    # -> C502 / D501 pad 1 / U501 pin 5. Freerouting, left alone, looped
    # LED_K through B.Cu and failed backlight_sw_vs_fb (>=1.2mm from
    # Net-(D501-A)), so both nets are laid here. Since pilink-d3o the cluster
    # sits above the raised USB group, unturned (place.py BOOST_DXY): R501 at
    # its bottom, just up and right of pins 39/40, the switching node (L501,
    # D501 A, U501 SW) at its top-west, C502 / D501 K / U501 OV on its east.
    #  * LED_K leaves pin 39's inner end and wraps over pin 40 (the same
    #    wrap as before, relative to pin 39), then runs 45 degrees up and
    #    level into R501 pad 2 from the west, under L501 (the pilink-jro
    #    shape). U501 pin 3 -> R501 is left to the router (short).
    #  * LED_A runs east from pin 40 under R501 and C401's north side, up
    #    the cluster's east side and 45 degrees into C502 pad 2; D501 pad 1
    #    links straight across to C502 pad 2.
    #  * U501 pin 5 (OV) -> D501 pad 1, east of U501's pin 6: the old link,
    #    turned with the cluster.
    j39, j40 = pad("J501", "39"), pad("J501", "40")
    r501_2 = pad("R501", "2")
    c502_2, d501_1, u501_5 = pad("C502", "2"), pad("D501", "1"), pad("U501", "5")
    wrap = [(0.0, 0.0), (-0.8, 0.0), (-1.03, -0.23), (-1.03, -0.78), (-0.85, -0.97), (0.95, -0.97)]
    led = [(j39[0] + dx, j39[1] + dy) for dx, dy in wrap]
    kx, ky = led[-1]
    yk = r501_2[1]
    assert j40[1] < j39[1] and yk < ky and kx + (ky - yk) < r501_2[0] - 0.5, \
        "LED_K pre-route assumes J501 pin 40 above pin 39 and R501 up and right of them"
    led += [(kx + (ky - yk), yk), r501_2]
    path(LED_K, F, led)
    xa = c502_2[0] - 1.05         # LED_A's column up the cluster's east side
    assert (j40[1] > pext("R501", "2")[3] + 0.5 and max(pext("U501", "5")[2], pext("D501", "1")[2]) < xa - 0.6
            and abs(d501_1[1] - c502_2[1]) < 0.01 and d501_1[0] < c502_2[0]), \
        "LED_A pre-route assumes R501 above pin 40 and C502 east of D501 / U501, level with D501"
    path(LED_A, F, [j40, (xa, j40[1]), (xa, c502_2[1] + 1.05), c502_2])
    path(LED_A, F, [d501_1, c502_2])
    ku = [(0.0, 0.0), (0.31, 0.0), (0.93, -0.62), (0.93, -2.58)]
    assert abs(u501_5[0] + 0.51 - d501_1[0]) < 0.01 and abs(u501_5[1] - 3.0 - d501_1[1]) < 0.01, \
        "U501 pin 5 -> D501 link assumes the unturned boost cluster geometry"
    path(LED_A, F, [(u501_5[0] + dx, u501_5[1] + dy) for dx, dy in ku] + [d501_1])
    # ---- SW101 / SW102 BOOTSEL / RESET (pilink-a8i) ------------------------
    # The Alps SKRTLAE010 no-copper area (sw_keepout.py) boxes in pad 2 (GND)
    # and both pad-1 lands on F.Cu, so Freerouting cannot reach them and
    # leaves them unconnected. Same shape the retired sw_reroute.py used:
    #  * GND pad 2: stub up to a via above the switch (B.Cu GND pour).
    #  * pad-1 lands: a via beside each, tied by a B.Cu bar at pad level,
    #    a B.Cu trunk down to a via next to the pull-up's pad 2, then a short
    #    F.Cu stub to that pad.
    for sw_ref, r_ref, net in (("SW101", "R102", BOOT_NET),
                               ("SW102", "R103", RESET_NET)):
        sw = board.FindFootprintByReference(sw_ref)
        assert sw.GetOrientationDegrees() == 0 and sw.GetLayer() == F, \
            "SW pre-route assumes SW101/SW102 unrotated on F.Cu"
        cx, cy = sw.GetPosition().x / 1e6, sw.GetPosition().y / 1e6
        rx, ry = pad(r_ref, "2")
        g_via = (cx, cy - 2.05)
        v_l, v_r = (cx - 2.2, cy - 1.2), (cx + 2.2, cy - 1.2)
        v_low = (cx, ry - 1.1)
        path("GND", F, [(cx, cy - 0.9), g_via])
        via("GND", *g_via)
        for v, px in ((v_l, cx - 1.225), (v_r, cx + 1.225)):
            path(net, F, [(px, v[1]), v])
            via(net, *v)
        path(net, B, [v_l, (cx, v_l[1]), v_r])
        path(net, B, [(cx, v_l[1]), v_low])
        via(net, *v_low)
        path(net, F, [v_low, (rx, ry)])

    # ---- VREG (pilink-2x7: RP2350 DS 6.3.8.1 / Fig. 26) --------------------
    # Top-row pins, west to east: 65 FB, 64 VIN, 63 LX, 62 PGND, 61 AVDD.
    # place.py stacks C103 (C_IN) and C104 (C_OUT) right above the pins,
    # each straddling the LX column with its west pad over VIN/FB (+3V3 /
    # +1V1) and its east pad over PGND, and L101 above them with its LX pad
    # (pad 1) at the bottom and its polarity-dot pad (pad 2, +1V1) at the
    # top (pilink-7sb). Then, all on F.Cu:
    #  * C_IN loop: VIN pin -> C103.1 and PGND pin -> C103.2, each a straight
    #    0.5mm stub, so the hot loop VIN -> C_IN -> PGND is ~1mm long.
    #  * LX: pin 63 straight up between C103's and C104's pads (a 0.15mm
    #    neck, DRU rule vreg_lx_neck) into L101 pad 1, no via.
    #  * High-current ground island: PGND pin + C103.2 + C104.2, joined to
    #    the B.Cu plane at ONE point by two adjacent vias;
    #    plane_keepout.py keeps the GND pour off the island, so nothing else
    #    reaches it. C105 (C_FILT) has its own via (gnd_fanout.py).
    #  * VREG_FB: pin 65 -> C104.1 (C_OUT's output pad), its own 0.15mm
    #    trace, no via, no load on it.
    #  * +1V1 out: L101 pad 2 -> C104.1 down L101's west side (the C_OUT
    #    node). DVDD leaves from that node by a separate trace: east over
    #    L101, down to C118 / pin 51; pin 51's inner end then feeds an F.Cu
    #    ring under the package to pins 10 and 32 (between the pin ring and
    #    the exposed pad), so +1V1 needs no B.Cu at all.
    #  * VIN supply: C103.1 is boxed in by FB, C104 and LX, so VREG_VIN takes
    #    its +3V3 from pin 60 by a short F.Cu link under the package (pin
    #    inner ends).
    #  * AVDD: pin 61 -> C105.1 (C_FILT) directly (~1.6mm), R104 (33R) just
    #    above it.
    x61, y61 = pad("U101", "61")
    x62, y62 = pad("U101", "62")
    x63, y63 = pad("U101", "63")
    x64, y64 = pad("U101", "64")
    x65, y65 = pad("U101", "65")
    yo = pext("U101", "63")[1]        # outer end of the top-row pads
    yi = pext("U101", "63")[3]        # inner end
    c3_1, c3_2 = pad("C103", "1"), pad("C103", "2")
    c4_1, c4_2 = pad("C104", "1"), pad("C104", "2")
    l1, l2 = pad("L101", "1"), pad("L101", "2")
    r4_1, r4_2 = pad("R104", "1"), pad("R104", "2")
    c5_1 = pad("C105", "1")
    assert c3_1[0] < x63 < c3_2[0] and c4_1[0] < x63 < c4_2[0], \
        "VREG pre-route assumes C103/C104 straddle the VREG_LX column"
    assert c4_1[1] < c3_1[1] < yo and l1[1] < c4_1[1] and l2[1] < l1[1], \
        "VREG pre-route assumes pins -> C103 -> C104 -> L101 (pad 1 low) going up"
    assert r4_2[0] < r4_1[0] and abs(r4_2[0] - c5_1[0]) < 0.1, \
        "VREG pre-route assumes R104 pad 2 (AVDD) west, above C105 pad 1"
    # C_IN loop and the PGND island
    path("+3V3", F, [(x64, y64), (x64, c3_1[1])], width=0.22)
    path("GND", F, [(x62, y62), (x62, c3_2[1])], width=0.22)
    path("GND", F, [c3_2, c4_2], width=0.4)
    xv = c3_2[0] + 0.82
    for yv in (c4_2[1] + 0.12, c3_2[1] - 0.15):
        path("GND", F, [(c3_2[0], yv), (xv, yv)], width=0.4)
        via("GND", xv, yv)
    # LX: neck between the cap pads, 0.4mm once clear of C104
    c4_top = pext("C104", "1")[1]
    yw = c4_top - 0.37
    path(LX_NET, F, [(x63, y63), (x63, yw)], width=0.15)
    path(LX_NET, F, [(x63, yw), (x63, l1[1])], width=0.4)
    # FB: its own trace into C_OUT's output pad
    path("+1V1", F, [(x65, y65), (x65, yo), (x65 - 0.3, yo - 0.3),
                     (x65 - 0.3, c4_1[1]), c4_1], width=0.15)
    # +1V1: L101 pad 2 -> C104.1 down L101's west side
    l2_top = pext("L101", "2")[1]
    l1_bot = pext("L101", "1")[3]
    ytop = l2_top - 0.37
    # west of L101: 0.45mm from the LX pad's edge (pilink-7sb; the same x
    # as the DMBJ part's run, which clears C115's GND via and QSPI_SCLK)
    xw = pext("L101", "1")[0] - 0.65
    ylink = l1_bot + 0.365
    path("+1V1", F, [l2, (l2[0], ytop), (xw, ytop), (xw, ylink)], width=0.4)
    path("+1V1", F, [(xw, ylink), (c4_1[0], ylink), c4_1], width=0.3)
    # DVDD: from L101 pad 2's node east over L101, down beside C113, west
    # between C113 and C118 into C118 (4.7uF; DS: a second VOUT cap away
    # from LX/C_OUT), and from C118 onto pin 51. (Entering C118 from above
    # leaves pin 50, +3V3, its way out east under it.)
    c113_2, c118_1 = pad("C113", "2"), pad("C118", "1")
    x51, y51 = pad("U101", "51")
    x_dv = c113_2[0] + 0.82
    y_dv = pext("C118", "1")[1] - 0.64
    x51o = pext("U101", "51")[2]               # outer end of pin 51
    path("+1V1", F, [(l2[0], ytop), (x_dv, ytop), (x_dv, y_dv), (c118_1[0], y_dv), c118_1], width=0.4)
    path("+1V1", F, [c118_1, (x51o + 0.9, y51), (x51o + 0.3, y51)], width=0.25)
    path("+1V1", F, [(x51o + 0.3, y51), (x51, y51)], width=0.2)
    tp = pad("TP101", "1")
    vtp = (tp[0] - 0.95, tp[1])
    if ytop > tp[1]:
        # the DVDD run turns down below the TP101 link's level (pilink-7sb:
        # the smaller L101 sits lower): 45 degrees up from its corner
        path("+1V1", F, [(x_dv, ytop), (x_dv + (ytop - tp[1]), tp[1]), vtp], width=0.4)
    else:
        path("+1V1", F, [(x_dv, tp[1]), vtp], width=0.4)
    via("+1V1", *vtp)
    path("+1V1", B, [vtp, tp], width=0.4)
    # +1V1 ring under the package: pin 51 inner end -> pins 32 and 10
    x10, y10 = pad("U101", "10")
    x32, y32 = pad("U101", "32")
    x51i = pext("U101", "51")[0]
    x10i = pext("U101", "10")[2]
    y32i = pext("U101", "32")[1]
    epb = board.FindFootprintByReference("U101")
    eps = [p.GetBoundingBox() for p in epb.Pads() if p.GetNumber() == "81"]
    ep_x0 = min(b.GetLeft() for b in eps) / 1e6
    ep_x1 = max(b.GetRight() for b in eps) / 1e6
    ep_y1 = max(b.GetBottom() for b in eps) / 1e6
    xr_e = (ep_x1 + x51i) / 2 - 0.1           # ring, east leg
    xr_w = (ep_x0 + x10i) / 2                 # ring, west leg
    yr_s = (ep_y1 + y32i) / 2 - 0.3           # ring, south leg
    path("+1V1", F, [(x51, y51), (x51i - 0.6, y51)], width=0.2)
    path("+1V1", F, [(x51i - 0.6, y51), (xr_e, y51), (xr_e, yr_s), (xr_w, yr_s),
                     (xr_w, y10), (x10i + 0.2, y10)], width=0.3)
    path("+1V1", F, [(x10i + 0.2, y10), (x10, y10)], width=0.2)
    path("+1V1", F, [(x32, yr_s), (x32, y32i - 0.2)], width=0.3)
    path("+1V1", F, [(x32, y32i - 0.2), (x32, y32)], width=0.2)
    # the other two DVDD caps, straight onto their pins
    c116_1, c117_1 = pad("C116", "1"), pad("C117", "1")
    x10o = pext("U101", "10")[0]
    y32o = pext("U101", "32")[3]
    path("+1V1", F, [c116_1, (x10o - 0.2, y10)], width=0.3)
    path("+1V1", F, [(x10o - 0.2, y10), (x10, y10)], width=0.2)
    path("+1V1", F, [c117_1, (c117_1[0], c117_1[1] - 0.5), (x32, y32o + 0.4)], width=0.3)
    path("+1V1", F, [(x32, y32o + 0.4), (x32, y32)], width=0.2)
    # VREG_VIN supply: pin 64 inner end -> pin 60 (+3V3) under the package
    x60, y60 = pad("U101", "60")
    x60i = pext("U101", "60")[0]
    yl = yi + 0.36
    path("+3V3", F, [(x64, y64), (x64, yl), (x60i - 0.31, yl), (x60i, y60)], width=0.25)
    path("+3V3", F, [(x60i, y60), (x60, y60)], width=0.2)
    # The DVDD run boxes in pins 52..60 on F.Cu (any F.Cu path from the VREG
    # node to a +1V1 pin does). Of those only PSRAM_CS (58) and GPIO41 (52)
    # have to get out: each drops through a via right beside the pins and
    # crosses under the caps column and the DVDD run on B.Cu to a via east
    # of it (~3.5mm of B.Cu each), where the router picks it up. Their
    # lanes stay north of the USB pair's B.Cu diagonal.
    x58o = pext("U101", "58")[2]
    x58, y58 = pad("U101", "58")
    x52, y52 = pad("U101", "52")
    xe = x_dv + 0.85
    v_cs = (x58o + 0.55, y58)
    v_41 = (x58o + 1.01, y58 + 0.75)
    path(PSRAM_CS, F, [(x58, y58), v_cs])
    via(PSRAM_CS, *v_cs)
    path(PSRAM_CS, B, [v_cs, (xe, v_cs[1])])
    via(PSRAM_CS, xe, v_cs[1])
    path(GPIO41, F, [(x52, y52), (x58o + 0.15, y52), (x58o + 0.56, y52 - 0.4),
                     (x58o + 0.56, v_41[1] + 0.4), v_41])
    via(GPIO41, *v_41)
    path(GPIO41, B, [v_41, (xe + 0.45, v_41[1])])
    via(GPIO41, xe + 0.45, v_41[1])
    # PSRAM_CS on to U103 (pilink-93a), locked, ~33mm: from the hop's east
    # via up F.Cu east of the DVDD run (round TP101's +1V1 via), west on
    # F.Cu over the VREG block (north of the +1V1 run, south of R102/R103),
    # then one short B.Cu hop under QSPI_SCLK into U103 pin 1. Left to the
    # router it ran on B.Cu under pins 61-70 (cutting the B.Cu under the
    # regulator off from the EP's) or, with that strip kept out
    # (plane_keepout VREG_PINS_B), under the exposed pad or ~70mm round the
    # west side, and it was the net most often left unrouted. On F.Cu it
    # stays out of the B.Cu lanes the ESP32 UART nets take east (a B.Cu run
    # here boxed U103's GND vias in on every trial). R105 (its pull-up)
    # stays with the router.
    u3_1 = pad("U103", "1")
    x_cs = tp[0] - 0.25                        # east of TP101's +1V1 via
    y_cs = tp[1] - 2.1                         # F.Cu run over the VREG block
    v_a = (u3_1[0] + 1.93, y_cs)               # east of QSPI_SCLK, north of C121
    v_w = (u3_1[0] - 0.8, u3_1[1] - 1.98)      # inside SCLK's hook, north-west of U103 pin 1
    path(PSRAM_CS, F, [(xe, v_cs[1]), (xe, tp[1] + 3.4), (x_cs, tp[1] + 1.0),
                       (x_cs, y_cs + 1.1), (x_cs - 1.1, y_cs), v_a])
    via(PSRAM_CS, *v_a)
    path(PSRAM_CS, B, [v_a, (v_w[0] + (v_w[1] - y_cs), y_cs), v_w])
    via(PSRAM_CS, *v_w)
    path(PSRAM_CS, F, [v_w, (u3_1[0] - 0.39, v_w[1] + 0.41), (u3_1[0] - 0.39, u3_1[1] - 0.4), u3_1])

    # AVDD: pin 61 -> C105.1 (C_FILT), R104.2 -> C105.1
    path(AVDD_NET, F, [(x61, y61), (x61, yo), (x61 + 0.3, yo - 0.3),
                       (c5_1[0], yo - 0.3), c5_1], width=0.2)
    path(AVDD_NET, F, [r4_2, c5_1], width=0.25)
    # R104's +3V3 end: the DVDD run, L101 and the pins box it in on F.Cu,
    # and the B.Cu under the block is plane (plane_keepout.py), so the
    # router can only rarely get it out. Take it straight down past C105's
    # east end into C113.1 (+3V3, the pin 60 decoupler just below).
    c113_1 = pad("C113", "1")
    path("+3V3", F, [r4_1, (c113_1[0], r4_1[1]), c113_1], width=0.25)

    # ---- +3V3 branch to the backlight boost (pilink-e4b, pilink-jro) -------
    # The router fed U501/L501 through ~35mm of 0.2mm track, ~149 mOhm from
    # U1, so the boost gets a locked branch off the trunk: 0.8mm straight
    # down from it into L501 pad 2 (+3V3, the cluster's west pad since
    # pilink-d3o), and a 0.6mm tee east from it, over C501's GND pad and
    # into C501 pad 2 from above. C501.2 -> U501.6 stays with the router and
    # widen.py.
    l5_2 = pad("L501", "2")
    c501_2 = pad("C501", "2")
    y_c = min(pext("C501", "1")[1], pext("C501", "2")[1]) - 0.6   # 0.6mm track 0.3mm above C501
    assert (l5_2[0] < c501_2[0] - 1.0 and l5_2[0] < v3a[0] - 0.55 and y2 < y_c - 0.6
            and y_c < pext("L501", "2")[1] - 0.6), \
        "+3V3 boost branch assumes L501 pad 2 under the trunk, C501 east of it and above L501"
    path("+3V3", F, [(l5_2[0], y2), l5_2], width=0.8)
    path("+3V3", F, [(l5_2[0], y_c), (c501_2[0] - 0.6, y_c), (c501_2[0], y_c + 0.6), c501_2],
         width=0.6)
    # ---- +5V F401 -> U1 (pilink-jro) ----------------------------------------
    # The whole board's input current (0.8mm, Supply class). Before pilink-jro
    # the router ran it on F.Cu west from F401 along y 39.7 and diagonally up
    # to U1. J501 now stands between F401 and U1 (x 53..60, y 20.5..45.7), so
    # left to the router +5V crossed under J501 on B.Cu, in the lane the
    # button GPIOs and J501's display GPIOs need. Locked here on F.Cu
    # instead: F401 pad 1 straight down into D401 pad 1 (the TVS), 45 degrees
    # past D401's GND pad on its east side, down to the board's bottom strip
    # under J501, west along it at y 48.9 (close enough to the edge that no
    # GND sliver is left under it), 45 degrees up to the old route's corner
    # (31, 39.7) and from there the old route unchanged: the long diagonal to
    # x 10.85, up into U1 pin 3, on to C1, and a via at (10.85, 15.7) down to
    # TP1 on B.Cu.
    f1, d1 = pad("F401", "1"), pad("D401", "1")
    u1_3, c1_2, tp1 = pad("U1", "3"), pad("C1", "2"), pad("TP1", "1")
    d2_x1 = pext("D401", "2")[2]
    assert abs(f1[0] - d1[0]) < 0.05 and d1[1] > f1[1] and abs(u1_3[1] - c1_2[1] - 2.3) < 0.05, \
        "+5V pre-route assumes D401 pad 1 under F401 pad 1 and C1 left of U1"
    x5 = d2_x1 + 1.14                           # 0.74mm clear of D401's GND pad
    y5 = ORIGIN + 48.9
    xc, yc = ORIGIN + 31.0, ORIGIN + 39.7       # the pre-pilink-jro route's corner
    path("+5V", F, [f1, d1, (x5, d1[1] + (x5 - d1[0])), (x5, y5), (xc + (y5 - yc), y5), (xc, yc),
                    (u1_3[0], yc - (xc - u1_3[0])), (u1_3[0], ORIGIN + 15.7), u1_3,
                    (c1_2[0] + 2.25, u1_3[1]), c1_2], width=0.8)
    via("+5V", u1_3[0], ORIGIN + 15.7, 0.8, 0.4)   # Supply-class via
    path("+5V", B, [(u1_3[0], ORIGIN + 15.7), (tp1[0] + 0.6, tp1[1]), tp1], width=0.8)

    # ---- QSPI cluster replay (pilink-2wq) ----------------------------------
    # --no-qspi leaves the QSPI nets to the router; capture_qspi.py then
    # writes a routed result back into qspi_routes.json (how the replay is
    # refreshed when the copper around it changes, pilink-r1h).
    with open(os.path.join(HERE, "qspi_routes.json")) as fh:
        qspi = {} if "--no-qspi" in sys.argv else json.load(fh)
    for short, d in qspi.items():
        net = "/RP2350B + Memory/" + short
        for lay, x0, y0, x1, y1, w in d["tracks"]:
            path(net, F if lay == "F" else B,
                 [(x0 + 100.0, y0 + 100.0), (x1 + 100.0, y1 + 100.0)], width=w)
        for x, y in d["vias"]:
            via(net, x + 100.0, y + 100.0)

    # ---- GPIO12-14 escape toward J102 (pilink-ogk) --------------------------
    # U101's west decoupler column (C116 / C107, pads x 36.04..37.56) leaves
    # one F.Cu gap, between C116 and C107, for pins 11-13 (GPIO12-14). Left
    # to itself Freerouting ran GPIO15/17 through that gap first and boxed
    # GPIO12-14 in (most finished attempts). So the three get the gap:
    # straight west from the pins, a shallow parallel jog (+0.18 over 0.5mm,
    # keeping >= 0.15mm between the lanes and off the +1V1 run at y 23.8)
    # into lanes 0.4mm apart, then each ends in a via west of the column,
    # staggered so the other lanes pass it, where the router picks it up.
    # V12 stays >= 0.6 south of the QSPI_SD2 B.Cu run (y 23.5).
    c116g, c107g = pext("C116", "2"), pext("C107", "2")
    xw = c116g[0]                          # caps' west edge
    lane0 = c116g[3] + 0.27                # 0.17 below C116's pads
    ogk = []
    for k, (num, net) in enumerate((("11", "GPIO12"), ("12", "GPIO13"), ("13", "GPIO14"))):
        xp, yp = pad("U101", num)
        ogk.append((net, xp, yp, lane0 + 0.4 * k))
    assert abs(ogk[0][3] - ogk[0][2] - 0.18) < 0.01 and ogk[2][3] + 0.1 + 0.2 <= c107g[1], \
        "GPIO12-14 escape assumes the current U101 / C116 / C107 positions"
    x_jog = pext("U101", "11")[0] - 0.11   # jog starts just west of the pads
    # (lane end x, via dx, via dy) per lane, from the caps' west edge
    ends = [(xw - 0.44, -0.30, -0.30), (xw - 1.09, -0.30, 0.30), (xw - 0.29, -0.30, 0.30)]
    for (net, xp, yp, yl), (xe, vdx, vdy) in zip(ogk, ends):
        v = (xe + vdx, yl + vdy)
        path(net, F, [(xp, yp), (x_jog, yp), (x_jog - 0.5, yl), (xe, yl), v])
        via(net, *v)
    # J102's +3V3 pins (1 top, 11 bottom), locked: left to the router, they
    # were fed from C106 / U101 pin 5 across U101's north-west corner and the
    # B.Cu diagonals the ESP32 UART nets need (ESP32_HCI_TXD then failed).
    # Instead pin 11 takes
    # +3V3 from R304.1 (the encoder pull-up, on the +3V3 run south of C119)
    # under J102's GND pin 12, and pin 1 from pin 11 up the west side of the
    # header, between its pads (0.4mm) and SW303's switch pads (0.9mm).
    j1, j11, r304 = pad("J102", "1"), pad("J102", "11"), pad("R304", "1")
    j12 = pext("J102", "12")
    xw3 = pext("J102", "1")[0] - 0.55
    yb = j11[1] + 1.3
    assert j1[0] == j11[0] and r304[0] > j12[2] + 2 and yb > r304[1] and j12[3] + 0.3 <= yb, \
        "J102 +3V3 pre-route assumes the current J102 / R304 positions"
    path("+3V3", F, [r304, (r304[0] - (yb - r304[1]), yb), (j11[0] + 1.3, yb), j11], width=0.3)
    path("+3V3", F, [j11, (xw3, j11[1] - (j11[0] - xw3)), (xw3, j1[1] + (j1[0] - xw3)), j1],
         width=0.3)
    # ... and pin 1 straight up into the locked 0.8mm +3V3 trunk (y 6.0
    # board, U1 -> U201, above), so the router sees J102's +3V3 already
    # joined and doesn't run another feed across the ESP32 diagonals.
    assert y_trunk < j1[1] - 5
    path("+3V3", F, [j1, (j1[0], y_trunk)], width=0.3)
    # U101 pin 5 (+3V3, with C106) used to get its +3V3 from the south-west,
    # through the corridor west of the caps that the GPIO12-14 vias now
    # fill; the router then fed it from the north-west, across the ESP32
    # UART escapes, or from J102. Tie it to pin 76 (+3V3, top row) inside
    # the pin ring instead: east along pin 5's row, north on pin 76's
    # column (0.165mm off pins 4 and 77), clear of the EP.
    # East of the pads the row drops 0.15mm so it passes the ESP32_HCI_CTS
    # via (below) with 0.18mm to spare.
    p5, p76 = pad("U101", "5"), pad("U101", "76")
    assert pext("U101", "76")[3] < p5[1] - 2 and p5[0] < p76[0] < p5[0] + 3
    path("+3V3", F, [p5, (p5[0] + 0.65, p5[1]), (p5[0] + 0.8, p5[1] + 0.15),
                     (p76[0], p5[1] + 0.15), p76], width=0.25)

    # ---- ESP32 UART escapes from U101's north-west corner (pilink-ogk) ------
    # GPIO4-7 (HCI) and GPIO0/1 (ROM UART) leave U101 across the corner the
    # +3V3 feeds also want; with J102 on the west side the router lost one
    # of them on most attempts. Their escapes are locked here as master's
    # accepted routing (pilink-d3o, seed 209) laid them: HCI RXD north on
    # F.Cu to a via; RTS on F.Cu north-west to a via under U102; TXD, CTS
    # and FLASH_TXD0 through a via each, then three parallel B.Cu diagonals
    # under the QSPI cluster up to x ~32.3-33.1, y ~12.2-12.5 and back
    # north-east under U102 to x 40 (RXD and RTS: their B.Cu runs east to
    # x ~44), where the router picks them up. Board-local mm, valid for U101
    # at (44, 24).
    p1 = pad("U101", "1")
    assert abs(p1[0] - ORIGIN - 39.1) < 0.005 and abs(p1[1] - ORIGIN - 20.2) < 0.005, \
        "ESP32 escapes assume U101 at (44, 24)"
    o = ORIGIN
    esc = [("ESP32_HCI_RXD", [(F, [(39.1, 20.2), (39.1, 17.43)]),
                              (B, [(39.1, 17.43), (41.43, 17.43), (44.25, 14.62), (44.25, 13.87)])],
            [(39.1, 17.43)]),
           ("ESP32_HCI_TXD", [(F, [(39.1, 20.6), (39.57, 20.6), (39.97, 20.21), (39.97, 20.03)]),
                              (B, [(39.97, 20.03), (37.96, 20.03), (33.06, 15.13), (33.06, 12.49),
                                   (36.6, 8.95), (40.0, 8.95)])],
            [(39.97, 20.03)]),
           ("ESP32_HCI_RTS", [(F, [(39.1, 21.0), (38.64, 21.0), (35.52, 17.89), (35.52, 16.93),
                                   (37.86, 14.59)]),
                              (B, [(37.86, 14.59), (38.97, 13.48), (44.1, 13.48)])],
            [(37.86, 14.59)]),
           ("ESP32_HCI_CTS", [(F, [(39.1, 21.4), (39.85, 21.4), (40.0, 21.25)]),
                              (B, [(40.0, 21.25), (38.15, 21.25), (32.33, 15.43), (32.33, 12.18),
                                   (36.83, 7.68), (40.0, 7.68)])],
            [(40.0, 21.25)]),
           ("ESP32_FLASH_TXD0", [(F, [(41.0, 19.1), (41.0, 20.64)]),
                                 (B, [(41.0, 20.64), (38.05, 20.64), (32.69, 15.28), (32.69, 12.33),
                                      (36.98, 8.05), (40.0, 8.05)])],
            [(41.0, 20.64)]),
           ("ESP32_FLASH_RXD0", [(F, [(41.4, 19.1), (41.4, 18.65), (40.94, 18.19), (40.07, 18.19)]),
                                 (B, [(40.07, 18.19), (41.19, 18.19), (44.63, 14.74), (44.63, 14.02)])],
            [(40.07, 18.19)]),
           # R105 (PSRAM_CS pull-up) to the locked PSRAM_CS hop via at (40.27, 10.97),
           # threading the same bundle
           (PSRAM_CS, [(F, [(40.01, 16.6), (39.38, 15.97), (37.46, 15.97), (36.09, 17.34)]),
                       (B, [(36.09, 17.34), (33.43, 14.68), (33.43, 12.66), (35.12, 10.97),
                            (40.27, 10.97)])],
            [(36.09, 17.34)])]
    for net, runs, vias in esc:
        for lay, pts in runs:
            path(net, lay, [(o + x, o + y) for x, y in pts])
        for x, y in vias:
            via(net, o + x, o + y)

    # ---- GND fan-out (pilink-r1h) -------------------------------------------
    # last, so the vias go round everything locked above
    n, misses = fan_out(board)
    check_misses(misses)
    print(f"GND fan-out: {n} vias")

    pcbnew.SaveBoard(BOARD, board)
    print("pre-routed USB D+/D- (J401 -> U401 -> R106/R107 -> U101), XIN/XOUT, backlight, "
          "SW101/SW102 BOOTSEL/RESET + GND escapes, ESP32 decoupling/EN, +3V3 trunk (locked)")
    for n in ("USB_DP", "USB_DM", DP_MCU, DM_MCU):
        print(n, round(sum(t.GetLength() / 1e6 for t in board.GetTracks()
                           if t.GetNetname() == n and t.GetClass() == "PCB_TRACK"), 2), "mm")


if __name__ == "__main__":
    main()
