# Rev B gate: orientation and access direction of every direction-sensitive part

Bead: `pilink-ebd`. Audit date 2026-12-08, on master at `5a5985d`.

## Context

The first assembled boards (2026-12-01) shipped with two direction mistakes
that no check caught. SW101/SW102 (BOOTSEL/RESET) face into the board
(`pilink-95d`), and J501's pin order is reversed against the real panel
tail (`pilink-xaq`). Before more Rev B work, every part that has a polarity,
a pin 1, a mating direction or an actuation direction was checked again, in
the CAD files and against what the real boards have shown on the bench.

## Method

- **Board facts:** `pcbnew` on `hardware/pico-link-hw.kicad_pcb`: side, pad
  positions and nets, and the Fab-layer body outline of each part. Board-local
  frame: x to the right, y DOWN the face (y=0 is the top edge), seen from the
  front (F.Cu, the display side).
- **Directions:** read from pads, not rotation numbers. For example, the
  SKRTLAE010 stem is on its MP-tab side, the U201 antenna end is the pin 1/38
  end, and J501's cable enters opposite its contact leads.
- **Expected directions:** from the enclosure files (`enclosure/common.scad`,
  `front_shell.scad`, `back_shell.scad`, `display_mount.scad`), the datasheet
  facts already recorded in research findings, and the beads that checked them
  (`pilink-xaq`, `pilink-bl2`, `hardware/BOM.md` flag 2).
- **Real-board evidence:** the 2026-12-01 bench notes on `pilink-9g5`,
  `pilink-6c3`, `pilink-qm1` and `pilink-95d`. Everything except the display
  was tested and works. These checks passed: enumeration, crystal, flash,
  PSRAM, CC2 sense, ESP32 UART/HCI, BT scan at -44 dBm, buttons/encoder (`k`),
  and SW101/SW102 by hand. The display path (J501, U501, L501, D501) has
  never been powered with a panel.
- The repeatable part of this is now automated; see "Automated checks" below.

## Table

