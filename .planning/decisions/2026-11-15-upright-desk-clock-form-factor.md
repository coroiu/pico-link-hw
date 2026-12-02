# Product form factor: upright desk-clock body on two splayed rear legs

## Context

The physical product layout and overall size had never been decided.
Everything up to the PCB layout attempt (`pilink-7el.9`, PR #33) was
component-level work. That PR's 100 x 55 mm outline, with the encoder and
buttons on the right and J501 at the front centre, was a placement-tool
default, not a product decision. The user's only stated constraint was
**rotary knob on the left, screen in the middle, buttons on the right**.

A design proposal
(`docs/plans/2026-11-15-product-layout-proposal.md`) did three things:
- gathered the dimensions that drive the layout, from the actual
  datasheets and footprints:
  - display: 42 x 59 x 2.1 mm frame, 36.72 x 48.96 mm active area,
    asymmetric 7.39 mm chip-on-glass ledge, 33 mm FPC leaving a short edge;
  - encoder: EC11E body 12 x 11.6 mm, 20 mm shaft;
  - buttons: PTS645 6 x 6 mm, 5.0 mm tall;
- offered flat-slab, tilted-wedge and compact options;
- went through two misreadings of a hand sketch from the user (proposal
  sections 6a and 6b, kept for the record).

The user then confirmed the real intent directly: a small, nearly vertical
standing device, like a desk clock or photo frame, propped up by a rear
support. That is proposal section 6c. Its three open questions (press
stability, USB-C, legs) were answered by the user on 2026-11-15.

## Decision

- **Form factor:** an **upright body leaning back about 15 degrees** (face
  about 75 degrees from the table; amended 2026-11-17, `pilink-s98`: 25
  degrees; amended 2026-12-02, `pilink-8hx.10`: 30 degrees, see Support).
  One front face carries **knob left,
  screen middle, buttons right**.
  - Face about 122 W x 56 H mm.
  - Body about 14 mm thick.
  - About 58 mm tall standing.
  - Footprint about 122 x 50 mm including legs.
  - All figures are approximate; the proposal doc has the derivation.
- **Support:** **two splayed rear legs** (about +/-40 mm, feet about
  45-50 mm behind the front edge) as a fixed, non-hinged printed A-frame
  screwed to the back shell. Not a single strut.
  **Amended 2026-11-17 (`pilink-8jy`):** the legs are glued, not screwed. Each
  leg has a keyed peg (double-flat D profile) that fits a blind socket in the
  back-shell boss, secured with CA/epoxy; the screw, heat-set insert and
  screw channel are gone. This was a user decision on 2026-11-17. The
  "screwed" wording above is kept for history and is superseded by this
  amendment. The rest of the Support decision (two legs, +/-40 mm, fixed
  A-frame) is unchanged.
  **Amended 2026-11-17 (`pilink-s98`), supersedes the legs and the base
  strip:** the body is held by **two flat triangular fins** off the back
  wall, printed in one piece with the back shell, at the old base-strip feet
  positions (+/-30 mm from the centre, not +/-40). They stay hidden behind
  the body in the straight-on front view. Each fin carries a rubber-foot pad
  at both ends of its bottom edge (four feet, `FOOT_DIA` 6.5 mm, shallow
  centring recesses). One pad per fin, as first briefed, would be two
  contact points, which is not a stable stance; the user confirmed the
  four-pad version on 2026-11-17, together with `FIN_REACH` = 45 mm (rear
  feet 45 mm behind the body's rear-bottom edge). The base strip (and the ballast pocket it
  reserved) is gone: the body floats above the table on the feet, with
  `FLOAT_GAP` (default 0) extending the fins below the body's lowest edge
  for more float. The lean stays a single parameter, `LEAN_DEG`, and the
  fin/foot geometry is derived from it. Print orientation: upright on the
  fin bottoms. This was a user decision on 2026-11-17.
  **Lean changed to 25° (user decision 2026-11-17, same bead; the lean and
  its margins are superseded by the 2026-12-02 amendment below, 30°):** after a
  side-by-side render review at 20/25/30°, `LEAN_DEG` is 25 (face about 65°
  from the table), not the ~15 above, so the front feet can sit wholly under
  the fins: each front pad's front edge is flush behind the body's
  rear-bottom edge (`FRONT_FOOT_OFFSET` 0, now measured from that flush
  position), and the fin runs solid from the pad up to the back plate.
  Consequences (from `check_fit.sh`'s mass model, `enclosure/README.md`):
  - At 25° the body CoG sits about 2.7 mm behind the rear-bottom edge, so
    the forward tip-over margin is thin: about 1.3 mm without the fins'
    mass, 3.1 mm with it (about 2.4° of forward tilt). The user accepted
    this ("worst case I re-print it"). Below about 23° the default pads tip
    forward and the file refuses to render until `FRONT_FOOT_OFFSET` moves
    them forward. Back margin about 44 mm.
  - A button press tips the body back at about 4.3 N (2.5 N at 15°), above
    the ~2.5 N estimate under Rationale; the feet would likely slide first.
    The feet-first physical test below still decides.
  - **Knob-torque roll margin is lower than with the legs:** about 1.8x
    worst case (17 mN·m detent) and 3.0x nominal (10 mN·m), from
    `check_fit.sh`'s mass model (90 g with fins, CoG 2 mm towards the knob,
    feet outer edges at +/-33.25 mm). The "about 3x" under Rationale
    assumed 110 g on legs at +/-40 mm. Still stable; the physical test
    covers it.
  - The face is now about 65° from the table, not 75° (about 60° since
    the 2026-12-02 amendment below): the viewing-angle
    and height figures elsewhere in this ADR assume 15° and are not
    re-derived here.
  - Printing needs support inside under the top wall (up to about 20 mm
    tall, standing on the back wall's inner face) and a 0..4.5 mm wedge
    under the bottom wall.
  - The weighted-base fallback no longer has a reserved pocket.

  **Foot form: runner (user decision 2026-11-18, same bead):** after a
  side-by-side review of three foot forms (a round boss per foot, the fin
  edge flaring into each pad, a full-length runner), each fin's whole bottom
  edge is one pad-wide (9.3 mm) rail with both rubber feet recessed in it,
  its section an ogee (short upright side, convex round, concave fillet into
  the fin face) rather than a disc under a neck. Same four contact points
  and feet positions. The rails add mass to the fins (about 9.3 g, was
  8.1 g, 90 g in all), which moves the with-fins forward margin to about
  3.3 mm; the no-fins margin (1.3 mm), back margin, press force and roll
  margins above are unchanged at the stated precision. The runner is the
  `FOOT_STYLE` default in `back_shell.scad` (the other two stay selectable).

  **Amended 2026-12-02 (`pilink-8hx.10`): lean 30°, supersedes the 25°
  lean above.** The user printed the enclosure and stood it on its fins: it
  tipped over too easily. That is the thin forward margin flagged in the 25°
  consequences above, now confirmed in practice. The user decided to go to
  30° (`LEAN_DEG` 30 in `back_shell.scad`; face about 60° from the table).
  Nothing else moves: the front pads stay flush behind the rear-bottom edge
  (`FRONT_FOOT_OFFSET` 0), `FIN_REACH` 45, runner feet. `check_fit.sh` re-run
  at 30° on the current geometry (2026-12-02; 109 OK, 0 FAIL, 0 WARN):
  - Body 83 g, fins 9.0 g. Body CoG (no fins) about 5.4 mm behind the
    rear-bottom edge (world Z -5.35), 31.1 mm above the table.
  - **Forward tip-over margin 3.95 mm without the fins' mass, 5.68 mm with
    it (about 7.2° of forward tilt),** up from 1.3 / 3.3 mm (about 2.4°) at
    25°. Back margin 41.2 mm (about 53°). The file's assert (CoG ahead of
    the front feet) now trips below about 22.5°, so 30° sits about 7.5°
    clear of it.
  - A button press tips the body back at about 7.3 N (was 4.3 N at 25°);
    the feet would slide first.
  - **Knob-torque roll margin about 1.9x worst case (17 mN·m) and 3.3x
    nominal (10 mN·m)** (restoring 0.90 N x 31.4 mm = 28.2 N·mm against
    T cos 30°), up slightly from 1.8x / 3.0x at 25°.
  - Printing: the inside supports under the top wall get shorter (about
    17 mm at the rim, from about 20) and the wedge under the bottom wall
    taller (0..5.3 mm, from 0..4.5), derived from the lean, not
    slicer-checked.
  These are mass-model estimates (assumed densities, not a weighed part).
  Whether 30° is stable enough in practice needs a reprint and the same
  stand-and-press test.

  The leg wording above, and "between the legs", "leg bosses", "two-leg
  A-frame" and "feet pockets" below, are kept for history.
- **PCB:** a single flat main board **standing parallel to the face**, about
  118 x 50 mm. All front-side placement rules from the proposal apply:
  - a panel-shadow keep-out with only low parts under the display;
  - J501 behind the panel with its long axis vertical;
  - the ESP32 upper-left, above the encoder;
  - the knob centre in the lower third of the face.
  - **SUPERSEDED (`pilink-2yw`, 2026-11-16):** the ESP32 (U201) no longer
    shares a column with the encoder, and the knob is no longer in the
    lower third -- Andreas asked for it re-centred after seeing it look
    off-centre in the rendered preview. U201 moved to a pocket above the
    (also-relocated) A/B/X/Y button diamond on the right side of the
    board; the knob now centres at the board's true vertical middle. See
    `hardware/README.md`'s "PCB layout" section for the current
    coordinates and the geometric reasoning (why the two first-choice
    spots next to the diamond didn't fit).
- **Display FPC exits toward the buttons (right).** It J-folds behind the
  panel into J501.
- **USB-C:** a **vertical-mount receptacle on the back of the PCB**, exiting
  the rear wall low, between the legs. No internal pigtail.
- **Knob:** the existing EC11E18244AU with its 20 mm shaft. A **proud knob
  (about 17 mm above the face) is accepted.** (Corrected from an earlier
  ~12.5 mm figure that misread the Alps catalogue's "7.5 max" dimension as
  a body height — it's a footprint dimension. Real heights above the PCB:
  housing ~4.5 mm, shaft tip ~24.5 mm; against the enclosure's own 7.5 mm
  face-to-PCB depth, the shaft tip lands ~17 mm past the face, with the
  ~7 mm bushing standing about 4 mm proud of the face. See `pilink-g8a`,
  `.research/findings/2026-11-15-encoder-ec11e18244au-specs.md`.)
- **BOOTSEL/RESET (SW101/SW102) stay front-side SMD parts**, with no
  back-side assembly, and are reached by **paperclip pinholes in the top
  edge** of the enclosure. The top edge is the easiest service surface to
  reach on an upright body. A pin entering from the top travels *parallel*
  to the PCB, so it **cannot press the current top-actuated PTS645**
  (its plunger faces the user). These two switches therefore change to a
  **side-actuated (right-angle) SMD tact switch**, still front-side, placed
  at the PCB's top edge in the ~5 mm strip above the panel and pressed
  straight down through about a 1.5 mm pinhole. Part selection is in
  `pilink-7el.10`. **Fallback** if no suitable side-actuated part is stocked:
  keep PTS645 and use two small pinholes in the face's top bezel instead.
  That's mechanically trivial but leaves visible holes on the face.
- **Press stability:** the **default is high-friction rubber/gel feet,
  pending a physical test** of a printed sample. If that proves
  insufficient, the fallbacks are tried in order: (1) weighted base,
  (2) accept two-handed/steadying presses, (3) move press inputs to the top
  edge. None of the fallbacks is committed to before the test.

## Rationale

- **Fits the real usage pattern.** Pico Link sits plugged in and gets
  occasional knob turns and button presses. An upright face is read almost
  head-on from a desk chair (a flat face is seen about 56 degrees off-axis),
  and the device takes very little desk depth.
- **Two legs, not one strut.** Knob turning applies a torque, which tries to
  roll the body over a front corner and a rear foot. Using EC11E18244AU's
  own confirmed detent torque (10±7 mN·m per Alps' own datasheet for this
  exact part, `pilink-g8a`; up to about 17 mN·m worst case) and an estimated
  110 g body:
  - single central strut: about 1.15-1.6x margin;
  - two legs at +/-40 mm: about 3x margin.
  Two legs also give the USB-C cable a clean path down the middle.
- **Vertical USB-C receptacle.** With the board upright, "rear exit" means
  perpendicular to the PCB. A vertical receptacle does that directly and
  avoids an extra cable and panel-mount part.
- **FPC toward the buttons.** During face-down assembly, the panel flips out
  over 5 mm switches instead of the encoder's 20 mm shaft, so latching the
  40-pin ZIF is much less fiddly. It costs about 4 mm of width, and the dead
  ledge sits under the bezel on the button side.
- **Top-edge service pinholes, front-side switches.** Putting the
  BOOTSEL/RESET switches on the back would need back-side assembly just for
  two service buttons. The back faces away from the user and the base sits
  against the table, while the top edge is right there. A right-angle
  switch keeps everything single-sided, and the pinhole stays a straight,
  short, printable channel.
- **Feet first for presses.** Presses push almost horizontally into a light
  upright body:
  - button press: about 2.5 N against about 1.75 N of friction;
  - knob press: about 5.8 N against about 2.6 N.
  Without help the device slides or tips. No leg geometry fixes this.
  Gel/adhesive-grip feet cost almost nothing and may be enough. The heavier
  fixes (a weighted base needs about 200 g of *added* steel for buttons,
  roughly 310 g total device weight, and 500 g+ added / 610 g+ total for
  the knob press; changing the layout) are only worth committing to once a
  physical test shows feet alone fail.

## Alternatives considered

- **Flat desk slab** (proposal Option A, about 118 x 52 x 14 mm) or
  **compact slab** (Option C, about 102 x 50 x 14 mm). Simpler shells, but
  the screen is viewed steeply off-axis. Not what the user wants.
- **20 degree tilted wedge** (Option B, 6a). Better readability than flat,
  but a misreading of the user's sketch.
- **Terraced two-peak shell** (6b). A misreading of the sketch, in which
  the rear leg looked like a second "peak". Rejected.
- **Single rear strut.** Marginal against knob-turning torque unless its
  foot is about 80 mm wide.
- **USB-C pigtail** from an edge-mount J401 to a rear panel socket. Cheap and
  hand-assembled, but an extra cable and part. The user chose the vertical
  receptacle.
- **BOOTSEL/RESET pinholes through the back or bottom.** Back access needs
  back-side SMT, the same cost problem as USB-C. The bottom is the small
  base against the table, which is awkward on an upright body. Rejected
  for the top edge.
- **Top-edge pinhole onto the existing top-actuated PTS645 via a printed
  lever/bell-crank.** That keeps the part, but a tiny printed lever is
  fragile and fussy. Rejected in favour of a right-angle switch.
- **Committing up front to a weighted base, two-handed use or top-edge
  buttons.** Deferred until a physical test.

## Consequences

- **PCB layout: full redesign, not a tweak of PR #33.**
  - PR #33's outline (100 x 55), encoder side, J501 orientation and
    position, missing panel-shadow keep-out and USB-C placement are all
    incompatible with this form factor.
  - The board must be re-placed and re-routed for the ~118 x 50 mm upright
    outline, after the `pilink-kt4` netlist fix.
  - The scripted placement + Freerouting pipeline, the schematic and the
    footprints otherwise carry over.
- **Schematic/BOM: J401 changes part.** The current HRO TYPE-C-31-M-12 is
  horizontal edge-mount. It needs replacing with a vertical-mount USB-C
  receptacle on the board's back side. That means either JLCPCB
  double-sided assembly (cost increase) or a through-hole-legged part
  soldered by hand. Selection is in `pilink-0do`.
- **Schematic/BOM: SW101/SW102 change part** to a side-actuated SMD tact
  switch (`pilink-7el.10`). Same nets, footprint change only. PCB placement:
  at the top edge, above the panel's centre region, clear of the ESP32
  (upper-left) and the button zone (right). The BOOTSEL line is the flash
  `QSPI_SS` net, and putting the switch at the top edge adds about
  20-30 mm of stub on that chip-select. That's fine for a chip select, but
  the re-placement should keep the stub off the QSPI clock/data bundle.
- **Enclosure (`pilink-8hx.*`):** front shell (face, window, button and knob
  openings), back shell (PCB mount, rear USB-C opening, leg bosses), a
  two-leg A-frame, feet pockets sized for gel/rubber pads, and an antenna
  location in the top wall. A weighted base stays possible as a fallback,
  so the base design shouldn't rule out adding a ballast pocket later.
- **Physical test required (the user):** print a sample, fit the feet, and
  check whether button and knob presses stay put. The result decides
  whether any fallback is needed.
- **Open verifications that still apply:**
  - `pilink-0o2`: display FPC contact side and the J501 placement rule;
  - `pilink-g8a`: **resolved** — encoder torque (10±7 mN·m) and push force
    (6 +2.5/-2 N) confirmed from Alps' own EC11E18244AU data, matching the
    figures already used here. Body height was initially misread as
    7.5mm max (that's a footprint dimension); corrected to housing ~4.5mm /
    shaft tip ~24.5mm above the PCB, moving the proud-knob figure above
    from ~12.5mm to ~17mm. See
    `.research/findings/2026-11-15-encoder-ec11e18244au-specs.md`;
  - `pilink-8wx`: antenna part.
  - `pilink-3ob`: **resolved** — re-verified the 6c envelope figures above
    against the corrected ~17 mm knob / ~4 mm bushing proud figures, and
    against the knob cap's own Ø18 mm (9 mm radius) size, not just the
    shaft-axis point. Standing height (~58 mm) and the table-contact
    footprint (~122 x 50 mm) are both unaffected: the knob cap's own top
    rim edge tops out around 31 mm above the floor (axis point ~22.8 mm
    plus 9 mm x cos(15 deg) ≈ 8.7 mm for the cap's radius), well under the
    58 mm body/leg top, and never touches the table. What does change:
    the knob's own forward reach past the body's base front edge. The
    shaft-axis point alone moves from about 7 mm (old, incorrect
    protrusion figure) to about 11.5 mm (corrected protrusion figure); the
    knob cap's lower-front rim edge — the device's true forward-most
    point, 9 mm x sin(15 deg) ≈ 2.3 mm further forward than the axis point
    — reaches about 13.8 mm. That gives a new overall bounding depth (knob
    rim to the back of the feet) of about 64 mm, versus the ~50 mm
    table-footprint depth. The proposal doc's 6c "Dimensions" section has
    the full derivation and the side-profile diagram's knob blob is
    redrawn to match (shifted ~4 mm further from the face, with every
    other diagram element left at its original position).
- **`AGENTS.md`** hardware summary gains a form-factor line pointing here.

## Verification: rear USB-C / antenna / FPC clearance check (`pilink-5g8`)

**SUPERSEDED in part (`pilink-2yw`, 2026-11-16):** this section's U201
coordinates and courtyard math below describe `pilink-7el.12`'s original
placement (U201 upper-left, board-local (14,12.5)). `pilink-2yw` moved
U201 to a pocket above the A/B/X/Y diamond on the right side of the board
(see `hardware/README.md`'s "PCB layout" section for the real new
coordinates) so the knob could re-centre. J401's own position and this
section's J401-vs-U.FL distance figures are from before that move and
have **not** been re-verified against it -- flagged for `pilink-8hx.4`
(antenna mount), which was already mid-review/fix when this landed, to
re-check once it picks this up. Kept below for historical context, not as
a current statement of where U201 is.

After the real placed/routed board landed (`pilink-7el.12`, PR #45,
`hardware/pico-link-hw.kicad_pcb`), checked whether J401 (USB-C), the
ESP32's U.FL antenna connector and J501/display-FPC fold zone actually
crowd each other, and whether J401 clears the planned rear legs. Method:
read the real footprint `(at ...)` coordinates and courtyard/body extents
directly out of the `.kicad_pcb` file (not the PR #45 handoff note's
numbers, though they turned out to match once the board's own origin
offset is accounted for), plus one `kicad-cli pcb drc --severity-all
--exit-code-violations` run. Board-local coordinates below are absolute
file coordinates minus the board origin: `Edge.Cuts` is a rectangle from
(100,100) to (218,150) absolute, i.e. a **118 x 50 mm** board (matches
the ADR's figure above) with board-local (0,0) at its top-left and
board-local Y increasing downward (toward J401/the legs).

- **J401 (USB-C):** `at 159 145.5` absolute on `B.Cu`, rot 0 → board-local
  **(59, 45.5)**. X=59 is exactly the board's horizontal centerline
  (118/2); Y=45.5 is 4.5 mm up from the bottom edge. Matches the PR #45
  handoff note's figures exactly (that note was already stating
  board-local coordinates). Footprint body is ~9.0 x 3.2 mm, courtyard
  ~9.0 x 5.3 mm (per the footprint's own `descr`), so J401 occupies
  roughly board-local X 54.5-63.5, Y 42.9-48.1 (courtyard out to ~47-48.2).
- **U201 (ESP32-WROOM-32UE) / antenna connector:** `at 114 112.5`
  absolute on `F.Cu`, rot 0 → board-local **(14, 12.5)** — upper-left, as
  the ADR's placement rule calls for. Walked the module footprint's 39
  pads directly: pins 1-14 run along local X=-8.75 from Y=-8.41 to
  Y=+8.1, pins 15-24 wrap the **Y=+9.35** short edge, pins 25-38 run back
  along X=+8.75. The **Y=-9.6 to -9.85 short edge has no pads at all** —
  that's the module's antenna end (on-module U.FL receptacle), with the
  Reference silkscreen also placed off that same edge (`at 0 -10.5`) —
  the courtyard's own slight asymmetry (Y -9.85..+10.35) actually extends
  slightly *further* on the opposite (pin) side, so it's weak corroborating
  evidence on its own; the no-pads edge plus the silkscreen placement are
  the real basis for this read. In board coordinates **that module edge**
  sits at board-local **Y ≈ 2.65-2.9, X ≈ 5-23** (centered X=14) — i.e. the
  edge the U.FL receptacle is somewhere along, only ~2.7-2.9 mm in from the
  board's own top edge, on the left side (exactly which corner of that edge
  the receptacle sits at wasn't confirmed from a rendered datasheet drawing
  — relevant to `pilink-8hx.4`). That means the U.FL pigtail's run from the
  module to the antenna element in the top wall is short and stays in the
  board's upper-left corner; it never approaches J401
  (board-local Y 42.9-48.1, 40+ mm away) or J501 (below). **No crowding.**
- **J501 (display FPC ZIF):** `at 159.4 119 -90` absolute on `F.Cu` →
  board-local **(59.4, 19)**, rotated 90°. Un-rotated courtyard half-extents
  from the footprint's own `descr` (X ±12.70, Y -3.60..+3.30) swap under
  the 90° rotation, giving a board-local footprint/fold-zone envelope of
  roughly X 56.1-63.0, **Y 6.3-31.7**. That sits inside the panel-shadow
  keepout rectangle drawn on `Cmts.User` (board-local X 28-87, Y 5-47),
  as expected for a connector that lives behind the panel. Against J401
  (board-local Y 42.9-48.1): **~11 mm of Y clearance** even before
  accounting for the two connectors being on opposite copper layers
  (F.Cu vs B.Cu) — J401's through-hole legs only go through the board
  thickness, they don't extend forward into J501's territory. **No
  crowding**, and as the bead anticipated, the two connectors being on
  opposite faces means this is a board-edge/cutout-space question for the
  enclosure, not a direct-collision one.
- **`kicad-cli pcb drc --severity-all`** on the current board: 86
  violations, all `hole_clearance` (8), `silk_edge_clearance` (2),
  `silk_over_copper` (44) and `silk_overlap` (32) — pre-existing
  silkscreen/hole issues elsewhere on the board (e.g. SW101's BOOTSEL
  pad/NPTH spacing), none involving J401, J501 or U201's footprints or
  courtyards. The one hit that even mentions these refs is a silkscreen
  field clearance on U501 whose net happens to be named
  `Net-(J501-LED_K)` — a net-name string match, not a J501 placement
  issue. DRC does not surface any clearance problem between these three
  features.
- **Rear legs vs. J401:** the ADR's legs are at **approximately ±40 mm
  from board center** (board-local X ≈ 19 and 99, since J401/board center
  is X=59). J401's own footprint (board-local X 54.5-63.5) sits nowhere
  near either of those X positions, so there's no planar (X/Y) conflict
  between J401 and where the legs are expected to land. **This is as far
  as this bead can check.** No physical leg geometry exists anywhere in
  this repo yet — `pilink-8hx.1` (back shell + rear legs), which actually
  places leg bosses/mounting features in 3D, hasn't run. The ±40 mm
  figure is a planning number from this ADR's own rationale section, not
  a modeled dimension to check against. What `pilink-8hx.1` still needs
  to verify once real leg geometry exists: the **3D** clearance between
  the USB-C plug's insertion envelope (receptacle + mated plug, extending
  backward out of the rear wall between the legs) and each leg's actual
  width/angle near the base — a 2D X-position check on the bare PCB
  can't rule out a leg interfering with cable/plug clearance once the
  legs have real taper and foot width.

**Conclusion:** no real interference found between J401, the antenna/U.FL
route, and J501/the FPC fold zone on the actual placed-and-routed board.
The one check this bead cannot close out is the USB-C-vs-legs fit in 3D,
because the legs don't exist as board/enclosure geometry yet — that's
`pilink-8hx.1`'s job once it runs, not a defect in the current PCB layout.
