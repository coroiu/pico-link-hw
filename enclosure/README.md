# Enclosure

OpenSCAD source for the 3D-printed case goes here: two shells (top/bottom),
button plungers, internal antenna mount, rear USB-C cutout.

Not started yet — see "Enclosure" and "Deliverables" in
[`../docs/plans/2026-11-13-custom-hardware-design.md`](../docs/plans/2026-11-13-custom-hardware-design.md).

OpenSCAD isn't available in the agent environment this repo was scaffolded
in. A parametric `.scad` file can be authored as code, but rendering and
fit-checking need OpenSCAD installed on a machine that has it.

The `preview/` docker-compose service renders every part here (see
`preview/scripts/export_enclosure.py` for the part list and how each is
placed) into a per-part view plus an assembled view with the PCB in place.
Adding a new part file means adding it to that script's part list.

## Board-to-face mapping and board clearance (`common.scad`, `pilink-6lz`)

`common.scad` is the single definition of the board size (122.5 x 50 since
`pilink-4qc`), wall, board clearance, face size and the board<->face mapping,
`include`d by `front_shell.scad`, `back_shell.scad` and `antenna_mount.scad`
and read by `scripts/check_fit.py` and `preview/scripts/export_enclosure.py`
(both follow `include <...>` lines; `check_fit.py` skips `common.scad` itself
as it has no geometry, and likewise the front shell's libraries
`display_mount.scad` and `front_standoffs.scad`). `button_plunger.scad` and `knob.scad` are
board-independent single parts (their positions are applied by the scripts,
from `common.scad`'s constants) so they do not include it. The earlier
per-file copies of `face_x = board_x + 2` / `Qface = 52 - board_y` are gone.
Keep each assignment in `common.scad` on one line: the scripts parse it with a
line-based regex.

- **Mapping:** `X = board_x + 2.5` (`MARGIN_X = WALL + BOARD_CLEARANCE_X`),
  `Q = 53 - board_y` (`QTOP = FACE_H - WALL - BOARD_CLEARANCE_Y`).
- **Face:** `FACE_W = BOARD_W + 2*(WALL + BOARD_CLEARANCE_X)` = **127.5mm**,
  `FACE_H` = 56mm (unchanged).
- **Board clearance (supersedes `pilink-mav`):** 0.5mm per side in X, 1.0mm
  per side in Y, board centred in both shells' cavity (both now inset a full
  2.0mm wall; before: 0.00mm at the bottom, 2.00mm at the top, 0.0 / 0.4mm at
  the sides depending on the shell). Reasoning: JLCPCB outline +/-0.2mm and
  an FDM wall +/-0.1-0.2mm stack to +/-0.4mm on one side; 0.5mm leaves >= 0.1mm
  worst case in X without a loose fit, and Y keeps FACE_H at 56mm (fin
  and USB-C numbers key off it), which is exactly 1.0mm per side.
- **Centring:** the display active area (board (61.25, 25)) maps to face
  (63.75, 28) = face centre; the knob (14.25, 25) -> (16.75, 28) and the
  diamond centre (108.25, 25) -> (110.75, 28) are on the horizontal centreline.
  `check_fit.py` asserts all of this.
- **Pigtail notch:** the board-edge-to-top-wall gap is now 1.0mm, less than the
  antenna mount's lip + element (0.7mm) plus the Ø1.13 coax, so a 7 x 1.0mm
  notch (face X 107..114, Z 6.0..10.6 -- 6.75..11.35 since `pilink-crd`, it follows the PCB -- wall left 1.0mm) is cut into the top wall
  of both shells just right of the mount (`PIGTAIL_NOTCH_*`). `check_fit.py`
  sweeps a Ø1.13 probe through it.
- **Other changes:** the H4 boss is 7.5mm OD (H4 moved to (29, 2.5), which put a
  7.0mm boss exactly tangent to the top wall -> non-manifold STL); the antenna
  mount moves to face X 58.25..106.05 (anchored to SW102, now at face X 54.5).
  `button_plunger`'s flange vs `panel_ledge()` at the X button: 0.63mm nominal,
  0.43mm worst case (was 0.5 / 0.3). (`pilink-crd` removed `panel_ledge()`;
  the nearest display part to the X button is now the panel lip wall, 5.2mm
  clear of the flange.)

Numbers in the older sections below that quote `face_x = board_x + 2`,
`Qface = 52 - board_y`, "face 122 x 56" or the pre-`pilink-4qc` board
coordinates are history; the values here and in `common.scad` supersede them.

## Front shell (`front_shell.scad`, `pilink-8hx.2`)

**Handedness (`pilink-8hx.9`).** Up to `pilink-8hx.9` the printed front shell
was the mirror image of the real one: knob bore and H1/H4 standoffs on the
right seen from the front, A/B/X/Y bores on the left, the reverse of the
board. The shell is modelled in the face frame (X left -> right seen from the
front, Q up, Z = 0 at the outer face and increasing into the body). With Z
pointing away from the viewer that frame is left-handed, and OpenSCAD's axes
are right-handed, so a solid built straight in it is mirrored. The back shell's
local frame (bz pointing toward the front) is right-handed and was always
correct. The assembly preview and `check_fit.py` hid the problem: both map the
face frame into the world with a Z mirror, which un-mirrors the shell on
screen but not in the STL. The face-frame geometry is unchanged
(`front_shell()`). The file now renders `front_shell_printable()`, which is
`front_shell()` mirrored in X about the face centreline, so the STL's outer
face, seen from the front, matches the board's F.Cu side (KiCad top view).
`check_fit.py` runs its face-frame checks on `front_shell()` and probes the
printed render for SW303, SW305-SW308 and H1-H4 at the positions read from the
`.kicad_pcb` ("printed front shell handedness" checks). `export_enclosure.py`
undoes the X mirror before placing the shell.

Parametric front shell (face plate + perimeter skirt) for the upright
desk-clock body — display window, knob/encoder opening, A/B/X/Y button
bores, top-edge BOOTSEL/RESET pinholes, and a debug-only visual marker
for the antenna zone whose real geometry is built separately in the
sibling bead `pilink-8hx.4`'s `antenna_mount.scad` (merged). Not
rendered — OpenSCAD isn't installed here (see above); every dimension
in the file is cited in a comment next to it, sourced from:

- `.planning/decisions/2026-11-15-upright-desk-clock-form-factor.md` and
  `docs/plans/2026-11-15-product-layout-proposal.md` section 6c (face
  size, body thickness/depth stack, knob position rule);
- `hardware/README.md`'s "PCB layout (pilink-7el.12)" placement table
  (the real as-placed board coordinates everything else is derived
  from — knob/encoder centre, A/B/X/Y diamond, SW101/SW102 pinhole
  positions, the display panel-shadow rectangle);
- `enclosure/antenna_mount.scad` (`pilink-8hx.4`, merged) for the real
  antenna element/mount span, which `front_shell.scad`'s own debug-only
  antenna-zone marker is positioned to roughly match (not the stale
  ESP32 U.FL-pad edge the marker cited before `pilink-8hx.4` landed);
- `.planning/decisions/2026-11-15-display-panel-crystalfontz-cfaf240320a0.md`
  and the display FPC/off-centre finding
  (`.research/findings/2026-11-15-display-fpc-contact-side.md`) for the
  window size and its offset from the panel's own centre;
- `.research/findings/2026-11-15-encoder-ec11e18244au-specs.md` for the
  encoder's corrected (not the stale ~7.5mm) body height above the PCB;