| Part | What has a direction | Expected (source) | As placed (measured) | Real boards | Verdict |
|---|---|---|---|---|---|
| SW101, SW102 (Alps SKRTLAE010, side-actuated) | Stem direction | Stem points -y, out of the top edge, at the top-wall pinholes at board x 42 / 52 (`front_shell.scad` `pinhole_cutouts()`, ADR upright form factor) | Stem points **+y**, tip at board y 4.74, pinhole x = stem x | Seen facing in on the first boards; both switches work by hand | **MISMATCH**, already `pilink-95d` (this audit agrees) |
| SW303 (Alps EC11E18244AU, vertical) | Shaft along the board normal | On F.Cu, shaft through the face bore at board (14.25, 25) (`front_shell.scad` `ENCODER_BOARD_*`) | F.Cu, shaft centre (14.25, 25) | Knob turns and pushes (`k` PASS) | MATCH |
| SW305-SW308 (C&K PTS645SK50SMTR92, top-actuated) | Plunger along the normal; which pin pairs are always connected | F.Cu, plunger under each face button; pads with the same number joined inside the part (KiCad `SW_SPST_PTS645`) | F.Cu; pads "1" (top row) on GPIO24-27, pads "2" on GND | All four register presses and idle high (`k` PASS), so the pin pairing is right | MATCH |
| J401 (HRO TYPE-C-31-D-09, vertical) | Mating direction; footprint mirror | On B.Cu, opening out through the back shell; long axis horizontal, matching the shell cutout (`back_shell.scad`) | B.Cu, body 9.1 x 3.3 with the long axis along x | Enumerates with CC2 at 0.92V. A mirrored footprint would swap D+/D- and put CC on SBU, so the mirror is right | MATCH (only one plug orientation tested so far) |
| J501 (BXCONN FC-05B40P21H20, back-flip ZIF) | Cable entry side, pin order, position against the panel tail | Panel mounted **flipped**, ribbon on the knob side (-x): `common.scad`, PR #118, "the one Rev B keeps (user decision)". So: entry from -x, panel pin 1 at the TOP after the J-fold, contact row inside the tail band at board y 22.85..43.35 (`display_mount.scad`, photo) | Entry from -x. LED_A (panel pin 1, D501-K net, pad 40) at the top, y 8.25. Contact row y 8.10..27.90 | Not tested: no panel fitted. The bench uses an FPC extension | Entry side MATCH, pin order MATCH, **position MISMATCH (new: `pilink-jro`)**. Against the orientation the board was designed for (ribbon on +x), entry side and pin order are both wrong. That is `pilink-xaq`, captured correctly; the check reproduces it |
| J101 (1x3 2.54mm header, DNP) | Pin order | SWCLK / GND / SWDIO, the Raspberry Pi 3-pin debug order | Pad 1 (square) SWCLK at the bottom (board y 46), SWDIO at the top | No bench record of SWD use | MATCH. Not populated, so no access direction to check |
| U201 (ESP32-WROOM-32UE) | Which face looks at the back shell; antenna end; U.FL position | On B.Cu, so the U.FL faces the back shell's relief pocket. Antenna end toward the top wall (antenna mount, pigtail notch). U.FL at board (93.27, 5.07) (`back_shell.scad`, from datasheet Fig. 11, `pilink-bl2`) | B.Cu. Antenna end points -y. U.FL from the pads and datasheet offsets: (93.27, 5.07). Pin 1 is top-left seen from behind | HCI round trip and BT scan PASS with the antenna fitted | MATCH (U.FL position not measured on a real board) |
| D401 (SMF5.0A, unidirectional TVS) | Polarity | Cathode (pad 1, band) on +5V (`usb_c.kicad_sch`) | Pad 1 on +5V, symbol pin K; band to the north, toward F401 | Board powers. A reversed TVS would conduct +5V to GND and trip F401 | MATCH |
| D501 (B5819W Schottky) | Polarity | Cathode on the boost output (C502, LED_A); anode on the SW node | Pad 1 = symbol pin K, on Net-(D501-K); band to the east, toward C502 | **Unverified**: the backlight boost has never run | CAD MATCH. Check the band on a real board (photo) |
| L101 (Abracon AOTA-B201610, polarity dot) | Polarity | Dot on the +1V1 pad (RP2350 DS Fig. 26, BOM.md flag 2) | Pad 2 (dot) on +1V1, at the top end (-y) | Works at bench load, but that does not prove the polarity | CAD MATCH. Check the dot faces up on a real board (photo) |
| U501 (AP3031, SOT-23-6) | Pin 1 | Pin 1 SW, 3 FB, 4 CTRL, 5 OVP, 6 VIN (netlist parity) | Pin 1 top-left at (79.98, 39.05) | **Unverified**: never powered with a panel | CAD MATCH. Check the pin-1 dot on a real board (photo) |
| U1 (AP2114H, SOT-223) | Pin 1 / tab | Pin 1 GND, tab VOUT, pin 3 VIN | Matches | 3V3 rail up | MATCH |
| U101, U102, U103, Y101 | Pin 1 / placement rotation | Netlist parity; Y101 crystal on pads 1/3 (diagonal), GND on 2/4 | Matches | Chip, crystal, flash and PSRAM tests all PASS | MATCH |
| U401 (USBLC6-2SC6) | Pin 1 | Pin 2 GND, pin 5 VBUS | Matches | Turned 180 degrees it would put GND on VBUS_RAW; the board runs | MATCH |
| L501, F401, all R and C | none | Not polarised: all capacitors are ceramic, with no electrolytic or tantalum parts | | | N/A |
| LEDs | | None on this revision. `pilink-q4q` adds one for Rev B | | | N/A now. The new polarity check covers it automatically |
| Antenna pigtail (hand-fitted) | U.FL plug | Round socket; the cable exit direction is chosen at assembly | | | N/A |

## Findings

1. **SW101/SW102 face into the board.** This audit agrees with `pilink-95d`
   and adds nothing new. The stem tip sits at board y 4.74.
2. **J501 against the panel: new mismatch, `pilink-jro`.** Since PR #118
   (2026-12-05) the enclosure mounts the panel flipped, ribbon on the knob
   side, and `common.scad` records that Rev B keeps this orientation. Taking
   `pilink-xaq`'s datasheet reading (p.5: rear view, tail down, pin 40 left,
   pin 1 right) into that orientation:
   - After the J-fold, panel pin 1 comes in at the **top**. That is where the
     current board's LED_A contact is (pad 40, y 8.25), so **the pin order on
     the current board already matches the flipped panel.**
   - The slot faces -x, toward the ribbon, which is also right.
   - The position is wrong. The tail band is board y 22.85..43.35 (centre
     33.1), but J501's contact row is y 8.10..27.90 (centre 18.0), 15.1mm too
     high.
   - J501's entry face is 33.1mm in from the ribbon edge, while the panel's
     stiffened ribbon ends about 13mm from its frame. That is why the bench
     needs the FPC extension.

   With the old orientation (ribbon on +x) the same check gives slot wrong,
   pin order wrong and tail band within 0.2mm. That is exactly `pilink-xaq`'s
   finding, which independently confirms the encoding.

   **Consequence:** `pilink-xaq`'s Rev B design note ("rotate J501 180 deg")
   was written before the flip. Done with the flipped panel, it would turn the
   slot away from the ribbon and reverse the pin order again: panel GND on the
   LED_A contact, the same +3V3-to-GND short through L501/D501.
   `pilink-jro` asks for a decision first:
   - (a) move J501 into the tail band and keep its rotation;
   - (b) ship the extension;
   - (c) un-flip the panel and do `pilink-xaq` as written.

   Also: `place.py`'s `PANEL` constant (x 34.12..93.12, y 4..46) is stale
   against `common.scad` (x 29.38..88.38, y 4.85..46.85).
3. **No other mismatch.** All other direction-sensitive parts match in CAD.
   For every part outside the display path, the real boards confirm it.
4. **Needs a human (photos of a real board):** D501's cathode band toward
   C502 (east), L101's dot at the top, and U501's pin-1 dot at top-left.
   These are the polarised parts whose placement no bench test has
   exercised. Assembly rotation comes from JLCPCB's CPL handling
   (`preview/scripts/export_fab.py` `ROT_TABLE`). That is only provable on
   the part or in JLCPCB's assembly preview, so check the preview for every
   polarised part before the Rev B order. Also untested on the bench:
   - the flipped USB-C plug orientation (CC1);
   - J101 SWD;
   - the U.FL position measured with calipers against (93.27, 5.07), the
     corner on the pin-38 side at the antenna end. Seen from behind, that is
     the module's top-right corner.

## Automated checks (acceptance: "automated check added or the reason not to recorded")

Added:

- **`enclosure/scripts/check_fit.py` `orientation_checks()`.** Runs in every
  full run as section 3b, or alone with
  `enclosure/scripts/check_fit.sh --orientation-only` (seconds, host
  `pcbnew`, no OpenSCAD). It checks every row above that has an access or
  mating direction. Directions are read from the pads on the board, so a
  rotation, flip or footprint swap is followed. A part whose footprint no
  longer matches its rule fails with "add its rule", so it cannot pass
  silently.
- **Known mismatches** go in `ORIENT_KNOWN` with their bead. They report
  `KNOWN`, which does not fail the run; once fixed they report `WARN`, so the
  fix PR has to remove the entry. Current result:

  ```
  11 OK, 0 FAIL, 0 WARN, 2 INFO, 3 KNOWN
  ```

  The three KNOWN lines are SW101/SW102 (`pilink-95d`) and the J501 tail
  band (`pilink-jro`).
- **Negative tests (scratch copies of the board):**

  | Change | Result |
  |---|---|
  | SW101 turned 180 deg | WARN, "remove from ORIENT_KNOWN" |
  | J501 turned 180 deg (`pilink-xaq` as written) | FAIL: entry side and pin 1 |
  | J501 turned 90 deg | FAIL: entry side; row not along the ribbon edge |
  | U201 turned 90 deg | FAIL: antenna end and U.FL position |
  | SW305 flipped to B.Cu | FAIL |
- **`hardware/scripts/netlist_check.py` polarity.** Every `Diode_*`/`LED_*`
  footprint must have the symbol's K pin on pad 1. This catches a symbol with
  A/K swapped, which the pin-for-pin net diff cannot see. L101's dot pad must
  be on +1V1. Currently D401 OK, D501 OK, L101 OK, 0 failures. Tested with an
  injected A-on-pad-1 and a wrong L101 net: both FAIL.

Not automated, and why:

- **Each footprint's own direction facts.** Examples: which side of the
  SKRTLAE010 the stem is on, that FC-05B40P21H20 cables enter opposite the
  leads, the panel's pin-1 corner, the U.FL offsets. These come from
  datasheets and are written as per-footprint rules with their sources. The
  SKRTLAE010 rule also checks itself against the Fab outline. A new
  direction-sensitive footprint needs a new rule, and the "add its rule"
  failure forces that.
- **JLCPCB placement rotation.** It depends on JLCPCB's own library
  orientation for each LCSC part, which is not in this repo. Check it in
  JLCPCB's assembly preview before ordering.
- **The panel tail's real length and band.** These come from a photo
  (+/-0.5mm), so the tail band check uses that tolerance. The reach is
  reported as INFO only, because the tail length past the stiffened section
  is unmeasured.