- `.planning/decisions/2026-11-15-enclosure-aesthetic-direction.md` for
  the minimalist/flush/hidden-fastener styling intent (not yet modeled
  as a styling pass — see the file's own "Open items" footer).

Key numbers (all re-derivable from the file's own named constants):
face 127.5 x 56mm (`pilink-6lz`; was 122), 2.0mm wall/face thickness,
8.25mm outer-face-to-PCB depth (`pilink-crd`; 7.5 before); display window 50.56 x 38.32mm at the screen plane (active area + 0.8mm
reveal per side), bevelled 45 degrees to the face, glass 0.8mm below the
outer face (`pilink-crd`; 1.2 before) (panel mount: see "Display panel mount" below); knob/encoder opening with an 8.5mm through-hole
(assumed 7mm bushing + clearance — **not confirmed**, flagged in the
file) plus an 18mm x 1.2mm inner-face countersink; four Ø8.4mm button
bores on the A/B/X/Y diamond; two Ø1.5mm top-edge pinholes at x=44.5/54.5mm
aligned onto SW101/SW102.

The board-to-face mapping is settled and now shared (see the `common.scad`
section above): `X = board_x + 2.5`, `Q = 53 - board_y`.

**Open items, not resolved in this bead** (also in the file's own
footer comment): the encoder bushing diameter is an unconfirmed 7mm
assumption (the window-centring item is resolved: `pilink-4qc` +
`pilink-6lz` put the window centre on the face centre); the shell is modeled flat, not with the ADR's real
~15-degree lean or a final corner/edge styling pass. (Front-to-back
shell fastening is now modelled: see "Shell fasteners and assembly" below,
`pilink-8hx.7`.) All of this needs a human with OpenSCAD — ideally
once `pilink-8hx.1` (back shell) also exists — per `pilink-8hx.5`.

**Update (`pilink-3ym`, 2026-11-16): re-checked against `pilink-hdl`
(PR #60).** U201 moved to the back of the board and the A/B/X/Y diamond
was restored to centre (102, 25), so `front_shell.scad`'s four button
bores are back at board (102,17) / (94,25) / (110,25) / (102,33) (the
pilink-2yw-era (102,34) figures in the paragraphs above are history). Knob
(16,25) and the SW101/SW102 pinholes (42,2.7)/(52,2.7) are unchanged;
coordinates cross-checked against `hardware/pico-link-hw.kicad_pcb`.
U201 is no longer on the front, so the old "U201 vs diamond" proximity
note is obsolete. J501's FPC fold (courtyard bottom y=31.53) is not
modelled in this file. Not rendered (no OpenSCAD).

## Faceted corners (`pilink-4pk`)

The body corners are "gem-cut" instead of plain 3mm rounds. The look was
worked out on the knob-side top corner over several rounds of throwaway
prototypes and the user approved it (2026-12-08). The user then asked for all
four corners and every edge to match, the back corners included. The shared
dimensions and modules are in `common.scad` ("Faceted corners"). The rationale
and every derived number are in `front_shell.scad` ("Faceted corners") and
`back_shell.scad` (next to `CORNER_R`, and "Faceted rear face").

- **Clips, both shells, all four corners:** a 45° plan-view clip with 2.0mm
  legs (`FACET_CLIP`) on each vertical corner, through the full depth, so each
  one reads as a single straight line from the face to the back. Both shells
  build their outline from the shared `faceted_outline()`. The cavity, seam lip
  and back rabbet are offset inward from it, so along every clip the skirt
  stays 2.0mm, the lip 0.85mm, the lip-to-rabbet gap 0.15mm and the back rim
  1.0mm. (The prototype offset the rabbet from the round outline, which left
  0.83mm of rim against the 0.8mm floor.) The board's square corners clear the
  cavity's corner chamfers by 0.47mm (0.5mm at the rounds). Below the rabbet,
  each clip is 1.41mm from the back cavity's square corner.
- **Front shell:**
  - *Bevel:* 2.0mm wide at 50° from the face plane (1.29mm in on the face,
    1.53mm up the wall) around the whole face perimeter. The bottom edge is
    included: on this shell it is the front-bottom edge, ~9mm above the table.
  - *Corner facets:* at all four face corners, cutting 9 / 9 / 6.5mm (along
    the top or bottom edge / along the side edge / in depth). They sit 45.6°
    from the bed, the most front-facing tilt that still prints face-down
    without support (a 9/9/4mm facet at 32° needed support and was rejected).
  - *Gussets:* without them, each facet would cut 0.71mm into its cavity
    corner. The cavity is cut back to 1.6mm behind each facet, leaving a small
    upward-facing wedge 5.3mm deep, reaching 7.4mm along the walls. Asserts
    keep every gusset and facet at least 1mm in plan from every standoff,
    button bore, pinhole, the knob cap / encoder pocket, the panel pocket /
    ribbon relief / retainers, the pigtail notch and the antenna zone. The
    closest is 2.73mm, H2/H3's standoffs. Every gusset also ends 1mm or more
    in front of the PCB.
- **Back shell:** it prints standing on its fins at the 30° lean, not
  face-down, so each face's printability was re-derived for that orientation.
  Overhang limit: 45°.
  - *Top-rear corner facets* (same 9 / 9 / 6.5mm): they face slightly
    upward, so they print. Their gussets: without them the facets would cut
    1.13mm into the square cavity corners. Each gusset reaches bz 5.9 (the
    seam rabbet starts at 7.9) and faces 85° from horizontal.
  - *Rear bevel* along the top edge (faces up) and the two side edges (71°
    from horizontal). The side bevels taper out over 10mm and end 9mm above
    the bottom.
  - *Bottom-rear corners: no facet and no bevel*, only the clip. The
    bottom-rear edge is this shell's print-bed datum, and a 9/9/6.5 facet
    there would sit 38° from horizontal, so it would need support. With 9mm
    legs, the only support-free depths are ≤ 2.9mm (a shallow, mostly
    backward-facing cut) or ≥ 28mm (deeper than the body, i.e. no facet).
    (The "datum" held at FLOAT_GAP 0; at the FLOAT_GAP 6 default the edge is
    6mm above the bed, and since `pilink-72x` it carries a 2.5mm flat
    parallel to the bed as a support interface, see "Printing".)
  - *Bottom clips:* they print at 52° from horizontal, better than the old
    rounds, whose lowest strip was past the limit. The bottom fill now runs
    out to the clips (X 2 from each side, was 3).
- **Toggle:** `FACETED_CORNER_ENABLED` (Customizer, default `true`) in
  *each* of `front_shell.scad` and `back_shell.scad`. `false` gives that
  shell back its plain rounds, triangle-for-triangle identical to the
  pre-`pilink-4pk` render. Keep the two toggles the same: `check_fit.py`
  WARNs if they differ. It also measures the seam outline step at all four
  corners on the meshes ("seam outline step"). The facet and bevel
  dimensions live in `common.scad`, not the Customizer, so the two shells
  cannot drift apart.

Not yet verified: a test print. It should confirm that the front's 45.6°
facets and 50° bevel print face-down without support, and that the back's
facets, bevel and bottom clips print upright, on the user's printer. It
should also show how the corners look.

## Display panel mount (`display_mount.scad`, `display_fit_test.scad`, `pilink-crd`)

User findings 2026-12-05, with the real panel working on a current board:
the panel's wide connector border and ribbon belong on the **knob** side
(the earlier shell assumed the button side; Rev B keeps the knob-side
orientation, user decision), the 1.0mm/side pocket let it rattle, and it
needs holding without tape or foam on the PCB.

- **Panel:** 59.0 x 42.0 frame (datasheet; calipers 59.0 x 41.95), **2.3mm
  thick (measured; datasheet 2.1)**, active area 48.96 x 36.72 with the
  datasheet insets, wide one (7.39) on the knob side, confirmed by a photo of
  the real panel. The window stays centred left-right on the face, so the
  panel sits 2.37mm left of it; up-down, panel and window sit
  `PANEL_DROP` = **0.85mm below the face centre** (review of PR #118: centred,
  the panel's top-knob corner came inside H4's insert knurl and could not get
  past it; 1mm until 2026-12-06, when the user asked for the screen 0.2mm
  higher; 0.8 leaves 0.56 of wall at H4, under the 0.6 minimum, so 0.85).
  Board x 29.38..88.38, y 4.85..46.85 (`common.scad`).
- **Pocket:** `POCKET_CLEARANCE` 0.2mm per side (was 1.0), floor (the
  register the panel's front sits on) at `RECESS_DEPTH`. The first test
  print (2026-12-05, pocket floor still at 1.2) fit perfectly, so the pocket,
  lip and clip values are frozen at that print's.
- **Window and face depth** (user request after that print):
  `RECESS_DEPTH` **0.8** (was 1.2): the plate in front of the panel is 0.8
  thick (4 layers at 0.2) and the glass sits 0.4 closer to the face.
  `FRONT_CAVITY` is unchanged, so the 0.4 goes behind the panel; the clips,
  lip and insertion sweep all follow the panel's new Z. The window shows
  `WINDOW_REVEAL` 0.8mm of the black border round the active area on every
  side at the screen plane, through a `WINDOW_LAND` 0.2mm straight land
  there, then widens at 45 degrees to the outer face (51.76 x 39.52 at the
  face). The panel keeps >= 1.64mm of ledge on the register all round
  (asserted >= 1.0). The bevel prints face down as a 45-degree overhang.
- **Holding the panel** (all printed with the shell, face down, no supports):
  - button side: a fixed lip (0.8 over the back edge, 0.2 behind it) on a
    2mm wall. The panel goes in tilted, button edge under the lip, then is
    laid flat (sequence below). The lip limits the tilt: with the edge
    pushed against the wall the panel can swing down from up to 16.3
    degrees with nothing to spare (14.4 keeping a 0.02mm running gap); held
    0.2mm off the wall, as when seated, its back corner hits the wall at ~5
    degrees, so push the edge home first. The sequence uses 10 degrees
    (`INSERT_TILT_DEG`, asserted inside the 7..14-degree range below);
  - top and bottom edges: one flex clip each, an 18mm bridge beam (0.8 x
    1.4) between two posts with a barb at mid-span. The beam bends in the
    face plane, so its strain runs along the printed lines (1.2% for the
    0.4 barb, 1.8% worst case); the barb's underside is a 45-degree ramp
    `CLIP_PRELOAD` (0.1) below the panel's back face, so the clips keep
    pressing the panel onto the register across 2.2..2.6mm of thickness,
    and its top is a 45-degree lead-in. Hooks standing up off the plate were
    rejected: ~2.5mm tall behind a 2.3mm panel, they would need ~10% strain
    across their layer lines;
  - knob side: open over the ribbon; a small corner stub at the bottom, and
    at the top the H4 standoff, cut back flush with the pocket outline over
    its full height, locate it. Nothing rigid hangs over the pocket outline
    except the lip.
- **Insertion sequence** (shell face down; all four inserts, H4's included,
  heat-set first):
  1. hold the panel glass down, ribbon tail up out of the shell, tilted ~10
     degrees along its length, knob end ~10mm higher. The usable range is
     about **7..14 degrees** (knob end ~7.5..14.7mm up), rechecked at
     `RECESS_DEPTH` 0.8. Below ~7.3 degrees the knob end comes down on the H4
     standoff, which it overhangs until ~11.5 degrees. The 14.4 upper figure
     keeps a 0.02mm running gap under the lip; the lip itself only binds
     past 16.3 degrees. (`INSERT_TILT_MIN` / `INSERT_TILT_MAX`, echoed;
     the re-review of PR #118 measured about 7..14 at the old depth.)
  2. lower it straight down until the button end's front edge rests on the
     pocket floor just short of the lip (the knob end is still ~10mm up,
     clear of H4 and the corner stub);
  3. slide it toward the buttons until the edge stops against the lip wall;
  4. keep it pushed there and lower the knob end; in the last ~3.6 degrees
     the long edges meet the clip barbs' lead-ins: press until both snap
     over;
  5. fold the ribbon into the relief and lay the tail behind the panel.

  To remove it, spread the two barbs outward with a spudger and lift the
  knob end. `check_fit.py` sweeps the panel along steps 2-4 (and the final
  settle) against the shell and the inserts, at both ends of the tilt range
  and at 10 degrees, and checks that a tilt just below the range hits H4.
- **Ribbon relief:** 2.0mm wide on the knob side, over the ribbon's stiffened
  section band (3.5..39mm from the panel's bottom edge, photo, read by eye)
  + 0.5 each end, 0.2mm deeper than the pocket floor, leaving 0.6mm of face in
  front of it (`RIBBON_RELIEF_MIN_PLATE`; it was 0.4 deeper at
  `RECESS_DEPTH` 1.2, which would now leave 0.4). The fold bulges ~1.5mm
  past the frame; the stiffened section then lies behind the panel. Its top
  edge is ~1.7mm below the H4 standoff (photo estimate).
- **Depth behind the panel:** panel back Z 3.1, PCB front Z 8.25: **5.15mm**
  to the board (`FRONT_CAVITY` 6.25, user decision, plus the 0.4 freed by
  `RECESS_DEPTH` 0.8). The FPC extension's
  joining board is not housed here.
- **Tuning:** the six fit values ([Display panel fit]), the three window
  values ([Display window]: `RECESS_DEPTH`, `WINDOW_REVEAL`, `WINDOW_LAND`)
  and the three fastener values ([Fasteners]: `INSERT_HOLE_D`, `INSERT_POCKET_EXTRA`,
  `STANDOFF_WALL`) are Customizer parameters at the top of
  `front_shell.scad` and of `display_fit_test.scad`, a ~71 x 55mm cut-out of
  the face with the same pocket, window, relief, lip and clips, plus the
  panel's top-knob corner as on the shell: the cut-back H4 standoff with its
  insert hole, fused to a stub of the top wall (`front_standoffs.scad`,
  shared). Printed the same way (face down, mirrored like the shell). Set an
  insert in it, run the insertion sequence, tune, and copy the values into
  `front_shell.scad`; `check_fit.py` fails while the two files' defaults
  differ.

## Shell fasteners and assembly (`pilink-8hx.7`)

User decision, 2026-11-18: one M2 screw per PCB mounting hole (H1..H4,
board (10,44), (116.5,6), (116.5,44), (29,2.5)). Each screw goes in from the
**back**, through a counterbored back-shell boss and the PCB, into a brass
heat-set insert in a front-shell standoff. The PCB is clamped between the
boss and the standoff, and nothing shows on the face (aesthetic ADR: hidden
fasteners). This replaces the old scheme, where screws went in from the
front into inserts in the back-shell bosses. Snap tabs and crush ribs were
ruled out (user decision).

**Revisited 2026-12-09 (`pilink-1c1`, user decision):** the "no snap tabs"
part of that decision is lifted for PCB retention. Assembling face-down, the
board only sat on the standoffs inside the lip, so it moved around while the
back shell was being fitted ("pretty awkward trying to attach the backplate
while PCB moves around"). The user chose small snap clips over a taller lip or
a light interference catch. The screws are unchanged and still the clamp: the
clips only hold the board down until they go in (see "PCB retention clips"
below). Crush ribs are still out.

**Hardware (BOM / assembly).** These are the parts the user already has:

| Qty | Part | Notes |
|---|---|---|
| 4 | M2 x 12 socket head cap screw, ISO 4762 / DIN 912 (black) | head 3.8 max dia x 2.0 max high; 1.5mm hex key |
| 4 | Brass heat-set insert "M2x4x3.2" | M2 thread, 4.0mm long, 3.2mm knurl OD |

All the shared numbers are in `common.scad` (`SCREW_*`, `INSERT_*`, the body
stack, `LIP_*`). Both shells assert their own side of the stack.

**Screw length.** Measured along the face normal from the outer face (face
frame Z):

| | Z |
|---|---|
| back wall outer face (`BODY_T`) | 18.85 |
| head top (0.2 below the surface) | 18.65 |
| head bearing face = counterbore floor (`SCREW_SEAT_Z`, 2.2 deep) | 16.65 |
| boss top = PCB back | 9.85 |
| PCB front = standoff top = insert top | 8.25 |
| screw tip (`SCREW_SEAT_Z - 12`) | 4.65 |
| insert bottom | 4.25 |
| insert pocket floor | 3.25 |
| display panel back face (`PANEL_BACK_Z`) | 3.1 |
| inner face of the face plate | 2.0 |

(`pilink-crd` added 0.75mm to `FRONT_CAVITY`, so every row from the PCB
back moved 0.75 deeper; the engagement and margins are unchanged.)

So an M2 x 12 engages **3.6mm** of the 4.0mm insert (the minimum asserted
is 3.0mm, 1.5 x d), with its tip 0.4mm short of the insert's end and 1.4mm
above the pocket floor. No other length on hand works: an x8 ends 0.4mm
short of the insert (inside the PCB), and an x16 would come out through the
face.

**Front shell: standoffs.** Each standoff is Ø6.0 (insert OD 3.2 +
2 x 1.4mm wall, `STANDOFF_WALL`) and runs from the inner face (Z 2.0) to the
PCB front (Z 8.25). It has a blind Ø3.1 melt-in hole 5.0 deep (`INSERT_LEN` +
1.0, for displaced plastic and the screw tip). The floor sits at Z 3.25, so
the face plate isn't touched. The hole was Ø3.0 (0.2 under the knurl OD) until
`pilink-8hx.9`, when the user asked for +0.25. **2026-12-06 (`pilink-crd`):
measured on the user's printer, the M2x4x3.2 insert went into the 3.25 hole
well but slightly loose, so it is now 3.1** (0.1 under the knurl OD, inside
the 3.0-3.2mm range insert hole charts give for M2). (In between, a
self-tapping M2 straight into a 1.7mm pilot was tried instead of the
inserts; the screw could not be started, so that was reverted.) The assert
allows a modelled hole up to `INSERT_OD` + 0.1 (3.3), so the printed hole
stays at or under the OD even at the low end of the ~0.1-0.2 FDM undersize;
with the panel at `PANEL_DROP` 0.85 the H4 wall assert (below) already stops
the render above 3.1. It's a Customizer parameter
(`INSERT_HOLE_D`), because the right value depends on the printer and the
material. H4 sits 3.5mm below the top wall.
A Ø6.0 standoff there would leave a 0.5mm slot against the wall. Instead it
grows to Ø7.5 and fuses into it, the same fix the back shell's H4 boss
already uses. The growth rule is parametric (`standoff_od()`).
**`pilink-crd`:** the flipped display panel's top-knob corner reaches H4.
The panel goes in from the open back, so every standoff stops at the panel
pocket's outline over its **full height** (`display_panel_column()`; the
standoff code moved to `front_standoffs.scad`, shared with the test print).
Only H4 is cut, by 1.59mm; its cut faces carry the pocket walls up to the
PCB. To keep H4's insert out of the panel's path the panel sits 0.85mm low
(`PANEL_DROP`): the pocket outline is then 0.61mm outside the Ø3.1 insert
hole (asserted >= 0.6, `STANDOFF_PANEL_WALL_MIN`), so the hole keeps a
closed wall and the knurl is 0.56mm clear of the pocket. (A first version notched the standoff only up to
just behind the panel; it left the standoff hanging 3.05 x 2.23mm over the
panel's corner, so the panel could not be put in. PR #118 review.) The
clamp is unchanged: same M2x12, 3.6mm engagement, standard pocket floor. Nothing on the front of the board is within
6mm of any hole (courtyards read off the board), so the old worry about an
H4 screw head on the front fouling the panel no longer applies: there's no
head on the front.

**Back shell: counterbores.** Each counterbore is Ø4.4 x 2.2 deep from the
outer face (`CBORE_D`, `CBORE_DEPTH`), so the head sits 0.2mm below the
surface and bears on the boss. Below it, a Ø2.4 clearance hole (`SCREW_CLEARANCE_D`, ISO 273
medium fit) runs through the rest of the wall and the boss. The bosses keep
their sizes (Ø7.0, Ø7.5 at H4) and have no insert pockets now. `CBORE_D`,
`SCREW_CLEARANCE_D` and `SEAM_GAP` are in a new Customizer **Fasteners**
section. Each counterbore has at least 37mm of back wall between it and the
USB-C opening. The fins don't block hex-key access to any screw. H4
(X 31.5) is the only hole near a fin (X 33.75), and its counterbore edge
(Q 48.3) is 6.8mm above the fin's top (Q 40 + the 1.5mm edge round). `back_shell.scad` asserts this, and `check_fit.py` checks
a Ø4.4 corridor 60mm straight back from each screw against the fin mesh.

**Seam: lip, rabbet and gap.** Assembly is face-down, so the front shell
has to locate the PCB before the back shell goes on. The old front rim
stopped exactly at the PCB's front surface and never reached the board's
edge. Now the inner 0.85mm of the front shell's wall carries on 2.5mm past
the seam as a lip (`LIP_T`, `LIP_H`). The lip's inner face is flush with the
cavity wall, so the board edges keep their 0.5mm (X) / 1.0mm (Y) clearance
to it. It covers the PCB's 1.6mm edge plus a 0.9mm lead-in, and the board
still lifts straight out. The back shell has a matching rabbet that leaves
a 1.0mm outer rim, with 0.15mm radial clearance to the lip and 0.2mm at the
lip's tip. The rabbet also registers the two shells against each other. In
the pigtail notch (face X 107..114) the lip is cut away, which is a 7mm gap
in the top edge's location. The back shell's rim stops `SEAM_GAP` = 0.2mm
short of the front rim. That makes the PCB, not the rims, the stop: the
screws always clamp the board, even at JLCPCB's ±0.16mm thickness tolerance.
With a zero gap, a thin board would rattle. The result is a 0.2mm parting
line.

**PCB retention clips (`pilink-1c1`, 2026-12-09).** Two snap clips, one in
the seam lip of each side wall, hold the board down on the standoffs once it
is pressed in, so it stays put while the back shell goes on. They're an
assembly aid; the four screws are still the clamp. Rationale and every number
are in `front_shell.scad` ("PCB retention clips"); the Customizer has a
**PCB retention clips** group (`PCB_CLIP_ENABLED`, `PCB_CLIP_LEN`,
`PCB_CLIP_BARB`, `PCB_CLIP_PLAY`).
- *Where:* both side walls, centred on the board's horizontal centreline
  (face Q 17..39), facing each other. The side walls have the smaller board
  clearance (0.5mm vs 1.0mm), so the barb doesn't have to reach as far, and
  nothing else uses their lip. The top wall has the pigtail notch, the
  pinholes, the antenna mount and H4; the bottom wall has H1 and H3 close
  by. Each clip is at least 1mm from every standoff (asserted). The pair has
  to be opposed: each barb reaches 0.7mm over the board's nominal edge, only
  0.2mm more than the board's 0.5mm lateral play, so a board pushed away from
  one clip runs into the other's ramp, which pushes it back.
- *Beam:* the lip itself over 22mm of wall, 0.8mm thick, with its inner face
  still flush with the cavity wall (so the board keeps its 0.5mm clearance).
  A 0.7mm slot frees it from the rim below; only the lip at its two ends
  holds it. Like the display clips, it bends in the face plane, so the strain
  runs along the printed lines: 1.4% with the board centred, 2.4% worst case
  (board pushed against that beam; asserted <= 2.5%). It bends outward, where
  there is only air until the back shell goes on. Seated, its outer face is
  0.09mm inside the back shell's rabbet rim, even with a board at the +0.16mm
  thickness limit. The top outer edge is chamfered as a lead-in for that rim.
- *Barb*, 4mm long at mid-span: a 45-degree catch ramp underneath that passes
  0.05mm (`PCB_CLIP_PLAY`) above the back of a nominal board at its nominal
  edge, a tip 0.7mm in over the board, and a 45-degree lead-in on top that
  the board's edge pushes aside on the way in. A nominal board doesn't preload
  the beams; a thick one deflects them by up to 0.11mm. Above the lip's top
  the barb stays 0.25mm in from the cavity wall, clear of the back shell's
  wall above its rabbet. It stands up to Z 11.75 (1.9mm behind the PCB back).
  No back-side courtyard on either board revision comes within 6mm of the
  side edges there (read off both `.kicad_pcb` files), and `check_fit.py`'s
  envelope check covers the rest.
- *Removing the board* (back shell off): pull it straight out with some
  force, since the 45-degree ramps push the beams aside, or spread the two
  beams outward with a fingernail or spudger first.
- *Print:* face down like the rest of the shell. The beam is a 22mm bridge
  over the slot (the display clips' bridges are 18mm), the ramp is a
  45-degree overhang, and everything else faces up. No supports.
- `check_fit.py` checks that the seated board doesn't touch the clips, that
  lifting it `PCB_CLIP_PLAY` + 0.1mm runs it into both barbs and nothing
  else, and that each barb reaches over the board from behind.

**Not verified yet (needs a print):** how hard the board is to press in and
pull out, whether 22mm bridges print cleanly on the user's printer, and how
well the clips hold the board while the back shell goes on.

**Assembly sequence.**
1. Front shell: press the four inserts flush into the standoffs with a
   soldering iron (insert tip), shell face-down on the bench. Let them cool.
2. Keep the front shell face-down. Drop the four button plungers into their
   bores.
3. Lower the PCB, component side down, into the lip and press it onto the
   four standoffs until the two side clips snap over its short edges
   (`pilink-1c1`). The lip holds it laterally and the clips hold it down.
   Route the antenna pigtail through the top-wall notch. (The display panel
   goes in before the PCB, after the inserts: see "Insertion sequence" in the
   display panel section.)
4. Put the back shell on. The front lip, clip beams included, goes into its
   rabbet.
5. Drive four M2 x 12 socket head screws through the back-shell
   counterbores and the PCB holes into the inserts (1.5mm hex key). Snug
   them, don't overtighten: they bear on printed bosses.
6. Then the knob and the rubber feet (not part of this decision).

**Not verified yet (needs a print):** how the Ø3.0 hole takes the actual
insert, how the 0.15mm lip/rabbet clearance feels, screw feel and torque,
and whether the 0.2mm parting line closes up under clamp. That's the printed
fit check, `pilink-8hx.5`.

## A/B/X/Y button plunger/cap (`button_plunger.scad`, pilink-8hx.3)

The part that sits IN the four Ø8.4mm button bores `front_shell.scad`
(`pilink-8hx.2`, merged) already cuts for A/B/X/Y -- not the bores
themselves, which are out of scope here. Not rendered -- OpenSCAD isn't
installed here (see above); every dimension cites its source in the
file's own comments.

**The real switch:** SW305-SW308 are C&K `PTS645SK50SMTR92LFS` (LCSC
`C221872`), confirmed from `hardware/BOM.md`'s BOM table. Per C&K's
own PTS645 ordering key, decoded against this exact part number in
[`.research/findings/2026-11-15-encoder-ec11e18244au-specs.md`](../.research/findings/2026-11-15-encoder-ec11e18244au-specs.md)'s
"Lower-force PTS645 mitigation options" section, the trailing `50`
encodes a **5.0mm overall height above the PCB** at rest -- this
file's `SWITCH_HEIGHT_ABOVE_PCB`. Switch **travel (0.25mm)** and the
actuator's own contact-button diameter (assumed 3.5mm) are NOT
confirmed against this exact SKU's own dimensioned drawing in this
repo's research -- both flagged as this file's assumptions, using
generic published PTS645-family figures.

**Depth budget, genuinely tight:** combining `front_shell.scad`'s own
`FACE_T` (2.0mm plate) and `FRONT_SHELL_DEPTH` (8.25mm outer-face-to-PCB
since `pilink-crd`; 7.5mm before) with the switch's 5.0mm height above the
PCB leaves **1.25mm** of spare depth between the plate's inner face and the
switch actuator's resting top (0.5mm before `pilink-crd`, from the
proposal's own stack-up, section 6c: "5.5mm to the PCB (5.0mm
switches...)"). This file's working clearance (0.1mm) and stem (1.15mm;
0.4mm before) split that on-axis budget -- flagged as
the single highest-risk dimension in this file for a real FDM print,
more so than the general "not rendered" caveat that applies everywhere
in this directory. See the file's own "Open items" footer for the
documented mitigation if a real print shows this doesn't hold up.

**Cap/bore fit:** cap Ø8.0mm (matching `front_shell.scad`'s
`BUTTON_CAP_DIA`) inside the existing Ø8.4mm bore -- 0.2mm/side
clearance, within the bead's own suggested 0.15-0.2mm/side FDM
clearance range. Retention is a flange *ring* wider than the bore
(Ø9.0mm = `BORE_DIA` + 0.6mm, 0.3mm radial overlap each side), which
cannot pass out through the bore. It only stops *outward* travel;
inward travel is stopped by the switch, and before the back shell is
fitted nothing stops the cap falling into the cavity. Ledge clearance
at the X button is 0.5mm nominal / 0.3mm worst case (incl. the 0.2mm
radial bore play); diagonal gap to the next flange is ~2.3mm nominal.
The 0.4mm stem is now just a short boss inside a deeper ring -- flagged
for the test print: check whether it is needed at all. Cap must be dropped
in from inside the shell cavity before the two shells are joined (an
assembly-order note, not modeled).

**Review fixes (PR #56, round 2):** the first version used a Ø11mm
solid flange. That both intruded ~0.5mm into `front_shell.scad`'s
`panel_ledge()` at the X button's position (only 5.0mm of clearance
there, board x 94 vs. the ledge's edge at board x 89) and left only
0.31mm between adjacent flanges on the diamond's 11.31mm diagonal
pitch -- less than the caps' own 0.4mm of bore play, so adjacent
flanges could touch/bind. `FLANGE_DIA` is now `BORE_DIA` + 0.6mm
(9.0mm as of round 3), clearing both. The flange is also now a 1.2mm-thick ring with
a Ø4.5mm relief pocket over the actuator, instead of a 0.2mm
single-layer disc: off-axis (beside the actuator, over the switch's
own housing) there's more real clearance than directly over the
actuator -- the switch housing sits an assumed 1.5mm lower there, per
the review -- so the ring's thickness draws on that off-axis budget
(2.0mm) instead of the tight 0.5mm on-axis one, while the stem passes
through the pocket to reach the actuator using the full 0.5mm on-axis
budget itself (minus only the 0.1mm working clearance).

**Not covered by this file:** the encoder's (SW303, EC11E18244AU) own
knob/shaft treatment, which `pilink-8hx.3`'s acceptance criteria also
names -- filed as a separate follow-up bead (`pilink-0ty`) rather than
addressed here; `pilink-8hx.3` stays open (not closed on this PR
alone) until `pilink-0ty` also lands, and `pilink-8hx.5` (fit
verification) now depends on `pilink-0ty` too. The bores' missing
entry chamfer (original bead text's "chamfered bores") was filed as
`pilink-ci0` and is now added in `front_shell.scad` (0.4mm x 45-degree
on the outer face only; see the `pilink-ci0` update below).

**Update (`pilink-ci0`): bore entry chamfer, fit math unchanged.**
`front_shell.scad`'s `button_cutouts()` now adds a 0.4mm x 45-degree
chamfer on the *outer* face (Z=0..0.4) of each bore: mouth Ø9.2mm,
straight Ø8.4mm bore from Z=0.4 on. The flange (Ø9.0, Z >= FACE_T = 2.0)
and `panel_ledge()` (Z >= FACE_T) both sit on the inner side, and the
display pocket is cut from the inner face (Z >= 1.2), so none overlap the
chamfer in Z; bore Ø8.4, flange Ø9.0 and the 0.3mm worst-case
flange-to-ledge margin at X are unchanged. Adjacent chamfer mouths
(diagonal pitch 11.31mm) stay 11.31 - 9.2 = 2.11mm apart. Not rendered
(OpenSCAD not installed).

**Update (`pilink-3ym`): flange-vs-ledge math re-checked, unchanged.**
The `panel_ledge()` clearance at the X button depends only on X button
x=94 (ledge edge at board x=89 -> 5.0mm, flange radius 4.5mm, 0.5mm
nominal / 0.3mm worst case) and the 8mm diamond pitch (11.31mm diagonal,
~2.3mm flange-to-flange). Both are identical for the restored diamond
(x unchanged, pitch unchanged, and board y 17..33 still lies inside the
ledge's y span 2..50). Only a stale `(94,34)` comment in
`button_plunger.scad` was updated.

**Update (`pilink-9ly`): caps stand 0.5mm proud at rest.** After a test
print the flush caps were too hard to feel and press, so the user asked for
about 0.5mm above the face. New Customizer parameter `CAP_PROTRUSION`
(0.5mm, `[Cap]` section): the head is now `FACE_T + CAP_PROTRUSION` =
2.5mm long and its outer face sits at face-frame Z = -0.5. The flange still
seats on the plate's inner face and the stem still starts there, so
`STEM_LEN` (1.15mm) and the stem tip's depth (3.15mm, 0.1mm short of the
actuator) are unchanged; an assert checks that. At full press the cap is
still 0.15mm proud (was 0.35mm recessed). The print plate lifts the parts
by `CAP_PROTRUSION` so the cap faces stay on the bed.

**Update (`pilink-ctx`): fit tuning round 2, after a print/press test of the
`pilink-9ly` caps.** These values replace the ones in the `pilink-9ly` note
and the cap/bore paragraph above:

- `CAP_PROTRUSION` 0.5 -> **1.0mm** (the user wanted more). The head is
  now 3.0mm long. As in `pilink-9ly`, only the head's outer end grows; the
  flange still seats on the plate's inner face. At full press the cap stays
  0.7mm proud.
- `CAP_CLEARANCE_PER_SIDE` 0.2 -> **0.15mm**, because the caps rattled
  radially. That is the tight end of the 0.15-0.2mm/side range the file
  cites. The cap goes from Ø8.0 to **Ø8.1mm** (`CAP_DIA` is now derived as
  `BORE_DIA - 2 * CAP_CLEARANCE_PER_SIDE`). The Ø8.4mm bore in
  `front_shell.scad` is unchanged. `FLANGE_DIA` (Ø9.0) follows the bore,
  so it is unchanged too. Less radial play only improves the flange
  worst cases (diagonal flange-to-flange is now ~2.0mm).
- `WORKING_CLEARANCE` 0.1 -> **0.05mm**, so there is less dead travel
  before the stem meets the actuator. `STEM_LEN` 1.15 -> 1.2mm and the stem
  tip moves to 3.2mm deep. This is the file's own judgement call, not
  measured on a print. It rests on the 0.1mm print showing dead travel, not
  preload, and on 3.0 + 1.2 = 4.2mm parts being whole multiples of
  0.1/0.2mm layers. 0.05mm is below ordinary FDM Z error, so it could
  preload a switch. If a button sticks or feels stiff on the next print,
  go back to 0.1. A new assert keeps it above zero.

## Back shell + rear fin stand (`back_shell.scad`, pilink-8hx.1, pilink-s98)

Covers the back half of the enclosure: PCB-mounting bosses (counterbored
for the shell screws since `pilink-8hx.7`; they used to hold heat-set
inserts), the 7mm (was 3mm, `pilink-9i4`) clearance cavity behind the PCB for the encoder's
through-hole leads, the rear USB-C cutout (no boss since `pilink-9i4`: the 7mm cavity
holds the connector), and (since `pilink-s98`) two triangular fins with
rubber-foot pads, printed in one piece with the shell. The base strip with
feet pockets and the glued two-leg A-frame described further down are gone
(history). The front shell (face, display window, button/knob openings)
is `pilink-8hx.2`'s separate file; the antenna mount is `pilink-8hx.4`'s.

Every dimension is pulled from, and cites, one of: the upright
desk-clock-form-factor ADR
(`../.planning/decisions/2026-11-15-upright-desk-clock-form-factor.md`),
the product layout proposal's section 6c
(`../docs/plans/2026-11-15-product-layout-proposal.md`), the real placed
PCB coordinates (`../hardware/README.md`'s "PCB layout" section), the
vertical USB-C receptacle finding
(`../.research/findings/2026-11-15-vertical-usb-c-receptacle-selection.md`),
and the enclosure aesthetic ADR
(`../.planning/decisions/2026-11-15-enclosure-aesthetic-direction.md`). The
file's own header comment explains its coordinate frames and lists a few
assumptions this bead had to make where no source doc pins a number down
yet (notably: the face/board vertical-offset mapping it adopts, and
treating this shell's own open rim as a stand-in "front edge" reference
for stand placement (then legs and a base strip), since the front shell's real base profile
doesn't exist yet).

The file now renders headlessly (OpenSCAD 2021.01) and is covered by
`scripts/check_fit.sh`; the printed fit check is still `pilink-8hx.5`.

### Single-file Customizer copy (`dist/back_shell_customizer.scad`, `pilink-c6z`)

Online configurators such as MakerWorld's Parametric Model Maker take one
`.scad` file and can't find a local `include <common.scad>`.
`dist/back_shell_customizer.scad` is a generated copy of `back_shell.scad`
with `common.scad` pasted in where the `include` was. OpenSCAD's `include`
is plain text substitution, so the copy evaluates exactly like the source.
The Customizer parameters (Stand / Fins / Feet / Fasteners / Printing / Styling / USB-C opening / Board / Render) stay at the top,
and the pasted constants land after `/* [Hidden] */`. There is one
deliberate difference: the copy's `PART` default is `back_shell` (the
printable part, shell plus fins), not the source's `assembly`, so a
published configurator downloads something you can print. `assembly` is
still in the dropdown. The override lives in `TARGETS` in
`make_customizer.py`, the generated file's header lists it, and
`back_shell.scad` itself keeps `assembly`.

- **Don't edit the copy.** Edit `back_shell.scad` / `common.scad`, then run
  `python3 enclosure/scripts/make_customizer.py`. Commit the regenerated
  file too. `scripts/check_fit.sh` runs `make_customizer.py --check` first
  and stops if the copy is stale.
- **The generator enforces these rules:** every `include` has to come after
  the `/* [Hidden] */` line, so the pasted constants don't show up as
  parameters. `use <...>` isn't allowed, and no `include <` / `use <` may be
  left in the code after inlining (a mid-line one, say; mentions in
  comments are fine). A default override has to match exactly one
  Customizer parameter line, and its value has to be one of that
  dropdown's options.
- **To upload it:** on MakerWorld, open Parametric Model Maker, create a
  model and upload `enclosure/dist/back_shell_customizer.scad` as the only
  file (no `common.scad`). The parameter panel shows the eight sections, and
  the default output is already the printable part, so no preset is needed.
- **Where it runs:** the target is MakerWorld's Parametric Model Maker, or a
  local OpenSCAD 2019.05 or newer. **Thingiverse's Customizer can't render
  it**: Thingiverse runs OpenSCAD 2015.03, and the file uses `assert()`,
  which arrived in 2019.05.
- **OpenSCAD version:** the file needs 2019.05 or newer (`assert`, list
  comprehensions with `let`, a `polyhedron()` built from computed point and
  face lists). Only 2021.01 has been tested. Reports differ on which build
  MakerWorld runs (2021.01 or a recent development snapshot), and either
  should render it. Nobody has tried it on the live site yet.

### Board revision toggle (`BOARD_REV`, `pilink-u01`)

`back_shell.scad` has a Customizer `[Board]` dropdown, `BOARD_REV`, `"A"`
(default) or `"B"`. Rev A is the board as fabricated and assembled (git tag
`rev-a`) and stays the default while Rev A boards are being printed and
fitted. Rev B is the unbuilt layout after `pilink-jro`, which moved J401
(USB-C) from board (61.25, 37) to (71.25, 37), i.e. face X 63.75 -> 73.75,
and J501 under the panel, and `pilink-d3o`, which raised J401 7.5mm up the
back to board (71.25, 29.5), face Q 16 -> 23.5. The toggle only moves the
USB-C opening and its `pilink-ipr` shroud (`J401_BOARD_REV_A` / `_B`): the
depth stack and the plug clearance don't change. Rev A renders exactly as
before the toggle existed (identical CSG tree). Rev B's opening edge is
7.5mm from the right fin's pad (27.5mm from the left one), inside the 5mm
assert; the shroud block (X 64.7..82.8, Q 17.1..30.4) stays 33.6mm from the
nearest boss. Rev B's higher plug moves the cable's table contact (6.3mm
boot, `FLOAT_GAP` 6, feet ignored, scad echo) from 36.8mm to **49.7mm**
along the cable, with no change to the stance or the tip-over margins
(J401's position is not in the mass model; the 0.33 g shroud moves 7.5mm). J501's move needs no shell change: the ribbon fold and
relief are the same and nothing in the front shell sits in the tail's run,
which `check_fit.sh --board-rev B` models and checks (below). A Rev B shell
is untested and only worth printing once a Rev B board exists.

### Front pads forward: `FRONT_FOOT_OFFSET` 6 (`pilink-dfr`)

**`FRONT_FOOT_OFFSET` 6 (was 0), user decision 2026-12-09**, after side-view
renders at 0 / 3 / 6 / 9 against the current stance (`FLOAT_GAP` 6, bottom
fill off). Each front pad's front edge moves from flush behind the body's
rear-bottom edge to 6mm ahead of it, under the bottom wall, so the front
rubber feet's front edges (the forward tipping edge) move from world Z
-1.40 to 4.60. Nothing else about the stance moves: the body's CoG is the
same (the fins are left out of it), the rear feet stay at `FIN_REACH` 45.

`check_fit.sh` mass model, LEAN 30, FLOAT 6, fill off (offset 0: the
`pilink-72x` run, 2026-12-08; offset 6: 2026-12-09, this branch):

| | offset 0 (before) | **offset 6 (now)** |
|---|---|---|
| front margin, no fins / with fins | 3.40 / 5.35mm | **9.40 / 11.29mm** |
| forward tilt before it tips | 5.2° | **14.1°** |
| back margin, tilt | 41.50mm, ~48° | 41.56mm, 48.1° |
| button press to tip it back | 3.65 N | 3.68 N |
| knob roll, nominal / worst | 3.28x / 1.93x | 3.30x / 1.94x |
| fins | 10.5 g | 11.0 g |

Body 82 g, CoG 37.3mm above the table, `COG_Q`/`COG_BZ` unchanged (model
28.28 / 10.79, no drift). The forward tilt-to-tip almost triples; the
backward side doesn't change (the press force and the knob margin move only
by the fins' extra 0.5 g). The scad's assert (CoG ahead of the front feet)
now trips below LEAN ~12 instead of ~22.6 (scad echo).

**The fin's front end follows the pad.** The fin's toe used to end at the
front foot's centre. At offset 0 that didn't show: a hull point on the fin
bottom at Z 0 carried the fin's front edge from the pad's front edge up
into the walls' corner. With the pad pushed forward, the rail stuck out
`FOOT_PAD_D/2 - FIN_T/2` (3.15mm) ahead of the fin's upright front end,
which left a notch between the rail's top, that end and the bottom wall
(visible at offset 3, clear at 6). The toe's two hull points (bottom, and
top inside the bottom wall) now sit at `FIN_TOE_Z` = `FRONT_FOOT_OFFSET -
FIN_T/2 - FOOT_HIDE`, so for any offset >= 0 the fin's front is one upright
face rising flush from the rail's front edge into the bottom wall. The 0.05mm
(`FOOT_HIDE`) set-back keeps that face from lying tangent to the rail's own
upright front, which would give CGAL coincident surfaces; it leaves a
0.05mm step at the rail's top. For offsets <= 0 the toe's points fall inside
the hull of the others, so the shape doesn't change: offset 0 renders
facet-for-facet the same STL as before this change. Below 0 the fin's
bottom still reaches Z 0 ahead of the pad, as before; following the pad
back would make the front edge overhang past 45° (at -10).

Checked: `PART=back_shell` renders (0 warnings, simple solid) at offsets
-3, 0, 3, 6, 9, 12, 15 (LEAN 30), -6 (LEAN 40) and 15 (LEAN 15, FLOAT 0),
and side renders at 0 / 3 / 6 / 15 / -6 were looked at. -10 needs LEAN > 40
to pass the tip-over assert, so it wasn't rendered. At LEAN 30 past offset
~8.8 the toe's top reaches under the front shell and `front_shell_zone()`
cuts it back to 0.4mm below it, as it already did for the pad past ~11.

**Not print-tested.** Like `pilink-ipr`'s stance, the 14.1° is a mass-model
estimate (assumed densities, not a weighed part); whether it fixes the
forward tipping is for a real print to show.

### Floating rail: `RAIL_OVERHANG` (`pilink-o9t`)

**New Customizer parameter. Default 22.5mm (user decision 2026-12-11, chosen
together with `ROOT_RAKE` 36.5 straight below — see "Raked root" for why).**
The fins read as bolted solidly
to the case. What a viewer actually sees planting into the case is the
fin's front upright, where the runner turns up into the bottom wall at the
front pad (`FIN_TOE_Z`); the big hypotenuse panel is behind the body.
`RAIL_OVERHANG` moves that upright back by its value while the runner and
the front pad stay exactly where `FRONT_FOOT_OFFSET` puts them, so the rail
reaches forward under the body on its own with daylight above it, and the
fin rises into the case further back.

How it's built (`back_shell.scad`, "Rear fin stand"): the upright's two hull
points sit at `FIN_POST_Z = FIN_TOE_Z - RAIL_OVERHANG`, and the two points that
carried the fin's front into the walls' corner and to Z 0 on the bottom are
pulled back to the upright when they'd be ahead of it. The runner isn't
touched: ahead of the upright its own ogee section (9.3mm wide on the bed,
3.95mm tall, a 2.9mm crest) is the cantilever that carries the front pad. A
concave fillet (`rail_root_fillet()`, radius up to 2mm, in the fins' Ø
`FIN_T` disc language) rounds the inside corner where the rail meets the
upright: that root carries the front foot's reaction as a bending moment,
and a sharp inside corner is where a crack would start. The fillet is kept
to half the daylight at the upright, so it never closes the gap. At 0 none
of this changes anything: `PART=back_shell`, `PART=assembly` and the
Customizer copy render the same facet set as before (8612 / 9124 / 8612
triangles, compared vertex for vertex). Runner only: with boss or flare pads
there's no rail to carry the front pad, so an assert stops the render.

LEAN 30, FLOAT 6, `FRONT_FOOT_OFFSET` 6 (scad echo; fins rendered alone and
weighed at 1.24 g/cm3; body 82 g, CoG world Z -4.80, 37.3mm above the table
from `check_fit.sh`):

| `RAIL_OVERHANG` | **0 (default, = before)** | 3 | 6 | 10 | 15 |
|---|---|---|---|---|---|
| upright's front face, world Z | 5.95 | 2.95 | -0.05 | -4.05 | -9.05 |
| upright rises into | bottom wall | bottom wall | back wall, at the rear-bottom edge | back wall | back wall |
| root fillet R | none | 1.5 | 1.07 | 2.0 | 2.0 |
| fin-to-body joint, side view | 42.6mm | 39.1mm | 33.8mm | 25.8mm | 15.8mm |
| fins (both) | 11.04 g | 10.90 g | 10.77 g | 10.47 g | 9.81 g |
| front tip margin, no fins / with fins | 9.40 / 11.29mm | 9.40 / 11.31 | 9.40 / 11.32 | 9.40 / 11.33 | 9.40 / 11.33 |
| rail root stress, 10 N on one front foot | none | 0.9 MPa | 2.6 MPa | 4.9 MPa | 7.7 MPa |

**The tip-over margin doesn't change.** The front feet don't move, and the
body CoG leaves the fins out. With the fins counted it rises by a few
hundredths: the material removed is ahead of the CoG.

**The daylight is small at this stance.** The rail's crest is 3.95mm above
the fin bottom, i.e. world Y -2.05 at `FLOAT_GAP` 6, and the body's lowest
point (the `REAR_EDGE_FLAT_W` flat on the rear-bottom edge) is at Y 1.08. So
the slot between rail and body is about 3.1mm at the rear-bottom edge,
growing forward as the bottom wall rises at 30° (5.5mm over the pad's front
edge) and backward up the back wall. A lower stance leaves less: at
`FLOAT_GAP` ~3 the crest reaches the flat, and below that the rail runs
into the bottom wall ahead of the upright (still one solid), so only the
stretch behind the body's rear edge stays open.

**Structure.** The cantilever itself is not the problem. The runner's
section is I = 27.6 mm4 (section modulus 17.7 mm3 at the bed side, the side
in tension), and it lies flat on the bed, so the bending runs along the
print lines, the strong direction. The table row is a 10 N load on one
front foot, applied at the foot's front edge (a hand pressing down on the
unit; standing on its own, each front foot carries ~0.4 N): 7.7 MPa at 15,
a small fraction of PLA's ~50 MPa, with under 0.1mm of deflection at the
tip (E 3.5 GPa). **The real cost is the fin's joint to the body.** Up to ~6 the
upright still rises into the bottom wall and the fin keeps most of its
joint. Past that it rises behind the body into the back wall, the wedge
that used to fill up to the walls' corner goes, and the joint shortens by
1 / sin(LEAN) = 2mm per mm: 42.6mm at 0, 25.8 at 10, 15.8 at 15, all of it
high on the back wall. The whole body then hangs on that edge, including
sideways loads (knob detent torque, a bump) that bend a 3mm-thin fin at
its root. 10 is plausible but worth a printed sample before trusting it.
15 is not recommended without one. Not modelled: impact (a knock on the
rail tip now has a free lever up to the upright), and creep.

**Printing.** No new overhang. The rail lies on the bed, the fillet faces
up, and the upright's front is vertical (unless `ROOT_RAKE` leans it, see
"Raked root" below). The bottom wall above the slot
already needs slicer support (`BOTTOM_FILL` off). That support now also
stands on the rail's crest inside a ~3mm slot, which may be fiddly to pick
out and may scar the crest.

Checked: `PART=back_shell` at 0.5, 3, 6, 10, 15 (LEAN 30), 8 (LEAN 40), 10
(LEAN 15, FLOAT 0, offset 6), 3 (offset 0) and 4 (offset 12) renders with
0 warnings as a simple solid. `check_fit.sh`'s fin sweep gained LEAN 30
FLOAT 6 at `RAIL_OVERHANG` 6 and 15, and LEAN 15 FLOAT 0 offset 6 at 10.
Side, close-up side, rear 3/4 and front 3/4 renders at 0 / 3 / 6 / 10 / 15
against master were looked at (not committed). **Not print-tested.**

#### Raked root: `ROOT_RAKE`, `ROOT_RAKE_STYLE` (`pilink-o9t`)

**New Customizer parameters. Default `ROOT_RAKE` 36.5, `ROOT_RAKE_STYLE`
straight (user decision 2026-12-11), alongside `RAIL_OVERHANG` 22.5 above.**
36.5 deg was picked to match the fin's own `FIN_TOP`-to-`FIN_POST_TOP` edge
angle from vertical (computed directly from those two points' world
coordinates, not estimated from a render): the raked face then reads as a
continuation of that edge rather than an arbitrary cut. `ROOT_RAKE_STYLE`
curved was considered but rejected at this overhang — curved's own ceiling
(`FIN_POST_TOP[1] <= FIN_TOP_Y - FIN_T`) is `RAIL_OVERHANG` ~21 regardless of
rake angle, well short of 22.5; straight's ceiling at 36.5 deg is ~39. At the
chosen defaults (scad echo): fin-to-body joint (side view) 24.7mm (vs 42.6mm
at `RAIL_OVERHANG` 0, 25.8mm at `RAIL_OVERHANG` 10 with no rake — i.e. the
rake recovers the joint back to roughly the 10mm-overhang baseline despite
more than doubling the overhang), daylight above the upright 13.5mm, root
fillet R 2 (max). **Not print-tested.** `RAIL_OVERHANG` costs joint:
past ~6 the upright rises into the back wall, and every mm further back
moves its top 2mm up the wall. `ROOT_RAKE` leans the upright's face forward
above the rail's top, so its top lands lower on the body, without moving the
rail: the pivot is the rail's top at `FIN_POST_Z`, so the rail's free run
there, the slot's opening at rail level and the cantilever carrying the
front pad stay what `RAIL_OVERHANG` makes them. `ROOT_RAKE` is the face's
steepest lean from vertical, which is also its print overhang (the fins
print standing on their bottoms, and the face leans out over the slot), so
an assert caps it at `PRINT_MAX_OVERHANG` (45).

Two shapes (`ROOT_RAKE_STYLE`):

- **straight**: the plate's front vertex line leans `ROOT_RAKE` through the
  pivot. Below the pivot it runs on back-down to the fin bottom inside the
  runner, so the plate's hull stays convex and nothing below the rail's top
  changes. The inside corner between rail and face closes to 90 - `ROOT_RAKE`;
  `rail_root_fillet()` follows it, but its radius is capped at half the
  rail's free run and half the face's free length (2mm at 15, 1.5 at 30,
  0.97 at 45).
- **curved**: the plate keeps its vertical upright and `root_web()` (a fan of
  hulls in the same disc language) fills ahead of it to a circular arc,
  vertical at the pivot and leaning `ROOT_RAKE` where it meets the body. The
  root corner stays 90 deg with the full 2mm fillet, made tangent to the arc.

At 0 neither shape changes anything: `PART=back_shell` at `RAIL_OVERHANG` 0,
6 and 10 and `PART=assembly` at 10 render the same facet set as before
(8612 / 9240 / 9240 / 9752 triangles, compared vertex for vertex).

LEAN 30, FLOAT 6, `FRONT_FOOT_OFFSET` 6, `RAIL_OVERHANG` 10. "Contact" is
the fin's cross-section at the body's outer surface, measured from the
rendered mesh (cut 0.05mm outside the back and bottom walls, per fin); the
echoed side-view joint is the embed-line measure the `RAIL_OVERHANG` table
uses:

| | `RAIL_OVERHANG` 0 | 10, upright | straight 15 | straight 30 | straight 45 | curved 30 | curved 45 |
|---|---|---|---|---|---|---|---|
| contact, per fin | 140.1 mm2 | **94.7 mm2** | 105.2 (+11%) | 111.2 (+17%) | 115.7 (+22%) | 105.5 (+11%) | 108.9 (+15%) |
| share of the area `RAIL_OVERHANG` 10 lost | | 0 | 23% | 36% | 46% | 24% | 31% |
| side-view joint (scad echo) | 42.6mm | 25.8mm | 31.4 | 34.6 | 37.0 | 32.7 | 34.7 |
| slot height at the upright (rail top to body) | 5.5mm | 9.1mm | 6.2 | 4.5 | 3.3 | 6.2 | 5.3 |
| root fillet R | none | 2.0 | 2.0 | 1.5 | 0.97 | 2.0 | 2.0 |

**What it buys.** Straight 30 to 45 wins back about a third to a half of
the contact area that `RAIL_OVERHANG` 10 cost: a real gain, not a rounding
error, but not a full recovery (115.7 vs 140.1 at 0). The added contact is
all at the joint's lower end, nearest the rail, which is where a fin
bending under a sideways load is most stressed. The visible cost: the slot's
opening at rail level is unchanged (the rail still runs 10mm on its own),
but the slot gets shallower towards the upright. At straight 45 the face
meets the body right at the rear-bottom flat and only a small triangle of
daylight is left behind the body's rear edge; straight 30 is a middle
ground (the face then leans the same 30 deg as the back wall, the other
way, so the slot behind the rear edge is a symmetric V).

**Straight vs curved.** For a given overhang limit the straight face reaches
furthest: any face that starts at the pivot and never leans more than
`ROOT_RAKE` stays behind the straight line at `ROOT_RAKE`, so it meets the
body higher. The arc spends its lower part near vertical, which is why
curved 45 lands between straight 15 and 30 on contact. What it gives back:
a deeper, softer-looking slot and a square, fully filleted root corner at
the rail (straight 45's inside corner is a 45 deg notch with a <1mm round).

**Printing.** Both shapes print without support up to `ROOT_RAKE`: the
straight face is a constant overhang, the arc's overhang grows from 0 at
the root to `ROOT_RAKE` at the top, and the root fillet faces up. The face
meets the back wall in a pointed V (30 + `ROOT_RAKE` deg), whose two sides
lean at most `ROOT_RAKE` and 30 deg, so it is self-supporting, like a
teardrop hole's point. Rounding that top corner of the slot was considered
and left out: any round there has a horizontal crown, i.e. a short bridge
over the slot, which neither shape needs. The bottom wall above the slot
still needs slicer support with `BOTTOM_FILL` off, as before.

Checked: `PART=back_shell` renders with 0 warnings as a simple solid at
`RAIL_OVERHANG` 10 with straight 15 / 30 / 45 and curved 30 / 45, at
`RAIL_OVERHANG` 3 with straight 20 and curved 30 (the face then meets the
bottom wall), 6 / straight 20, 15 / straight and curved 45, LEAN 40 /
`RAIL_OVERHANG` 8 / straight 45, and LEAN 15 FLOAT 0 / 10 / curved 30. The
asserts stop `ROOT_RAKE` with `RAIL_OVERHANG` 0, `ROOT_RAKE` past
`PRINT_MAX_OVERHANG`, and a face that would reach the bottom wall ahead of
the front pad's front edge (`RAIL_OVERHANG` 3 / straight 30 does: the face
would end at Z 6.2, past the pad at 6.0). `check_fit.sh`'s fin sweep gained LEAN 30 FLOAT 6 at
`RAIL_OVERHANG` 10 with straight and curved 45 and at 3 with straight 20,
and LEAN 15 FLOAT 0 (offset 6) at 10 with curved 30. Close-up and full side
views at `RAIL_OVERHANG` 10 (upright, straight 15 / 30 / 45, curved 30 / 45)
were looked at (not committed). **Not print-tested.**

### Raised stance and USB-C shroud (`pilink-ipr`)

Two changes the user asked for together (2026-12-08), both in
`back_shell.scad`.

**Raised stance: `FLOAT_GAP` 6 (was 0).** The user reported the USB-C
cable interfering with the table and tipping the unit. `FLOAT_GAP` makes
the fins reach further below the body, so the body, and J401 with it, sits
higher while the feet stay on the same table. (`FOOT_H` is display only and
changes nothing printed.) The first cut used 8. The owner then picked 6 as a
middle ground after seeing the tip-over numbers below, and plans to add rear
ballast later as separate work (`pilink-19v` tracks the remaining stability
gap). What 6 changes:
- A 6.3mm cable boot leaving J401 along its axis (30° below horizontal)
  reaches the table **36.8mm** along the cable, up from 24.8mm (40.8 at 8;
  scad echo, feet ignored, so the real figure is a little more).
- The printed part is 59.7mm tall standing on its fins (was 53.7).
- The bottom fill (`pilink-8hx.11`) reaches down to the bed and closes
  the float under the body, as documented below. Its rear face sticks
  out 6mm behind the rear-bottom edge at the bed, and it weighs more:
  body 87 g, was 85; fins 10.5 g, was 9.0. (Since `pilink-72x` the
  fill is off by default and the float is open again; see "Printing".
  Without it, `check_fit.sh` 2026-12-08: body 82 g, CoG Q 28.28 / bz
  10.79, 37.3mm above the table; front margin 3.40mm (5.35 with the
  fins), 5.2° to tip forward; back 41.50mm (the scad's own echo gives
  43.45mm here -- the two use different contact models, and this
  predates `pilink-72x`); button press to tip back 3.65 N; knob roll
  3.28x / 1.93x. The table below is with the fill.)
- Static tip-over from the `check_fit.sh` mass model (CoG vs the feet,
  the shroud's mass included), run 2026-12-08 on master and on this branch:

  | | master (FLOAT 0) | FLOAT 8 (first cut) | **FLOAT 6 (now)** |
  |---|---|---|---|
  | body CoG, local Q / bz | 27.73 / 10.67 | 26.10 / 9.88 | 26.50 / 10.12 |
  | CoG above the table | 30.7mm | 36.9mm | 35.4mm |
  | front margin (no fins / with fins) | 3.22 / 5.01mm | 3.09 / 5.00mm | 3.08 / 4.96mm |
  | forward tilt before it tips | 6.0° | 4.8° | 5.0° |
  | back margin, tilt | 41.84mm, 53.7° | 41.85mm, 48.6° | 41.89mm, 49.8° |
  | button press to tip it back | 7.45 N | 3.39 N | **3.90 N** |
  | knob roll, nominal / worst | 3.28x / 1.93x | 3.54x / 2.08x | 3.48x / 2.05x |

  The front margin hardly moves. The scad's own echo said 3.33 at every
  `FLOAT_GAP` while `COG_Q`/`COG_BZ` still held the FLOAT 0 values; they
  are re-measured at 6 (26.5 / 10.12). But the CoG sits higher, so the
  tilt it takes to tip forward drops from 6.0° to 5.0°. The bigger change
  is backwards: a button press (along the face normal, at the A/B/X/Y
  diamond) now acts 6mm higher above the rear feet. Its arm grows from 5.1
  to 10.3mm, and the force to tip it back drops from 7.45 N to 3.90 N.
  That's still above the ADR's ~2.5 N press estimate, but the margin is
  much thinner; the planned rear ballast is meant to win it back. The
  shroud's 0.33 g (Q 16.5, bz 3.3) moves the CoG by 0.003mm, so all of the
  above is the raise.
- **What that model doesn't cover:** it is static, gravity only. A cable
  pulling sideways or backwards on J401 now acts 6mm higher above the
  table, so the same pull has more leverage to tip the unit than before.
  The raise trades the cable dragging on the table for that. Nobody has
  measured either effect.
- It's the `FLOAT_GAP` slider in the Customizer `[Stand]` section, so
  retune it after a real test with a real cable. Re-measure `COG_Q` /
  `COG_BZ` (`check_fit.sh` WARNs past 0.5mm) when you do: the fill's size
  follows `FLOAT_GAP`.

**USB-C shroud (`USBC_SHROUD`, Customizer `[USB-C opening]`).** From
outside you could see past J401 into the cavity. The plug opening is sized
for a max-spec plug overmould (12.35 x 6.5) and ran straight through the
2mm back wall, but the connector's shell behind it is only 9.0 x 3.2. A
straight-in view saw ~68 mm² of the PCB's back round the shell. Now a
solid block sits on the back wall's inner face round the opening:
- The plug opening (now **15.7 x 9.9**: +`USBC_OPENING_GROW` 1.25 per
  side over the old 13.2 x 7.4, ~1.7 per side round a max-spec overmould)
  runs from the outer face
  to a **step 2.8mm deep**: 0.3 behind the receptacle's mating face (2.5).
  A mated plug's overmould can't pass the mating face, so it never reaches
  the step. The 0.3 covers a receptacle sitting a little low.
- Why 15.7 x 9.9: the first cut grew the opening 0.5 per side (14.2 x
  8.4, 0.93 per side round the overmould), since the plug now runs 0.8mm
  further down it before the step. Looking at that render, the owner
  thought the cable looked like it might catch the shroud. It didn't by the
  numbers, but a printed part should read as clearly clear, so it grew to
  1.25 per side (pilink-ipr review, 2026-12-08). That's the middle of the
  +0.5..1mm-more range the owner asked for, and in total 2.5mm wider and
  taller than the old opening. The collar doesn't change; only
  the step round it widens (2.85 per side, was 2.1), and the block grows
  with the opening (wall 1.2 round it).
- From the step a **collar** 1.5mm deep (`USBC_SHROUD_DEPTH`) hugs the
  shell: **10.0 x 4.2, R 0.5**, the 9.0 x 3.2 shell grown by
  `USBC_SHROUD_CLEARANCE` **0.5** all round. The 0.5 covers the back
  shell's float on the board (seam lip 0.15, board holes ~0.1), the
  connector's float in its plated holes (~0.1), the shell's width (the
  finding re-measured ~9.2 off the drawing) and FDM holes printing small:
  worst case ~0.55, RSS ~0.3. The collar ends 4.7mm above the PCB, so it
  only surrounds the plain shell at the connector's top, clear of the
  pads and peg tabs at the board.
- **Result:** straight in, only the 0.5mm ring round the shell still shows
  the cavity: ~13 mm², was ~68. More than 18° off axis (atan 0.5/1.5; 31°
  looking past the top) the ring shows the collar's wall instead.
  `check_fit.sh` measures J401's envelope 0.50mm from the shell (was 2.16).
- **Assumed:** the shell's corner shape. Neither the finding nor the
  footprint gives it (rectangles only), so the collar is the offset of a
  square-cornered 9.0 x 3.2 box, the same box `check_fit.py` models. USB-C
  shells are normally obround. If this one is, the ring is wider at the
  four corners (up to ~1.2mm on the diagonal for R 1.6 ends), and
  `USBC_SHELL_CORNER_R` can be set from a measured part to close them.
- **Printing** (upright on the fins, leaning 30°; same n_y test as the
  faceted rear face): the step face and the opening's walls face down at
  60° from horizontal and the collar's inner face points up: fine. As plain
  faces, the opening's ceiling, the collar's ceiling and the block's
  underside would face down at 30°, which needs support (the old opening's
  2mm ceiling did). All three are drafted 15° (`45 - LEAN_DEG`), rising
  going inward, so they sit at exactly 45°, like the bottom fill's chamfers.
  The outer opening keeps its size, and the collar is tightest at the step,
  where it hides the cavity. Asserted for any `LEAN_DEG`. Measured on the
  printable STL, the downward faces round the opening are now all at 45° or
  steeper (233 mm²). Before, 25 mm² there was at 30°.
- Asserts: overmould clearance >= 0.4 per side, collar to shell >= 0.3,
  step >= 0.2 behind the mating face, the collar >= 1.0 inside the opening,
  >= 2mm above the PCB, the block clear of the walls and >= 1mm from every
  boss (32mm), both print angles.
- `USBC_SHROUD = false` gives the plain opening (still drafted, still
  15.7 x 9.9) cut straight into the cavity.

Not verified: a printed fit with a real cable (does every plug seat past
the 15.7 x 9.9 opening and the step, and does the collar clear the real
connector after assembly tolerances), the shell's real corner shape, how
the 45° drafted faces print, and the tip-over behaviour of a real unit with
a real cable at the taller stance.

### Rear fin stand (`pilink-s98`)

User design, 2026-11-17. Replaces the two glued splayed legs (and their
bosses/peg/socket) and the base strip (with its feet pockets and ballast
reserve). Two flat triangular fins stand off the back wall at the old
base-strip feet positions (face X = FACE_W/2 +/- 30 = 33.75 / 93.75), each
running from the back wall's bottom edge up to `FIN_TOP_Q` = 40mm up the
back and back to a rear foot `FIN_REACH` = 45mm behind the body's
rear-bottom edge (user decision 2026-11-17; the first cut used 37, the old
legs' foot setback). Fins are `FIN_T` = 3mm thick;
the foot pads are 9.3mm wide (`FOOT_DIA` 6.5 + 0.4 recess clearance + 2 x
1.2 rim), with a Ø6.9 x 0.6mm centring recess under each foot.

**Fin and pad form (user review 2026-11-17).** The first cut's pads read as
bolted on: a 45° cone under a square-ended plate, and the front pads hung
off the bottom plate ahead of the fins. Now each fin is the convex hull of
thin Ø3 horizontal discs on its side-view outline: flat bottom (it prints on
it), half-round ends, rounded hypotenuse edge. Its bottom edge runs from the
rear foot's centre forward to the front foot's centre, and both ends are
upright half-rounds on the foot axes. At the rear the fin rises from the
pads as a short upright heel (`HEEL_H`, the pad height, 3.95mm), then rolls
over a `FIN_TIP_R` = 6mm arc into the hypotenuse: no acute tip, no step at
the pad's edge. At the front (user decision 2026-11-17, with LEAN 25) the
pad sits wholly behind the body's rear-bottom edge, under the fin, its front
edge flush with that edge, and the fin runs **solid** from the pad up to the
back plate: two extra hull points (one on the fin bottom whose disc reaches
Z 0, one at the walls' embedded corner) fill the wedge between the front
end and the back plate leaning away above it, which an earlier cut left as
a notch. (Since `pilink-dfr` the default pad sits 6mm forward of that edge
and the fin's front end follows the pad's front edge; see "Front pads
forward" above.)

**Foot form: the runner (user decision 2026-11-18, variant A).** The
previous cut's pads (a Ø9.3 x 1.6 disc with a concave fillet up to a Ø3
neck) still read as knobs stuck under the fin. Three alternatives were
rendered side by side (`FOOT_STYLE`: `boss`, a round bun on each foot axis;
`flare`, the fin's bottom edge widening into each pad over
`FOOT_FLARE_LEN`; `runner`) and the user picked **`runner`**, the default:
each fin's whole bottom edge, from the rear foot's centre to the front
foot's, is one 9.3mm-wide rail with both feet recessed in it. All three
share one section, an ogee with no flat disc lip: a short upright outer side
(`FOOT_PAD_T` 0.8mm), a convex round (`FOOT_PAD_ROUND` 1.6mm) and a concave
fillet (R 1.55, the rest of the 3.15mm overhang beyond each fin face) that
runs tangent into the fin face. The rail is one polyhedron of stacked
horizontal rings (each the hull of the two foot circles, grown by the
section's overhang at that height), every ring inside the one below, so it
prints upright without support; its top ring is buried 0.05mm inside the
fin plate. At the front the rail's front edge stays upright up to the pad's
full height, inside the body's rear-bottom corner, so the rail runs up into
the corner instead of ending in a rim in front of it. Thinnest material
over a recess: 1.75mm (assert >= 0.8). `boss` and `flare` stay selectable
in the Customizer (same section code, no extra parts); only `runner` is
covered by `check_fit.sh`'s sweep. With `FRONT_FOOT_OFFSET` > 0 the
toe instead runs forward under the bottom wall (embedded in it) to the pad's
front edge (to the front foot's centre before `pilink-dfr`). The fins' edges against the walls are embedded ~1.6mm
(enough that the rounding stays inside the wall; outside it they are the
full 3mm), and everything is clipped against the cavity, the USB-C opening
and the insert pockets, so nothing reaches inside whatever the parameters.
They are also kept `FRONT_SHELL_CLEARANCE` (0.4mm) clear of the front shell,
which matters only for a front pad pushed far forward (`FRONT_FOOT_OFFSET`
>~ 11; for the fin's toe, >~ 8.8 at LEAN 30).

**Two pads per fin, not one.** The brief said "a foot pad per fin". One pad
per fin is two contact points, i.e. a line: the body would rock front to
back over it at any lean. A pad at each end of each fin's bottom edge is the
minimum stable stance (a rectangle of four feet). **Confirmed by the user
2026-11-17.**

**Parameters.** All user-tunables are at the top of `back_shell.scad`,
before `include <common.scad>`, with OpenSCAD Customizer annotations
(`/* [Stand] */`, `/* [Fins] */`, `/* [Feet] */`, `/* [Fasteners] */`,
`/* [Printing] */` (`PRINT_MAX_OVERHANG`, `BOTTOM_FILL` (off since `pilink-72x`), `pilink-8hx.11`; `REAR_EDGE_FLAT_W`, `pilink-72x`), `/* [Render] */`,
`// [min:step:max]` ranges, a description line above each; derived values
live under `/* [Hidden] */`): `LEAN_DEG` (30, the single lean variable,
user decision 2026-12-02 after the printed sample tipped over too easily at
the 2026-11-17 value of 25, `pilink-8hx.10`; slider 8..40, but with the
default front pads the CoG is ahead of them below ~12 (scad echo; ~22.5
with the pre-`pilink-dfr` offset 0) and the assert stops the render: raise
`FRONT_FOOT_OFFSET` for a smaller lean),
`FLOAT_GAP` (6 since `pilink-ipr`, see above; 0 = fin bottoms flush with the body's lowest edge, which with
the body leaning back is the back wall's bottom-outer edge; the float then
comes from the feet alone), `FIN_T`, `FIN_OFFSET_X`, `FIN_TOP_Q`,
`FIN_REACH`, `FOOT_DIA` (6.5, the user's feet), `FOOT_RECESS_DEPTH`,
`FOOT_RECESS_CLEARANCE`, `FOOT_PAD_RIM`, `FOOT_STYLE` (runner),
`FOOT_PAD_T`, `FOOT_PAD_ROUND`, `FOOT_FLARE_LEN` (flare only),
`FRONT_FOOT_OFFSET`
(the front pad's front edge relative to the rear-bottom edge, + =
forward under the body; 6 by default since `pilink-dfr`, was 0 = flush
behind it; derived from the pad diameter so it holds for any
`FOOT_DIA`/rim/clearance and any lean; slider -10..15), `RAIL_OVERHANG`
(how far the runner reaches ahead of the fin's front upright; 0 by default,
slider 0..15, runner only, see "Floating rail" above), `ROOT_RAKE` and
`ROOT_RAKE_STYLE` (the upright's face leaned forward above the rail, 0..45
deg, straight or curved; 0 by default, needs `RAIL_OVERHANG` > 0, see "Raked
root" above), `FIN_TIP_R` (6, the rear tip's round-over),
`FOOT_H` (display only: the assembly view's rubber feet; no printed geometry
uses it), `SHOW_FEET`, `PART`. Asserts stop a render that would put a fin
above or beside the body in the front view, crowd the USB-C opening (< 5mm),
leave the pads too thin over their recesses, or put the CoG ahead of the
front feet. A Customizer parameter set applied from the CLI (`-p/-P`) takes
effect. For a single-file online configurator (MakerWorld Parametric Model
Maker), `common.scad` has to be inlined first (`pilink-c6z`).

**Regenerates from LEAN_DEG / FLOAT_GAP.** `check_fit.sh` renders the
printable part at LEAN 25 / 30 x FLOAT 0 / 5 and LEAN 40 x FLOAT 0 with the
default front pads (`FRONT_FOOT_OFFSET` 6 since `pilink-dfr`, 0 before), and
at LEAN 15 x FLOAT 0 / 5 (offset 6) and LEAN 20 x FLOAT 0 (offset 3), which
the offset-0 pads couldn't stand at:
all eight are watertight, the fin bottoms land at Y = -FLOAT_GAP and the rear
end at Z = -49.65 in every case (side- and front-view PNGs were also looked
at). Since `pilink-o9t` the sweep also covers `RAIL_OVERHANG`: LEAN 30
FLOAT 6 at 6 and 15, and LEAN 15 FLOAT 0 (offset 6) at 10; and `ROOT_RAKE`:
LEAN 30 FLOAT 6 at `RAIL_OVERHANG` 10 with straight and curved 45 and at 3
with straight 20, and LEAN 15 FLOAT 0 (offset 6) at 10 with curved 30.

**Front view.** The fins themselves are hidden behind the body. What a
straight-on (horizontal) front view can see, per `check_fit.sh` (body box
swept back and subtracted from the part; what sits directly behind a front
pad's upright side is counted as hidden by it):

| LEAN (front offset) | FLOAT 0 | FLOAT 5 |
|---|---|---|
| 15 (6) | front pads only, up to 1.58mm above the fin bottom | fin bottoms + pads below the body, up to 6.57mm above the fin bottom |
| 20 (3) | front pads only, up to 1.07mm | not rendered |
| 25 (6) | front pads and toes, up to 2.77mm | up to 7.75mm |
| **30 (6, default since `pilink-dfr`)** | front pads and toes, up to 3.44mm | up to 8.41mm |
| 40 (6) | front pads and toes, up to 4.97mm | not rendered |

(`check_fit.sh` 2026-12-09, `pilink-dfr`. Before it, with the pads at offset
0: nothing visible at FLOAT 0 for LEAN 25/30/40, and up to 5.85 / 5.98mm at
FLOAT 5; LEAN 15 FLOAT 5 was 5.74mm while the toe stopped at the foot's
centre.) With the offset-0 pads wholly behind the rear-bottom edge (pad Z
-9.3..0) nothing printed showed in a dead-level front view at FLOAT 0. At
offset 6 the pads and the fins' toes sit under the bottom wall, which rises
towards the front, so a level view sees them below it. At the FLOAT 6
default the fins show below the body anyway; the toe only carries each fin's
3mm-wide column about 2mm further up against the bottom wall's underside (to
world Y ~3.4, side-by-side front renders). Seen from above the face normal
(a seated user looking down) all of it is behind the body.

**Front pads wholly behind the body: why LEAN 25, then 30.** The first review asked
for each front pad to sit entirely under the fin, behind the rear-bottom
edge. At LEAN 15 that tips forward (CoG 2.6mm *ahead* of the edge, the
rubber feet's front edges 1.4mm behind it), so the previous cut pushed the
pads forward under the body. The user then chose LEAN 25 (2026-11-17,
compared side by side at 20/25/30), which moves the CoG 2.7mm *behind* the
edge, and the pads went back under the fins, flush behind the edge. The
forward margin was thin and the user accepted it ("worst case I re-print
it"). **The printed sample then tipped over too easily (user test,
2026-12-02), and the user chose LEAN 30 (`pilink-8hx.10`)**, which puts the
CoG 5.4mm behind the edge, the pads unchanged. Each +1 on
`FRONT_FOOT_OFFSET` buys ~1mm of margin and puts the pad 1mm further under
the body.

**`pilink-crd` (2026-12-05):** with the front cavity 0.75mm deeper the body
CoG moved forward to bz 10.65 (Q 27.88), body 85 g: front tip margin
**3.32mm** at LEAN 30 (was 3.78), 5.06mm with the fins; button press to tip
back 7.57 N. `back_shell.scad`'s `COG_BZ` follows. The paragraph below is the
earlier run.

**Tip-over margin (default config, LEAN 30; `check_fit.sh` re-run
2026-12-02, `pilink-8hx.10`).** Mass model in `check_fit.py`:
rendered shells, knob, plungers and antenna mount at 1.24 g/cm³ solid, PCB
slab FR4 1.85, component envelope boxes 1.0, display stack box 0.9 (~7.4 g; since `pilink-crd` the real 2.3mm panel slab at 1.35, same mass),
M2 screws steel, brass inserts 8.5: body 83 g, fins 9.0 g (runner feet;
shorter at LEAN 30 than the 9.3 g at 25). Body CoG (no fins) at Q 28.39 /
bz 10.21 (local, lean-independent; the scad's `COG_Q`/`COG_BZ` 28.40 / 10.20
are within 0.02) = world Z -5.35 at LEAN 30, i.e. 5.4mm **behind** the
rear-bottom edge; 31.1mm above the table (FOOT_H 2.0). Feet contact runs Z
-48.25 .. -1.40 (`FIN_REACH` 45, `FRONT_FOOT_OFFSET` 0), unchanged by the
lean.

**With the bottom fill (`pilink-8hx.11`, `check_fit.sh` 2026-12-02).** The
fill adds ~1.5 g (solid) ahead of the rear-bottom edge. Body 84 g, CoG at Q
27.88 / bz 10.11 (`COG_Q`/`COG_BZ` updated to 27.9 / 10.1; the fill follows
the lean, so these now move slightly with it), world Z -5.18, 30.6mm above
the table. **Front margin 3.78mm** (~7.0° of tilt; 5.49mm with the fins;
scad echo 3.80), ~1.2mm at LEAN 25, negative below ~22.6. Back 41.4mm
(~53.5°). Button press to tip back: 7.42 N. Knob roll: 28.7 N.mm
restoring, 3.31x nominal / 1.95x worst case. The list below is from before
the fill (`pilink-8hx.10`).

- **Front: 3.95mm** (CoG without fins, the conservative case; the scad's
  rounded `COG_Q`/`COG_BZ` echo 3.97): the body tips forward after ~7.2° of
  forward tilt (was ~2.4° at LEAN 25). Counting the fins' own mass (CoG Z
  -7.08) it is **5.68mm**. Still an estimate (densities, not a weighed
  part); whether it is enough in practice is the reprint's call. It shrinks
  with the lean, ~0.5mm per degree: 1.36mm at LEAN 25 (scad echo),
  negative below ~22.5 (the assert stops the render); raise
  `FRONT_FOOT_OFFSET` by the shortfall.
- **Back: 41.2mm** (CoG with fins): ~53° before it tips back.
- **Button press:** a press along the face normal at the A/B/X/Y diamond
  tips it back over the rear feet at ~7.3 N (7.27; the press now points
  further down, so its moment arm about the rear feet is only 5.1mm), well
  above the ADR's ~2.5 N press estimate; the feet would slide first. The
  ADR's physical feet test still decides.
- **Knob detent torque (roll sideways over one fin's feet):** restoring
  moment 0.90 N x 31.4mm = 28.2 N.mm (the CoG sits 1.86mm left of the face
  centre, towards the knob, so the left feet are the near side) against the
  detent torque's roll component T cos(30°): 8.7 N.mm nominal (10 mN.m),
  14.7 N.mm worst case (17 mN.m). **~3.3x nominal, ~1.9x worst case.** The
  ADR's two legs at +/-40mm gave about 3x; the fins' feet are at +/-33.25mm
  (outer edges) on a lighter body.

*Superseded, at LEAN 25 (kept for the record):* body ~81 g (83 g after
`pilink-8hx.7`), fins ~9.3 g; body CoG world Z -2.71 (-2.74 after
`pilink-8hx.7`), 2.7mm behind the rear-bottom edge, 31.4mm above the table.
Front margin 1.31mm without fins (1.34 after `pilink-8hx.7`; ~2.4° of
tilt), 3.33mm with them; back 43.5mm (~54°); button press to tip back
~4.3 N; knob roll 27.6 N.mm restoring vs 9.1 / 15.4 N.mm (T cos 25°),
~3.0x nominal / ~1.8x worst case. The printed sample at this lean tipped
over too easily (2026-12-02).

`back_shell.scad` carries the body CoG as `COG_Q`/`COG_BZ` and echoes both
margins for whatever LEAN/feet are chosen; `check_fit.sh` WARNs if those
constants drift >0.5mm from the mass model.

**Clearances.** USB-C (J401 exits the rear at face X 63.75, Q 16 on Rev A; X 73.75, Q 23.5 on Rev B, see `BOARD_REV`): a
max-spec 12.35 x 6.5 plug overmould run 60mm straight back clears the fins
by ~19.2mm; a 12.35mm-wide cable corridor from the exit down to the table
and 100mm back clears them by ~19.2mm (opening edge to fin plate 21.9mm,
to pad 18.75mm, per the scad echo). The fins run at a constant X, so this
holds along the whole cable run. Antenna pigtail notch (internal, top wall,
face X 107..114): ~19.2mm to the nearest fin. Fins vs the front shell
~5.0mm (`check_fit.sh`, 2026-12-02) (the 0.4mm `FRONT_SHELL_CLEARANCE` clip is not reached at the
default); vs PCB + every envelope body 3.8mm; vs the back cavity: outside
(clipped flush where the fin's embedded edges reach the cavity). With
FLOAT 0 the table sits `FOOT_H - FOOT_RECESS_DEPTH` (1.4mm with 2mm feet)
below the body's lowest edge. At LEAN 30 the USB-C axis points 30° below
horizontal and a 6.3mm boot meets the table ~24.8mm along it with the feet
ignored (scad echo; ~30mm at the old LEAN 25; the table is lower with feet).
At the `FLOAT_GAP` 6 default since `pilink-ipr` it is 36.8mm (Rev A; 49.7mm on Rev B, whose J401 sits at Q 23.5 since `pilink-d3o`).

**Printing.** One part, upright on the fin bottoms, as it stands on a desk
(`export_enclosure.py` writes `stl/back_shell.stl` that way: fin bottoms on
the bed, 53.7mm tall at the defaults, from the LEAN 30 render; 55.2mm at
LEAN 25). The fins (bottom on the bed, flat
vertical sides, hypotenuse facing up, its rounded edges and heel arc; the
filled front wedge only meets the back plate from below), the runners' ogee
section (every layer inside the one below), the recesses (a Ø6.9 bridge
0.6mm above the bed) and the back wall's outer face (30° from vertical)
need no support. The bottom wall does again since `pilink-72x` (below):
the bottom fill that carried it from `pilink-8hx.11` is off by default.
The rest of the list is the interior. Numbers are
at LEAN 30, from the rendered STL (downward-facing triangles grouped by
surface angle from horizontal), not from a slicer.

- **Bottom wall (outside): slicer support, onto a bed-parallel flat
  (`pilink-72x`, default since 2026-12-08). Print-tested by the owner
  (reported 2026-12-09): it worked.** The user turned the bottom fill off: at `FLOAT_GAP` 6
  it is an 11.2mm-tall, 123.5mm-wide 45° ramp under the body, and the
  restyling options (pleats, an arcade, hip ends) weren't wanted. So the
  underside needs slicer support again, which is the configuration that
  printed badly on 2026-12-02 (then at FLOAT_GAP 0). As an attempt to fix
  that, the knife-sharp bottom-rear edge, where that support used to start,
  is cut back to a flat parallel to the bed (`REAR_EDGE_FLAT_W` 2.5mm
  front to back, Customizer `[Printing]`; world Y 1.08, Z -0.63 .. 1.88),
  so the support's top interface lands on a flat face. 2.5mm is a little
  more than one support line spacing (~2-2.5mm in common slicer defaults),
  and it can't grow much: 1.65mm is left between the flat and the cavity's
  inner corner (asserted >= 1.2). Only applied with `BOTTOM_FILL` off.
  - **What the slicer now has to support** (printable STL, `PART =
    "back_shell"`, downward faces below the rim edge, the four foot-recess
    ceilings left out): **1316 mm²** = the 299 mm² flat (0°, Y 1.08, X
    0.8..126.8, interrupted by the two fins) + 1017 mm² of the 30°
    underside (Y 1.08..5.2). Supports run from the bed (Y -6) up 7.1mm
    (to the flat) to 11.2mm (the rim edge), across the full width between
    the fins and outside them. For comparison: `BOTTOM_FILL` on: 0 mm²
    (its chamfers sit at exactly 45°); fill off without the flat: 1275
    mm², all at 30°, starting at the sharp edge (Y 0). Everything else
    under the body prints: the bottom corner clips (52°), the back wall
    (60°). The interior list below is unchanged.
  - **Test print (owner, reported 2026-12-09):** printed with slicer
    support under the bottom wall (fill off, flat in place), it worked, and
    the owner decided to drop the bottom fill. That is one print on one
    printer/slicer setup; nobody compared the flat against the plain sharp
    edge, so how much of the improvement over 2026-12-02 is the flat is not
    known. The flat is itself a 0° face, so it needs support; the change is
    only in what the support grips.
  - **Fin fronts:** with the fill gone, the runner's front end (an upright
    rounded nose at Z 0, 3.95mm tall) stands free under the body. At
    FLOAT_GAP 0 it was inside the body's corner, and at FLOAT_GAP 6 with
    the fill it was swallowed by the fill's rear face. Above it the fin's
    front edge leans forward ~14° up to the body (hull from the bottom disc
    to the embedded wall corner), so at the rail's top it is ~1.0mm ahead of
    the nose. That is a small visible mismatch, not an overlap, gap or
    non-manifold edge; both faces print (the leaning edge faces down at
    76°).
- **Bottom wall (outside), with `BOTTOM_FILL` on: bottom fill, no support
  (`pilink-8hx.11`; off by default since `pilink-72x`).**
  The wall's underside rises off the bed at `LEAN_DEG` from horizontal
  (30°, i.e. a 60° overhang) from the rear-bottom edge to the rim's bottom
  edge, w_y(0, `BACK_RIM_BZ` 10.4) = 5.2mm up and 9.0mm forward. Printed
  with slicer support under that 0..5.2mm wedge, the bottom came out badly
  (user test print, 2026-12-02). Reshaping the wall can't fix it, because
  the rim edge is 9.0mm forward of the bed contact but only 5.2mm up, out
  of reach of any 45° face from the rear-bottom edge. The material has to
  come up from the bed. `BOTTOM_FILL` (Customizer `[Printing]`, on by
  default until `pilink-72x`) adds a solid prism under the wall's flat width (X 3 .. 124.5,
  where the R3 corner rounds start), buried 0.5mm into the wall. It sits
  flat on the bed from Z 0 to 3.81 and ends in a chamfer that rises at
  `90 - PRINT_MAX_OVERHANG` = 45° to the rim's bottom edge. Behind it, a
  matching 45° face runs from the bed up to the rear-bottom edge, zero
  tall at FLOAT_GAP 0. Bed contact is `BACK_RIM_BZ * sin(45 - LEAN) /
  sin 45` = 3.81mm at any FLOAT_GAP. At LEAN >= 45 the underside prints
  on its own and the fill drops out. In the STL, the 30° underside area
  below Y 5.8 drops from 1304 mm² to 41 mm². The 894 mm² chamfer is at
  exactly 45°. ~1.5 g solid.
  - **What's left:** the lowest strip of each bottom corner round still
    faces down past 45°, out to 1.73mm from the fill's side face (41 mm²
    for both, X 1.2..3.0 and 124.5..126.3). Each layer of that strip is
    carried sideways by the fill next to it.
  - **Looks:** a straight-on front view now sees the 45° chamfer where it
    used to see the 30° underside, over the same height (bed to rim), so
    the front silhouette doesn't change (`check_fit.py`'s front-view check
    counts the fill as body). In side view the back shell's bottom-front
    corner is now chamfered, and the underside angle steps from 45° to the
    front shell's 30° at the seam.
  - **FLOAT_GAP > 0:** the fill reaches the bed and closes the float under
    the body (its rear face sticks out FLOAT_GAP behind the rear-bottom
    edge at the bed). Switch `BOTTOM_FILL` off to keep the float. The
    underside then needs support FLOAT_GAP .. FLOAT_GAP + 5.2mm tall, as
    before.
- **Top wall (inside): unchanged, still needs support (audited for
  `pilink-8hx.11`).** Its underside rises toward the open rim at 30° from
  horizontal: Qface 54 from the back wall's inner face (bz 2) to the seam
  rabbet (bz 7.9), 5.9mm along the wall, then the rabbet's ceiling (the
  1.0mm outer rim) for 2.5mm more to bz 10.4. It spans 121.5mm between the
  side walls, ~550 mm² past the limit. The supports stand on the back
  wall's inner face, up to 16.8mm tall at the rim (the rabbet ceiling's
  front edge, world Y 52.8, over the back wall at Y 36.0). Use "everywhere"
  supports, not "build plate only". They come out through the open front.
  A 45° fillet from the back wall up to the ceiling would make it
  self-supporting (15° off the ceiling in the local frame, 1.6mm deep at
  the back wall). It wasn't added, because the ceiling is where the
  antenna mount sits: `check_fit.py`'s assumed placement covers bz
  4.3..10.4 of it in the back shell, X 57.25..106.05, up to 3.5mm deep,
  and the pigtail notch is beside it. Where the antenna goes is a separate
  decision, so it's filed as `pilink-8hx.12` (with the bosses below).
- **Interior, minor:** the PCB bosses (Ø7/Ø7.5 x 7mm) and the spool post and
  lugs (2.6mm; removed since, `pilink-1vs`) are cylinders off the back wall pointing 30° above
  horizontal. Only a strip along each underside is past 45° (the boss
  undersides are 30° for 7mm; H4's boss joins the top wall's). The USB-C
  opening's top face was a 30° ceiling 2mm deep and 13.2mm wide (since
  `pilink-ipr` it, the shroud's collar and the shroud's underside are
  drafted to 45° and print without support, see above). A slicer
  set to "everywhere" supports the boss strips too.
- A brim is advisable: a ~55mm-tall part standing on two 3mm fins and four
  small pads.

Not verified: real feet, a printed fit, how the bottom fill's 45° chamfer
and the corner-round strips print when it is switched on (the default,
fill off with slicer support onto the `pilink-72x` flat, was test-printed
by the owner, reported working 2026-12-09), print
quality of the supported interior, and the mass model (estimated densities,
not a weighed part).

### Deeper rear cavity, flush leg mounts, solid legs (`pilink-9i4`) (legs, strip and feet pockets superseded by `pilink-s98` above)

User review of the rendered back shell found the U201 relief showing as a
bump on the outside, tacked-on cylinder tops at the leg mounts, hollow legs,
and the back plate clashing with the feet pockets. This section supersedes
the "U201 back-side relief", "J401 boss" and "leg boss" descriptions below
(kept as history).

1. **`REAR_CLEARANCE` 3.0 -> 7.0mm (BODY_T 14.1 -> 18.1, +4.0mm; back shell
   6.6 -> 10.6mm deep).** Chosen over a thicker back plate: same added
   thickness, but the room is behind the PCB where the parts are. Envelopes
   above the PCB back surface: J401 6.5 (sets the figure: +0.5 margin = 7.0),
   U201 module 3.2, mated U.FL plug top 3.3 (module top 0.8 inferred + 2.5
   Hirose max), coax centre ~3.0-3.3 which must drop ~2mm to the PCB plane over
   the ~5mm run to the top-wall notch (an R >= 4.5mm arc fits; headroom over
   the plug is 3.7mm, `assert`ed >= 3.5), spool stack 2.26. Removed: the U201
   relief pocket + raised pad, the J401 boss pad. The outside of the back
   plate is now a flat plane (J401 opening only). The notch Z range and PCB
   position are face-frame values and are unchanged; spool post stays 2.6mm.
   UNVERIFIED: plug/module heights are datasheet/inferred, a real module is
   still needed.
2. **J401 mating face is recessed 2.5mm** behind the outer face (was
   protruding 0.5 inside its boss), so the opening is widened from 10 x 5 to
   13.2 x 7.4mm (R1.0 corners): USB-IF Type-C rev 1.2 allows a 12.35 x 6.5mm
   overmould with 6.65mm of plug past it, so a max-spec plug seats with ~0.4mm
   FDM clearance per side (wall around it: >30mm to the nearest boss, spool
   lug 7mm above). The 6.3mm Anker boot fits.
3. **Leg mounts.** Glued, not screwed (`pilink-8jy`, supersedes the original
   screw-from-the-foot scheme). Tilted boss, extended back along its axis by
   8mm and clipped at the plate's inner side, so it runs into the rear surface
   and no flat base face is exposed. Each leg has a short keyed peg (double-flat
   D profile, Ø4.4 / 3.4 across flats, 4.3 long) that fits a blind socket in
   the boss tip (4.5 deep) with 0.175mm glue clearance per side. The flats fix
   the leg's angle about the boss axis. Peg on the leg, socket in the boss: the
   leg prints the peg support-free and the boss keeps ~1mm of wall around a
   plain blind hole. Legs and bosses are otherwise solid: no screw channel,
   foot counterbore or heat-set insert. Use CA/epoxy; the 0.175mm gap and 0.2mm
   bottom pocket are untested on a real print. No fillet (oblique
   cylinder-to-plane blend not modelled).
   Print and assembly notes: print each leg foot-pad down (flat foot on the
   bed) so the peg is printed overhanging-free and the foot is flat. Let the
   glue cure with the assembled device standing on its feet on a flat table,
   not lying down or held in a jig: the double-flat key still allows about
   +/-7.8 degrees of rotation play about the boss axis, and the table sets
   both legs to the same height and angle.
4. **Feet pockets.** The shell's rear-bottom corner dips into the strip's
   y 0..1 band over z ~0..3.7, filling about half of each pocket. The pocket
   cutters (`feet_recess_cutters()`) are now subtracted from the shell too
   (`shell_world()`), so both pockets are complete circles. That thins the
   shell's bottom rear corner where the pockets pass (not checked in
   detail).

**USB-C cable-vs-table, recomputed.** Mating face world (Y, Z) = (16.10,
-1.73) (was (14.10, -5.33)). Table contact along the mating axis from the
face: 5.0mm boot 52.9, 5.5 51.9, 6.0 51.0, 6.3 (Anker 515) 50.5, 6.5
50.1mm; ~2.5mm of that is spent getting out through the recess. The base
strip back edge is now at Z -4.26 (stand-in front edge moved with the deeper
shell); a 6.3mm boot clears the strip top by ~10mm there. The concern stays
retired. Leg clearance is unchanged (31.5mm).

Checks: `check_fit.sh` 55 OK / 0 FAIL / 0 WARN; every part renders
watertight; `preview/scripts/export_enclosure.py` still exports the
assembly with the PCB placed.

### U201 back-side relief and J401 raise (`pilink-3ym`) (superseded by `pilink-9i4` above)

`pilink-hdl` (PR #60) put U201 on B.Cu at board (99, 11.6) and raised
J401 from (59, 45.5) to (59, 37). `back_shell.scad` now carries both.
Not rendered (no OpenSCAD); arithmetic checked in Python.

**J401.** `J401_FACE = board_to_face(59, 37)` = face (61, 15), plug
centreline Qface 15.0 (was 6.5; Qface 16.0 since `pilink-6lz`). Boss pad: `usbc_boss_pad_q0/q1` = 9.0 /
21.0 (the `USBC_BOSS_RISE*tan(15)` = 0.54mm clamp is now inactive); cutout
Q 12.5..17.5. Lateral X is unchanged, so the leg clearance echoes (~31.5mm
each side) hold. The four PCB mounting holes did not move (re-read from
the board: (10,44), (112,6), (112,44), (59,2.5)).

**U201 relief (not a 0.2mm boss).** Envelope above the host PCB back
surface: module 3.2mm; mated U.FL-LP-066 plug 0.8 (module PCB top,
INFERRED, measure it) + 2.5 (Hirose max) = 3.3mm; plus 0.5mm own margin =
3.8mm, versus `REAR_CLEARANCE` 3.0mm. Pocket floor at bz = 5.0 - 3.8 =
1.2mm, i.e. 0.8mm cut into the 2.0mm back wall, with a 0.8mm raised pad on
the outside (J401-boss style) so the wall stays 2.0mm. Pocket footprint:
module body (F.Fab x 90..108, y 2.0..21.2, +0.3mm) out to the board's top
edge, so the U.FL end and the cable's bend/exit are inside it: face X
91.7..110.3, Q 30.5..52.0 (18.6 x 21.5mm). Pad: face X 90.2..111.8, Q
29.0..53.5. The courtyard-based range from the bead (x 89.22..108.78)
would clip the H2 mounting boss (left edge face X 110.5), so the module
body is used instead. H2 keeps the standard 7.0mm boss (`pilink-i72`; `pilink-3ym` had trimmed
it to 6.0mm): the pocket edge (face X 110.3) is 0.2mm short of the boss's
left edge (110.5), so they never overlap, and the pocket only cuts the
back wall below the boss (bz 1.2..2.0), not the boss itself. The pad overlaps the
right leg boss base (x=101, Q=40) -- a plain union, leg geometry unchanged.
**U.FL receptacle position (verified, `pilink-bl2`).** Not in the KiCad
footprint; read off Espressif's ESP32-WROOM-32E/32UE datasheet v2.1,
Figure 11 (32UE top view; Figure 12 gives the receptacle itself,
2.6 x 2.6mm body, 1.25+-0.15mm tall): centre **3.07mm in from the
antenna-end edge and 3.27mm in from the long edge on the pin 25-38 side**,
beside the antenna notch, not at module-centre X. On U201's B.Cu placement
that is board (93.27, 5.07) = face (95.27, Q 46.9); the earlier assumed
(99, 5.0) was 5.73mm off in X (Y was fine). The pocket (x 89.7..108.3) still
contains it, 3.57mm from the pocket's left edge, and does not depend on it.
The datasheet drawing also gives the module PCB as 0.8mm thick, which
confirms the 0.8 used in the relief envelope. Not obtained from a primary
drawing: the plug's cable-exit direction and the plug cable-centre height
(no Hirose U.FL-LP-066 drawing could be opened; the plug mates on a round
socket so the exit direction is picked at assembly) and the coax minimum
bend radius. Bend check: the 3.3mm plug-top and 3.8mm envelope stand, so
the vertical constraint (cable centre bz <= ~2.9) is unchanged and still
unverified. In-plane, the U.FL is 5.07mm from the board top edge (room
for a >=4.5mm bend toward the mount) and 3.27mm from the module's left
edge / 3.57mm from the pocket's left wall (toward the spool, the first
bend starts at the plug; a 4.5-5mm bend lands beyond the pocket wall, in
the 3.0mm cavity, so the cable must have come down to fit under 3.0mm above the PCB by then). Spool
capacity is unaffected; the U.FL-to-spool run got shorter (about 12mm of
free run to the spool's lug circle, was about 17mm).

### Pigtail slack stowage (`pilink-phg`)

> **Removed (`pilink-1vs`, 2026-12-08, user request).** The printed post and
> lugs described below (`pigtail_spool()`, the `SPOOL_*` constants and its
> `check_fit.py` clearance check) are gone from `back_shell.scad`. The
> section is kept as history. **Open question for the owner:** the pigtail's
> excess (~210mm if it is the 240mm cable, ~70mm if the drawing's 100mm is
> right) now has no modelled place to go. Is a shorter pigtail planned, an
> antenna change that avoids routing excess coax inside the enclosure, or is
> it meant to stay a loose, unmanaged loop in the rear cavity for now?

The antenna pigtail is ~240mm per the part number
KH-FPC2.4G-1.13IPEX-240 and the "CABLE RF-1.13-L=240 MM" row of Kinghelm's
datasheet table (LCSC `C4943394`), against an ~18-30mm run from U201's
back-side U.FL to the top-wall mount: ~210mm of excess. It can't be
trimmed (no crimp tooling). **Caution (`pilink-bl2`):** the same Kinghelm
datasheet page's drawing dimensions the cable as "100+-2MM", contradicting
its own table and part number; the real length is unresolved until a unit
is measured. The spool is sized for the 240mm worst case; if the cable is
~100mm it is simply under-filled (excess ~70mm, about 1.5 turns).

**Shorter part: not swapped.** Facts as listed on LCSC (not independently
verified): C709378 (`-100`) lists no cable length, element size, gain or
stock; C709379 (`-100-3239`) lists a 49mm length; C709381 (`KH-FPC4G-...-6417`)
is a 4G (cellular) antenna with 2dBi listed, so not a 2.4GHz candidate;
AIWF026 (C49242188, 100mm cable) is 0.02dB over the 2.33dBi cert-safe
ceiling. None of the shorter parts has confirmed cable length, 2.4GHz band,
size and in-ceiling gain together, so the 240mm part with a coil stays. BOM
unchanged (the antenna now has a BOM row, `C4943394`, added in PR #75). If a
verified short part is found, it removes the spool.

**Stowage.** B.Cu is nearly empty left of U201 and the cavity behind the
PCB is 3.0mm deep, so a flat spiral is wound on a printed post there
(`pigtail_spool()` in `back_shell.scad`): O10mm post (first turn centreline
R 5.57 >= the 5mm coax minimum bend radius, TE UMCC 5mm / Data Alliance
4.5mm), three O2 lugs at R 12, centre board (73,18) = face (75,34). Both
cable ends are fixed, so the inner end crosses back over the turns: the
stack is 2 x 1.13 = 2.26mm, under the 2.6mm post/lug height and the 3.0mm
cavity. Capacity: 4 turns = 182mm gross, ~160mm after crossover and
entry/exit; a 5th turn (245.8mm gross) is tight and not counted on. So
~160mm of the ~210mm excess is coiled and ~50mm stays a loose >=5mm-radius
loop along the route (not yet designed). The spool is 4.7mm short of the
U201 relief's left edge and clear of H4 (59,4). Per the PR #64 review, the
plug-side bend fits inside the relief only if the cable centre starts at
bz <= ~2.9 against the relief's top wall.

**Not verified:** no render (no OpenSCAD); J401's real body outline vs the
spool (assumed >= ~15mm away); actual plug cable-exit direction and mated
height; whether the cable can really be routed spool -> top-wall mount
without kinking at the board edge; the 240mm cable length itself.

### USB-C cable-vs-table clearance (`pilink-8ry`)

PR #52's review flagged, but left unresolved (out of that bead's own
scoping call), a real concern: J401 sits low on the board (board-local
(59, 45.5), only ~4.5mm from the board's bottom edge) — well short of the
product-layout proposal's "~15mm up" intent (section 6c) — and the
back-shell's own base strip, directly below it, might force a mated
cable's molded boot to hit the table or the strip before it can exit
cleanly. This bead investigated the *current* merged geometry (not the
placement question itself) analytically, since OpenSCAD still isn't
available here.

**Numbers used** (all read directly from the current `back_shell.scad`,
not re-derived): `USBC_QFACE = 6.5mm` (J401's position in the shell's own
"height up the face" convention — already reflects the `board_to_face()`
Y-mapping fix merged in `pilink-8hx.1` (PR #52), not in this bead, +2mm
over the original, pre-fix figure); connector height above the PCB back surface
`USBC_HEIGHT_ABOVE_PCB = 6.5mm` (so its outer mating face actually
overhangs 1.5mm *past* the back wall's own outer surface, at local
`bz = -1.5mm`, not `bz = 0` — the connector height exceeds the bare
5.0mm cavity by design, per the USB-C finding); base strip `BASE_STRIP_DEPTH
= 14.5mm`, `BASE_STRIP_T = 2.0mm` (its table-facing thickness/top-surface
height); shell lean `LEAN_DEG = 15`.

### Step 1: idealized zero-thickness line (first pass, numbers corrected)

Projecting the connector's own mating axis outward (the direction a
plugged-in cable's body would run, straight-line/worst-case, ignoring any
droop, modeled with **zero thickness** — just the axis itself) through the
shell's `rotate([-LEAN_DEG,0,0])` world transform:

- The connector's outer mating face sits at world `(Y, Z) = (5.89mm,
  -3.13mm)` relative to the file's own table-level datum (Y=0).
- Clearance above the base strip's top surface (Y=2.0mm) **right at the
  connector face** is **3.89mm**.
- That clearance *shrinks* as the straight-line path runs outward (down
  and back, per the 15-degree lean), reaching a **vertical minimum of
  ~2.55mm** about **5.2mm out from the connector's own mating face** —
  exactly the point where the path crosses the base strip's own back edge
  (world Z=-8.12mm, using the strip's `front_edge_z` stand-in reference).
  The *true* clearance a zero-thickness line leaves at that pinch point,
  measured perpendicular to the cable's own axis (the direction a round
  cable boot's surface would actually approach that corner from) rather
  than straight up, is smaller: **2.465mm**, not ~2.5mm/2.55mm (2.552mm is
  the vertical gap; 2.552mm x cos(15°) = 2.465mm is the perpendicular
  one — correction from a code-reviewer's NOT APPROVED verdict on this
  bead's first PR). Beyond the strip's back edge the strip no longer
  exists underneath the path at all; the zero-thickness line itself
  reaches table level (Y=0) about 22.8mm out from the connector face.
- **No point along this idealized, zero-thickness line dips below the
  strip or the table** — a real improvement over the stale number quoted
  in `pilink-8ry`'s own description (~2.4mm *into* collision), which
  predates the `board_to_face()` Y-mapping fix (`pilink-8hx.1`, +2mm) and
  the USB-C boss-pad clamp fix already merged here.

This zero-thickness result is **not, by itself, a basis for any
conclusion about real cables** — see Step 2.

The base strip's own Z position is keyed off this file's documented
`front_edge_z` approximation (`BACK_SHELL_DEPTH = 6.6mm`, *not* the real
front-shell edge, which the file's own `BODY_T` stack-up says sits a
further `FACE_T + FRONT_CAVITY = 7.5mm` forward **along bz
(depth)**). Correcting that stand-in — a known, already-flagged
simplification, not something this bead's own scope allows fixing
(`back_shell.scad`'s geometry isn't touched here) — would shift the whole
base-strip + leg assembly forward by `7.5mm x cos(15°) = 7.24mm` in world
Z (not 7.5mm — the shift is along the *local*, pre-rotation bz depth
axis, and world Z is the rotated projection of it), away from the back wall and the
connector, moving the strip's back edge from Z=-8.12mm to about
**Z=-0.88mm** (not -0.6mm as an earlier draft of this section had it;
correction from the same review). This stand-in-correction argument only
ever applied to the **strip-crossing** pinch point above — it says
nothing about table clearance, since the table (world Y=0) is a fixed
datum the `front_edge_z` stand-in doesn't move. See Step 2 for why that
distinction now matters.

### Step 2: redone with a real cable boot, not a zero-thickness line

A real mated USB-C cable is not a line — right at the plug, a molded
"boot"/overmold (strain relief + shielding) adds real thickness around
the bare connector shell before the flexible cable jacket begins. This is
the check the bead's own description asked for ("plug dimensions, typical
cable boot size, actual achievable clearance") and the first version of
this PR skipped — flagged as the review's blocking finding.

**Sourced boot thickness.** No cable is chosen for this product, and the
USB Type-C Cable and Connector Specification doesn't fix a boot
envelope (it's a manufacturer choice, not a compliance dimension), so
there's no single "correct" number. One real, sourced data point: Anker's
own FAQ for the Anker 515 USB-C-to-USB-C cable (model A8487) states its
"USB-C head cover is 6.3mm thick" and 12.15mm wide
([source](https://service.anker.com/article-description/Anker-515-USB-C-to-USB-C-cable-FAQ)).
That's used below as the centre of a **5.0-6.5mm conservative range**
(bracketing the sourced 6.3mm figure), not a survey of the market.

**Model.** The boot is modeled as a rigid cylinder of diameter `D`
centred on the same idealized mating axis used in Step 1 (same
zero-droop, straight-line simplification — now just given thickness). The
axis points along -bz, i.e. 15° *below horizontal*, heading backward. The
cylinder's lower edge is the axis offset by `r = D/2` perpendicular to
it, which sits `r x cos(15°)` below the axis in world Y at the same `s`.

**Result.** Two strip positions matter, because the one in
`back_shell.scad` is a flagged stand-in (see Step 1's last paragraph):

- **Placeholder** (as built: back edge world Z = -8.125mm). The boot's
  lower edge touches the strip's back-edge corner once its *radius*
  exceeds the corner's 2.465mm perpendicular clearance from the axis, so
  the strip-vs-table crossover is **D = 4.93mm** (not ~5.7mm, an earlier
  draft's error). Every boot in the 5.0-6.5mm range hits the strip.
- **Design-decision position** (back edge Z = -0.88mm, the position the
  ADR's front-edge reference implies). That edge is 2.25mm *in front of*
  the plug's mating face (Z = -3.13mm), so the strip is never under the
  cable, and no boot in the range can hit it. The **table** is the only
  obstacle.

"Along" is measured along the axis from the connector's mating face;
"horizontal" is the table-plane distance from that face (the axis points
15 degrees below horizontal, so horizontal is a little less than along).
Strip-hit distance is where the boot's lower edge reaches strip-top
height (Y = 2.0mm); table-hit is where it reaches Y = 0.

| Boot `D` | Placeholder strip (Z=-8.125) | Design-decision strip (Z=-0.88) |
|---|---|---|
| 5.0mm | **strip**, ~5.7mm along | **table**, ~13.4mm along (~12.3 horiz.) |
| 5.5mm | **strip**, ~4.8mm along | **table**, ~12.5mm along (~11.4 horiz.) |
| 6.0mm | **strip**, ~3.8mm along | **table**, ~11.6mm along (~10.4 horiz.) |
| 6.3mm (Anker 515) | **strip**, ~3.3mm along | **table**, ~11.0mm along (~9.8 horiz.) |
| 6.5mm | **strip**, ~2.9mm along | **table**, ~10.6mm along (~9.4 horiz.) |

Below D = 4.93mm the placeholder strip is also cleared and the table is
again the first contact (e.g. D = 4.5mm: ~14.4mm along), but that is
outside the 5.0-6.5mm range used here. Method: boot = 2D offset of the
axis by `r = D/2`, perpendicular to it. With axis direction
`(dy, dz) = (-sin15, -cos15)` from the face `(5.890, -3.131)`, the boot's
lower edge sits `r cos15` below the axis, so table contact is at
`s = (5.890 - r cos15) / sin15`. This simplified method ignores the small
sideways (`r sin15`) shift of the lowest point, which is accounted for
only in the "horiz." column. Both strip positions follow from the file's
own numbers; no extra modelling was needed for the second.

**Which strip position ships.** The design-decision one (Z = -0.88) is
the intended geometry; the placeholder exists only because the front
shell's real base profile did not exist when `back_shell.scad` was
authored. If the placeholder ships unchanged, the strip is the first
obstacle for every boot at or above ~4.93mm and a relief notch helps
with *that* contact only.

**Table contact does not depend on a strip notch.** At the
design-decision strip position (or with a notch cut anywhere), a 6.3mm
boot's rigid end still reaches the table about 11mm along the axis
(~9.8mm horizontal). A notch changes nothing about this; only geometry
that moves the connector relative to the table does.

- **How short would the rigid end have to be?** The rigid moulded end
  (plug shell + overmold, before the flexible jacket) must end before
  the table-contact distance: **under ~11mm for the 6.3mm Anker boot**
  (under ~10.6mm at 6.5mm, ~13.4mm at 5.0mm), measured from the
  receptacle's mating face. The Anker page gives no head length, so this
  is unsourced; a real cable's overmold length is the deciding unknown.
- **Option (a), raise the body / lengthen the feet.** For a 6.3mm boot
  with a rigid end of length `L` along the axis, the lift needed is
  `L sin15 + r cos15 - 5.89`: ~0 for L <= 11mm, ~1.0mm for L = 15mm,
  ~2.3mm for L = 20mm, ~3.6mm for L = 25mm, ~4.9mm for L = 30mm. (The
  strip is 2.0mm tall and the connector face is 5.89mm up, so the body
  would have to sit on feet/strip that add this much height.)
- **Option (b), move J401 higher on the PCB** stays open: it raises the
  face height by ~cos15 (0.97mm) per mm moved, without touching the
  enclosure's resting height, and nothing here argues against it.

**Boot vs. the cutout/boss itself.** Separately from table/strip
clearance, `back_shell.scad:229-230`'s `USBC_CUTOUT_W/H = 10.0 x 5.0mm`
tunnel runs from the boss's outer face (`bz=-2.0`, `USBC_BOSS_RISE`) to
past the receptacle's own mating face (`bz=-1.5`), a 0.5mm-deep recess
the plug has to clear to fully seat. A boot wider than 10mm or thicker
than 5mm can't pass through that tunnel at all. The file's own comment at
`back_shell.scad:223-228` already flags this as open. What matters is how
much bare, un-overmolded metal shell is still *outside the receptacle*
when the plug is fully mated, and whether that exceeds the 0.5mm recess
(it is much less than the plug's total bare length, which is partly
inside the receptacle). That figure isn't sourced for any real cable
here, so this is open, not settled, and is in `pilink-q03`'s scope.

**Conclusion: not resolved, and no longer pointing at the strip alone.**
Table contact at ~10-13mm along the axis is the primary finding for the
intended strip position, and it is the bead's original (a)-vs-(b)
question: it only goes away if the cable's rigid end is shorter than
~11mm (6.3mm boot), or the face is raised (option (a): body/feet lift,
estimate above) or J401 is moved higher (option (b)). Neither is chosen
here and no PCB re-placement is ruled out. The placeholder strip adds a
second, earlier contact (~3-6mm along) that only exists while the
placeholder position ships. This bead is investigation only;
`back_shell.scad` is intentionally not touched. `pilink-q03` carries the
physical check: with a printed prototype and a real cable, check table
contact first, the strip only if the placeholder strip position ships,
and the cutout-tunnel entry above.

### USB-C cable-vs-table clearance, recomputed for Qface 15 (`pilink-3ym`)

> `pilink-6lz`: the Q = 53 - by mapping moves J401 to Qface 16 (x 63.75); the table-contact figures below get slightly better (6.3mm boot: 46.5mm along the axis, from `back_shell.scad`'s echo, was 42.7). The strip is still not an obstacle.

The `pilink-8ry` figures above are for the old Qface 6.5 and are kept as
history. Same method and boot range (5.0-6.5mm, Anker 515 6.3mm as the
sourced point; boot = 2D offset of the mating axis by D/2, axis 15 deg below
horizontal heading -bz, mating face at bz = -1.5, `horiz` = along x cos15 -
r x sin15 as before). Mating face world (Y, Z) = (14.10, -5.33) (was
(5.89, -3.13)); clearance over the strip top at the face 12.10mm (was 3.89).

| Boot D | Table contact, along axis (horiz.) | Was (Qface 6.5) |
|---|---|---|
| 5.0mm | ~45.2mm (~43.0) | ~13.4 (~12.3) |
| 5.5mm | ~44.2mm (~42.0) | ~12.5 (~11.4) |
| 6.0mm | ~43.3mm (~41.0) | ~11.6 (~10.4) |
| 6.3mm (Anker 515) | ~42.7mm (~40.4) | ~11.0 (~9.8) |
| 6.5mm | ~42.4mm (~40.1) | ~10.6 (~9.4) |

Zero-thickness line reaches the table ~54.5mm along (was 22.8). The
placeholder strip (back edge Z = -8.125, 2.89mm along the axis, rechecked) is now
cleared by 10.97mm perpendicular (was 2.465), so a boot would have to be
~21.9mm thick to touch it; the strip is no longer an obstacle at either
position. Option (a) lift needed for a rigid end `L`: negative (no lift
needed) for L up to 30mm at every D in the range (e.g. 6.3mm boot, L=30:
-3.3mm). **Result: table contact now needs a rigid moulded end longer than
~40mm along the axis, which no real USB-C overmold approaches, so the
table/strip concern is effectively retired by the J401 raise.** The
cutout-tunnel entry question (boot vs. the 10 x 5mm cutout) is unchanged
and stays in `pilink-q03`. `pilink-q03`'s description was updated with
this result.

## `antenna_mount.scad` (pilink-8hx.4)

Internal mount for the adhesive U.FL 2.4GHz antenna, for the top wall of
the upright desk-clock body
([`.planning/decisions/2026-11-15-upright-desk-clock-form-factor.md`](../.planning/decisions/2026-11-15-upright-desk-clock-form-factor.md)).
Not rendered or fit-checked — OpenSCAD still isn't installed in this
environment (see the note above); every dimension in the file cites its
source (hardware/README.md's PCB placement table, the ADR, or
[`.research/findings/2026-11-15-ufl-antenna-selection.md`](../.research/findings/2026-11-15-ufl-antenna-selection.md))
or is marked as this file's own assumption.

- **Part:** Kinghelm KH-FPC2.4G-1.13IPEX-240 (LCSC `C4943394`), the primary
  selected in `pilink-8wx` — 45.8 x 6.5mm adhesive-backed FPC monopole,
  Ø1.13mm IPEX/U.FL-class pigtail. (The AIWF026 alternate from the same
  finding was not chosen: its in-band gain sits fractionally over
  Espressif's cert-safe ceiling.)
- **What's modeled:** a flat adhesive land sized to the element plus a 1mm
  assembly margin on the length axis and 0.25mm per side on the
  depth-constrained width axis (47.8 x 7.0mm land, 9.5mm Y-span in all
  against the 10.1mm top-wall cavity, `pilink-0yp`: 0.3mm per side nominal when
  centred, marginal for FDM (+/-0.1-0.2mm per printed dimension) and unverified
  on a printed part), a raised locating lip around three sides,
  a short cable channel + strain-relief clip stub toward the cavity below,
  and non-manifold (`%`) preview markers for the element itself and the
  clearance-guidance keepout zone from the research finding. It is a mount
  feature only, not a full top-wall shell — `pilink-8hx.1`/`pilink-8hx.2`
  own the real top-wall geometry this feature gets instantiated onto; the
  file's own `demo_assembly()` stand-in slab is for local preview only and
  must not be unioned into either shell.
- **Handedness (`pilink-atv`):** `antenna_mount()` is modelled in a
  left-handed frame (X left -> right seen from the front, -Y = open edge /
  channel / clip toward the front cavity, Z down from the top wall), and the
  part is chiral (exit 6mm in from the right end, channel on one side only).
  Printed as-is it was the mirror image: rotated into place with the exit at
  the right end, its channel and clip sat in the back cavity (face Z
  11.8..13.8) instead of the front cavity (Z 4.3..6.3) the top-wall notch
  delivers the pigtail to. The file now renders `antenna_mount_printable()`
  (mirrored in Y; print orientation unchanged), the preview exports and places
  that, and `check_fit.py` places the same printed STL by a rotation and checks
  the channel lands at face X 100.05, in front of the PCB (Z < 8.25 since
  `pilink-crd`; 7.5 before).
- **Position:** face-local X 58.25-106.05mm (`pilink-6lz`; was 57.75-105.55),
  clear of both SW101 (X=44.5mm)
  and SW102 (X=54.5mm) top-edge pinholes by construction (3mm margin past
  each pinhole's own ~1.5mm channel diameter). A left-of-SW101 placement
  doesn't fit (only 38.25mm of clear width there, less than the 45.8mm
  element) — fixed per a code-reviewer's NOT APPROVED verdict on the first
  version (PR #48), which had the element physically colliding with
  SW101's pinhole channel. U201 is now on the back of the board (`pilink-hdl`), so the cable run
  from its U.FL to the mount is only ~18-30mm against the part's ~240mm
  pigtail (240mm per its table, 100mm per its drawing, see `pilink-bl2`); the ~210mm excess is stowed per the pigtail
  stowage section above. Board-to-face coordinate mapping is settled
  (`common.scad`: `face_x = board_x + 2.5`, `Qface = 53 - board_y`), shared
  with the front and back shells. The gap above the board edge is now 1.0mm,
  so the pigtail crosses the PCB plane through the shells' top-wall notch (see
  the `common.scad` section).
- **Display/ground clearance guidance is NOT met — real RF trade-off, not
  pending:** a second review round found the governing number here is the
  face-Y distance (not a Z gap, as an earlier revision wrongly framed it),
  and it *is* derivable from this file's own constants: the element sits
  roughly **1mm from the board's top edge and roughly 5mm from the display
  panel's frame** (`pilink-6lz`: was 2 / 7 after the Y recentring and the panel
  moving up 1mm) (both estimates; the board-to-face mapping itself is
  settled), against general adhesive-FPC-antenna practice
  cited in the research finding (not a figure from any datasheet — the
  32UE's own datasheet carries no such keepout, and no antenna datasheet
  in this repo states one either) of keeping metal/ground clear within
  roughly the element's own length (~46mm). With only ~11mm of face above
  the panel in total, **no position
  in the top wall can meet that guidance** — this is a real RF-performance
  risk (reduced range/link reliability), not a modeling gap. It's tracked
  as its own product decision in `pilink-58z` (P1, discovered from this
  bead); see that bead for the options (accept + empirical range test,
  flip the element's radiating end, move to the rear wall, trim PCB copper
  near the top edge, or grow the enclosure) rather than re-litigated here.
  The mount's X position is unchanged by this — that's `pilink-58z`'s call.
  Separately, the mount's own X range still overlaps the display-panel
  shadow's face-local X range (30-89mm) by 31.25mm, unavoidably, for the
  same reason the left-of-SW101 placement didn't fit.
- **Mount depth vs. available wall-cavity depth — tight, not fully
  resolved:** the same review found the land/lip/channel/clip stack-up
  modeled at ~19mm deep against a top-wall inner cavity of only ~10mm
  (front-to-back, per the back-shell ADR numbers). Shortening the lip width,
  the default cable-channel stub length, and the strain-relief clip's own
  thickness brings this down to **~11mm — still ~1mm (~10%) over the
  ~10mm budget**, because the land+lip alone (~9mm) already consumes
  nearly the whole depth before any room is left for the channel/clip. Not
  silently forced to fit: flagged plainly as a tight, not-fully-resolved
  constraint for `pilink-8hx.1`/`.2` to re-check once real 3D wall geometry
  exists, possibly by routing the strain-relief clip off this straight-line
  axis instead.

## Encoder knob (`knob.scad`, `pilink-0ty`)

- **What it is:** a printed knob for SW303 (Alps EC11E18244AU, 6mm D-shaft),
  covering the encoder part of `pilink-8hx.3`'s acceptance criteria. Not
  rendered or fit-checked (OpenSCAD isn't installed here); arithmetic was
  checked in Python.
- **`pilink-crd`:** the front cavity is 0.75mm deeper, so the shaft is 16.25mm
  and the bushing 3.25mm proud: the knob is 16.75mm tall, its counterbore
  3.25 deep, round bore z=3.25..5.55, D-bore z=5.55..15.25; engagement still
  12mm. The figures in the next bullets are the original 7.5mm-depth ones.
- **`pilink-3vx`:** the first test print at 0.10mm radial D-bore clearance was
  really hard to push onto the shaft (too tight, not loose as first feared),
  so `CLEAR_RAD` is now 0.14mm. That is still below the 0.15-0.2mm
  sliding-part convention so the knob grips. Small FDM holes print ~0.1-0.2mm
  undersize on the diameter, which left 0.10 with almost no real gap. Whether
  0.14 still grips without spinning or wobbling is unconfirmed until the next
  test print; if it runs loose, step back toward 0.12.
- **Geometry (knob-local, z=0 = underside):** Ø18mm x 17.5mm tall (ADR's
  ~18mm cap); underside sits 1.0mm above the outer face (> 0.5mm push travel
  + 0.3mm tolerance); a Ø8.5 x 4.0mm counterbore clears the ~4mm-proud
  bushing and the face's Ø8.5 shaft hole; round bore z=4..6.3 (non-flat shaft
  section) then a blind D-bore z=6.3..16 matching the 10mm flat; the shaft tip
  bottoms in the bore (no tip clearance, so the knob can't creep down under
  ~6N presses); 12mm engagement, 1.5mm top wall; 0.14mm radial FDM
  clearance on the D-bore (friction fit; 0.10 before `pilink-3vx`). The
  D-bore starts 0.3mm above the nominal flat start (z=6.3, `D_FLAT_MARGIN`)
  in case the real flat is short.
  Grip: 30 knurl grooves (Ø1.2, 0.5mm deep) on the rim, 1.2mm top fillet, and
  a shallow Ø11 x 0.8mm thumb dish so the ~6N press does not slip off.
  Print upright (dish up), no supports.
- **Sources:** shaft/bushing heights from the encoder research finding
  (24.5 - 7.5 = 17mm; 11.5 - 7.5 = 4mm); Ø18 from the ADR/proposal 6c; face
  hole from `front_shell.scad`. Only `knob.scad` is new; `front_shell.scad`
  is unchanged. The Ø8.5 face hole is fully covered by the Ø18 skirt (4.75mm
  overlap per side), so no face change is needed.
- **Shaft dims** are from Alps' EC11E catalogue Drawing No. 2 (EC11E18244AU):
  Ø6, D-flat across-flats 4.5 (+0/-0.1), flat 10mm long from the tip, 24.5mm
  overall. **Unconfirmed:** bushing OD 7mm (not on the drawing). (Superseded:
  the original note here said the 0.10mm radial clearance might run loose;
  the test print showed it was too tight. See the `pilink-3vx` bullet.)
- **Open:** the knob is tall (17.5mm) because the shaft is 17mm proud; trimming
  the shaft would allow a shorter knob but is a product call, not made here.

### Re-derived for a back-side U201 (`pilink-3ym`, supersedes `pilink-adt` / PR #54)

U201's U.FL is now on the BACK of the board, so the earlier "cable run to
U201 at face X ~16" and any "U201 under the mount" wording above are stale.
Changes in `antenna_mount.scad` (not rendered, arithmetic in Python):

- **Pigtail exit** moved from 6mm in from the land's left end to 6mm in
  from its right end: face X 99.55. `pilink-bl2` then verified the U.FL
  at face X 95.27 (Qface 46.9), so the lateral run is 4.28mm, not the 1.45mm
  first computed against the assumed (101, 47); the exit was not moved.
- **Route and length:** plug -> along the back cavity toward the board's
  top edge (5mm, inside the U201 relief) -> over the edge through the 2mm
  top-slack gap (2mm) -> into the mount (<= ~10mm of front-to-back travel,
  the top-wall cavity depth) + 4.28mm lateral = ~21mm, ~30mm with bend
  slack. The pigtail (~240mm per Kinghelm's table and part number, possibly 100mm per its drawing; unresolved, see `pilink-bl2`) leaves ~210mm to stow; where is not
  designed yet (new bead).
- **Clearances:** SW101/SW102 pinholes (X 44/54) >45mm from the cable;
  restored diamond (courtyard y 13.58..36.43, front side) 8.6mm in Y and on
  the opposite board face; H2 boss >=11mm (cable at X <= 99.55, `pilink-bl2`).
- **`pilink-58z` RF numbers:** the element and mount X span did not move,
  but this file's Y mapping assumed the board bottom-flush (top edge 6mm
  below the face top); the shells use Qface = 52 - by (4mm). Corrected,
  the element is **~2mm (was ~4) from the board top edge and ~7mm (was ~9)
  from the display panel frame**, against the same ~46mm guidance. The
  PCB change itself does not alter them; the correction is the new part.
  U201's metal shield is now behind the board, not beside the diamond; its
  RF effect is unquantified.
- **Coax bend radius (sourced, review follow-up):** no Hirose figure found;
  a TE UMCC datasheet for U.FL-compatible 1.13mm assemblies gives 5mm
  minimum single bend, and Data Alliance's table lists 4.5mm. The pigtail
  turns from running up the back cavity (Q) to heading forward (bz) at the
  top wall, with only ~2mm of Qface between the board edge (Q 52) and the
  top wall's inner surface (Q 54). A 4.5-5mm radius does not fit in that
  2mm gap; the turn has to be made earlier, inside the U201 relief (3.8mm
  deep) or the cable stowed with a gentler route. Tracked in `pilink-phg`.

## CAD-level fit check (`pilink-7tm`)

`enclosure/scripts/check_fit.sh` renders every `enclosure/*.scad` headlessly,
builds a PCB envelope (122.5 x 50 x 1.6 board slab read from
`hardware/pico-link-hw.kicad_pcb`, plus one box per footprint from its
courtyard x an assumed height, with composite models for the encoder, tact
switches, U201, J401, J101, mounting screws, the display panel where it
sits in its pocket and its folded ribbon), places
everything in the shells' shared face frame (`common.scad`: `X = board_x +
2.5`, `Q = 53 - board_y`, `Z = 0` at the outer face), and reports interference
volumes and approximate minimum distances (trimesh/manifold). It also checks
board clearance and centring on all four sides, window / knob / diamond
centring on the face, and a Ø1.13 pigtail probe through the top-wall notch.
Since `pilink-s98` it also re-renders the back shell at LEAN 15..40 x
FLOAT 0/5 (the lower leans with the front pads moved forward), checks the fins against the cavity, front shell, PCB envelope,
USB-C plug/cable corridor and pigtail notch, reports what a front view can
see of the fins, and runs the tip-over mass model. Since `pilink-8hx.7` it
also checks the shell screws, measured on the rendered meshes:
- the PCB hole (read from the board), the back counterbore, the back
  clearance hole and the front insert pocket are coaxial (found by
  sectioning both shells);
- the clamp stack along each axis (head seat, boss top, standoff top, pocket
  floor), giving engagement, tip-to-floor margin and boss/standoff vs PCB
  thickness;
- the screws and inserts against both shells, the envelope and the antenna
  mount;
- a hex-key corridor behind each screw against the fins;
- each counterbore against the USB-C opening;
- the measured rim gap;
- horizontal rays from the PCB edges, which confirm that the front shell's
  lip stands beside all four edges over the board's full thickness.

Since `pilink-crd` it also checks the display mount: the seated panel (less
the clip preload) and its folded ribbon against the front shell; that the
full-thickness panel overlaps the shell only at the two clip barbs, by no
more than `CLIP_PRELOAD`; that a ray backward from inside the panel's outline
meets the lip and each barb right behind the panel; that the panel can
actually get there: it sweeps the full-thickness panel along the insertion
sequence (lowered at `INSERT_TILT_DEG`, slid under the lip, swung down
against the lip wall in 0.25-degree steps, settled) and fails on any contact
with the shell without its clip beams or with the inserts, and on any beam
contact other than the barbs or deeper than `CLIP_BARB`; that a panel
lowered flat is stopped by the lip (a sanity check on the sweep); that
`display_fit_test.scad`'s fit and fastener values match
`front_shell.scad`'s; and that the test print is not mirrored (ribbon relief
on the knob side). The window check is now "centred left-right,
`PANEL_DROP` below centre".

Since `pilink-ebd` it also checks which way each direction-sensitive part
faces (`orientation_checks()`, section 3b). Directions are read from the
part's pads on the board, not from its rotation number:
- SW101/SW102: the stem points at its top-wall pinhole.
- SW303 and SW305-SW308 sit on F.Cu (they act toward the face).
- J401 and U201 sit on B.Cu (they face the back shell).
- U201: the antenna end points at the top wall, and the U.FL sits where
  `back_shell.scad` assumes it.
- J501: the cable entry faces the panel's ribbon edge, panel pin 1 (LED_A)
  meets its own contact, and the contact row sits inside the panel's tail
  band.

The ribbon side is read from `common.scad` (the panel sits off the window
centre toward its ribbon border). A check whose mismatch is already tracked
by an open bead is listed in `ORIENT_KNOWN`. It reports `KNOWN` and does not
fail the run; once it passes it reports `WARN`, so the fix PR removes its
entry. Diode/LED pad-1 and L101 polarity checks are PCB-only and live in
`hardware/scripts/netlist_check.py`. The audit behind these checks is
`.research/findings/2026-12-08-revb-orientation-audit.md`.

**Board revision (`pilink-u01`).** `--board-rev A` (the default, matching
the `.scad` default) renders every part with `BOARD_REV="A"` and checks it
against the Rev A board, read from the `rev-a` tag with `git show`
(`$FITCHECK_REV_A_REF` overrides the ref; the tag has to be fetched).
`--board-rev B` uses `BOARD_REV="B"` and the working tree's
`hardware/pico-link-hw.kicad_pcb`. A section 3b check compares J401 on the
board with the shell's `J401_BOARD_REV_<rev>`, so a shell checked against
the wrong board fails and says which revision the board is. On Rev A the
three J501/panel-outline orientation checks `pilink-jro` fixed for Rev B
report `KNOWN` (`ORIENT_KNOWN_REV`). On Rev B the display tail's run from
the fold to J501 (flat on the panel's back, then an assumed 4mm S-bend down
to the slot) is an envelope checked against the front shell and the other
F-side parts, one ref at a time. It overlaps the 0402s next to J501's entry
(C111/C112/C118) and U101's courtyard edge; whether the real tail clears them
depends on J501's slot height (a PCB question, not a shell one), so those
four refs report `KNOWN` (`TAIL_KNOWN`, `pilink-1gi`) as long as their
overlap stays within what the bead recorded (1.74 mm³, 0.40mm deep). Any
other ref in the tail's path, or a bigger overlap, FAILs; a listed ref that
comes clear WARNs so the fix removes it.

It exits non-zero on any FAIL.

```bash
enclosure/scripts/check_fit.sh                 # full run, Rev A (~5 min via docker)
enclosure/scripts/check_fit.sh --board-rev B   # full run against the Rev B layout
enclosure/scripts/check_fit.sh --json out.json # also dump results
enclosure/scripts/check_fit.sh --orientation-only  # direction checks only: seconds, host pcbnew, no OpenSCAD
```

It runs on the host when `openscad` and python (`pcbnew`, `trimesh`,
`manifold3d`, `scipy`, `rtree`) are all available, otherwise inside the
`preview/` docker image under a separate compose project. In the docker
route the first run builds that ~3GB image (several minutes, needs network);
`manifold3d scipy rtree` are pip-installed once into
`~/.cache/pilink-fitcheck-pydeps` (override with `$FITCHECK_PYDEPS`) and
reused, so later runs are offline. A full docker run takes about 5 minutes
(mostly the OpenSCAD renders and mesh booleans), not 1. The `scadcheck_default`
network compose creates is removed on exit. STLs are written to
`$FITCHECK_WORK` (default: a temp dir), never into the repo.

This is a **CAD-level check, not the printed fit check** (`pilink-8hx.5`
stays open). Component heights are datasheet-class assumptions listed in
`check_fit.py` (`HEIGHTS`; J101 pin height, encoder lead length and
the display stack are flagged assumed, the M2 socket head is the ISO 4762 maximum; the encoder lead length is the Alps
drawing's 3.5mm terminal length less the 1.6mm board, J101's pin tail is the
standard 3.0mm); the antenna mount has no real
placement in the `.scad`, so the script places the printed part
(`antenna_mount_printable()`, `pilink-atv`) on the top wall's inner surface
centred in the cavity depth, by a rotation, and checks its cable channel ends
up at the land's right end in the front cavity. Distances are sampling-based (they can
overestimate by about the sample spacing); overlaps are exact booleans, and
slivers thinner than 20 um count as touching.
