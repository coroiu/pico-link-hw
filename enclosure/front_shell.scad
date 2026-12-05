// =================================================================
// Pico Link -- front shell (bezel / face plate)
// Bead: pilink-8hx.2
//
// NOT RENDERED, NOT DIMENSION-CHECKED. OpenSCAD is not installed in
// the environment this file was authored in (see enclosure/README.md
// / AGENTS.md's "quality gates" section) -- no fit check has been
// run. Every dimension below is cited to a source doc in the comment
// next to it; cross-reference before trusting a number, the same way
// this file's own author had to. A human with OpenSCAD (and ideally
// the sibling back-shell bead, pilink-8hx.1) still needs to open this
// and check real fit -- that's pilink-8hx.5, not done here.
//
// SIMPLIFICATION, flagged up front: this models a FLAT rectangular
// shell (face plate + straight perimeter skirt), not the real
// ~15-degree-leaning desk-clock body profile from the ADR/proposal --
// that aesthetic body shape (lean, final corner/edge treatment) is
// left for a later styling pass, once this bead and pilink-8hx.1 have
// both landed and can be checked together for fit. What this file
// focuses on getting right, from the real placed-and-routed board, is
// every opening's X/Y position and the window's size -- that is this
// bead's actual scope per its acceptance criteria.
//
// REVISION pilink-3ym (2026-11-16): U201 moved to B.Cu and the A/B/X/Y
// diamond was restored to centre (102,25) by pilink-hdl (PR #60). The four
// button bores below are back on (102,17)/(94,25)/(110,25)/(102,33); the
// knob (SW303, y=25) was never affected. Header notes below that mention
// the pilink-2yw diamond shift are history only.
//
// REVISION (code-review NOT APPROVED on 8da37dc, fixed here): (1) the
// display glass now actually registers at Z=RECESS_DEPTH (1.2mm) below
// the outer face -- see display_cutouts()/panel pocket below -- instead
// of the old geometry's real Z=FACE_T (2.0mm); (2) the board-to-face Y
// mapping is confirmed (not just inherited) to match back_shell.scad's
// own landed derivation -- see board_to_y() below; (3) the knob/encoder
// and A/B/X/Y diamond positions are updated for pilink-2yw's merged
// board re-placement (U201 moved off the knob column; knob -> true
// board-vertical-centre; diamond shifted down 9mm), and the stale
// "lower third" knob description is corrected.
//
// REVISION pilink-8hx.7 (2026-11-18): the shells are joined by four M2
// screws from the back into brass heat-set inserts in standoffs here, one
// per PCB mounting hole, clamping the PCB between the standoffs and the
// back shell's bosses; and the inner part of the rim carries on past the
// seam as a lip that locates the PCB laterally (assembly is face-down).
// See "Shell fasteners" below and common.scad.
//
// REVISION pilink-8hx.9 (2026-12-02): the printed part was a MIRROR IMAGE of
// the intended shell. Every position here is in the face frame (X left ->
// right AS SEEN FROM THE FRONT, Q up, Z = 0 at the outer face increasing
// into the body), which is a LEFT-handed frame: OpenSCAD's own axes are
// right-handed, so geometry built directly in it shows X running right ->
// left when the outer face is looked at from the front (from -Z, Y up). The
// knob and its two mounting holes came out on the right, the A/B/X/Y bores
// on the left, against the real board. The assembly preview and check_fit
// hid it: both map the face frame into the back shell's right-handed frame
// with a Z mirror, which un-mirrors this shell on screen but not in the STL.
// The geometry below is unchanged, still in the face frame (front_shell());
// the file now renders front_shell_printable(), which mirrors it in X, so
// the STL's outer face shows the face frame's left -> right layout. See
// "Printable part" at the end.
//
// REVISION pilink-crd (2026-12-05): the display panel is mounted flipped
// (wide COG border and ribbon on the KNOB side, as proven on the bench), with
// the window still centred; the pocket is 0.2mm per side (was 1.0) for the
// measured 59.0 x 41.95 x 2.3 panel; the panel is held by the shell itself
// (fixed lip on the button side, two printed flex clips on the long edges,
// knob side open over a ribbon relief) -- all in display_mount.scad, shared
// with the display_fit_test.scad test print. The flipped panel's top-knob
// corner runs under the H4 standoff: the standoff is notched to clear the
// panel and its insert pocket floor raised, so the insert sits behind the
// panel (see "Shell fasteners"). FRONT_CAVITY grew 5.5 -> 6.25 (common.scad).
// =================================================================

/* [Fasteners] */
// Melt-in hole for the M2x4x3.2 heat-set insert, mm: 3.25 (pilink-8hx.9: the user asked for +0.25 over the earlier 3.0), modelled 0.05 over the 3.2 knurl OD; small FDM holes print ~0.1-0.2 small, so the printed hole still comes out under the OD and the knurl cuts in. Insert hole-size charts give 3.0-3.2 for M2 as printed. Tune to the printer.
INSERT_HOLE_D = 3.25; // [2.6:0.05:3.4]
// Extra pocket depth below the insert, mm: room for displaced plastic and for the screw tip.
INSERT_POCKET_EXTRA = 1.0; // [0.3:0.1:1.5]
// Standoff wall around the insert's knurl OD, mm (>= 1.2: 3 perimeters at 0.4).
STANDOFF_WALL = 1.4; // [1.2:0.1:2.5]

/* [Display panel fit] */
// Pocket clearance around the panel frame, mm per side. 0.2 with a printer good to ~0.1 (printed 61 x 44 pocket measured 60.9 x 44.03) against the measured 59.0 x 41.95 frame. Tune with display_fit_test.scad, then copy here.
POCKET_CLEARANCE = 0.2; // [0.05:0.05:0.6]
// Gap between the panel's back face and the rigid retainers (button-side lip, H4 standoff notch), mm. Absorbs the unmeasured thickness tolerance and lip droop.
PANEL_BACK_GAP = 0.2; // [0.05:0.05:0.5]
// How far the button-side lip reaches over the panel's back edge, mm. Must stay under sqrt((T + gap)^2 - T^2) so the panel swings in under it (asserted).
RETAINER_LIP_OVERLAP = 0.8; // [0.4:0.1:1.0]
// Flex clips: how far below the panel's back face the barb ramp starts, mm. This is the grip: more = tighter, presses the panel harder onto the window. 0 = no preload.
CLIP_PRELOAD = 0.1; // [0:0.05:0.3]
// Flex clips: how far the barb reaches over the panel edge, mm (needs that much beam deflection on the way in).
CLIP_BARB = 0.4; // [0.2:0.05:0.6]
// Flex clips: beam thickness across the edge, mm (0.8 = two 0.4mm lines). Thicker = stiffer and more strain.
CLIP_BEAM_T = 0.8; // [0.6:0.1:1.2]

/* [Hidden] */
$fn = 48;

// pilink-6lz: board size, wall, running clearance, FACE_W/FACE_H, the
// board<->face mapping (board_to_x/board_to_q) and every board-local part
// position (panel, knob, diamond, pinholes, mounting holes) now live in ONE
// place, shared with the back shell and antenna mount.
include <common.scad>
// pilink-crd: panel pocket, window, ribbon relief and the panel retainers.
include <display_mount.scad>

/* ============================== Face / body ============================== */

// Face outline: FACE_W x FACE_H from common.scad (127.5 x 56 since
// pilink-6lz; the ADR's "about 122 W x 56 H" was for the older 118mm board).

// Face-plate thickness (WALL, common.scad, is also the perimeter wall).
// Source: proposal 6c "Body thickness" breakdown: "face 2.0 ... and a
// 2.0 mm back wall".
FACE_T = WALL;

// Depth from the outer face surface to the PCB's front surface / this
// shell's rim (where it meets the back shell, pilink-8hx.1). Since
// pilink-8hx.7 the PCB rests on this shell's insert standoffs at this depth
// and is clamped there by the back shell's bosses; the stack terms are
// shared in common.scad (FRONT_CAVITY = 5.5, Z_PCB_FRONT = 7.5).
// Source: proposal 6c "Body thickness": "face 2.0, 5.5 mm to the PCB
// (5.0 mm switches, 3.3 mm panel stack, J501 about 2 mm)" -> 2.0 + 5.5
// = 7.5 mm. The same 7.5 mm figure is independently cited in proposal
// section 1.2's "Conflict with the aesthetic ADR" note ("the face at
// about 7.5 mm above the PCB") and in this bead's own comment log
// ("the board-to-inner-face gap is only ~5.5mm").
GAP_FACE_TO_PCB = FRONT_CAVITY; // 5.5 mm, inner face surface to PCB front surface
FRONT_SHELL_DEPTH = FACE_T + GAP_FACE_TO_PCB; // 7.5 mm (= Z_PCB_FRONT)
assert(FRONT_SHELL_DEPTH == Z_PCB_FRONT, "front shell depth must match the shared stack");

// Corner radius: own styling choice, NOT sourced from a doc -- the
// aesthetic ADR (.planning/decisions/2026-11-15-enclosure-aesthetic-
// direction.md) only says "deliberate but not aggressive corner
// radii", no number given. Pick something modest; easy to retune in
// a later styling pass.
//
// pilink-lmg: 3.0mm, matching back_shell.scad's CORNER_R, so the outer rim
// no longer steps at the Z=7.5 butt joint (was 6.0 here vs 3.0 there).
// Picked 3.0 over 6.0 because the back shell's cavity corner radius derives
// from CORNER_R and its cavity must clear the PCB's square 122.5x50 corners
// (pilink-cix), and a smaller radius only ADDS material at the four outer
// corners / frees cavity corner volume (inner radius 6-2=4 -> 3-2=1), so
// no face feature (display window, encoder bore, button bores, SW101/102
// pinholes, mounting bosses) loses any clearance. check_fit.py reads this
// value for its rim-mismatch check.
CORNER_RADIUS = 3.0;

/* ===================== Face <-> board coordinate mapping =====================
   board_to_x() / board_to_q() are defined once in common.scad:
     X = board_x + MARGIN_X (2.5),  Q = QTOP (53) - board_y.
   The board is centred in the cavity with BOARD_CLEARANCE_X/Y of running
   clearance per side (common.scad). Q is "up the face", 0 at the bottom outer
   edge -- this file's own Y axis. */
function board_to_y(by) = board_to_q(by);

/* ============================ Display window ============================
   Crystalfontz CFAF240320A0-024SN, landscape. Panel size and active-area
   insets: common.scad. Since pilink-crd the wide COG/ribbon border is on the
   KNOB side (left), so the panel sits (AA_INSET_RIBBON - AA_INSET_FAR) / 2 =
   2.37mm left of the window, which stays centred on the face. Window, pocket,
   ribbon relief and retainers: display_mount.scad (WINDOW_CX/CY, PANEL_CX/CY,
   PANEL_X0.. are face-frame values from there). */
echo(str("[pilink-6lz] window centre (", WINDOW_CX, ", ", WINDOW_CY, ") vs face centre (",
         FACE_W / 2, ", ", FACE_H / 2, "); knob (", ENCODER_CX, ", ", ENCODER_CY,
         "); diamond centre X ", board_to_x(BTN_Y[0])));
assert(abs(WINDOW_CX - FACE_W / 2) < 1e-6 && abs(WINDOW_CY - FACE_H / 2) < 1e-6, "display window not centred on the face");

/* ========================= Knob / encoder opening =========================
   Alps EC11E18244AU (SW303). */

// Shaft/knob centre, board-local: ENCODER_BOARD_CX/CY in common.scad
// (pilink-4qc: (14.25, 25), the board's vertical centre and the face's
// horizontal centreline, so knob and diamond share one horizontal line).
ENCODER_CX = board_to_x(ENCODER_BOARD_CX);
ENCODER_CY = board_to_y(ENCODER_BOARD_CY);
// (= (16.75, 28) in face coordinates: Q 28 = FACE_H / 2.)

// Body / courtyard, used to size the inner-face pocket.
// Source: docs/plans/2026-11-15-product-layout-proposal.md section
// 1.2 table: "Body outline 12.0 x 11.6mm (shaft centred)".
ENCODER_BODY_W = 12.0;
ENCODER_BODY_H = 11.6;

// Heights above the PCB -- CORRECTED figures, confirmed from Alps'
// own EC11E Series catalogue (Drawing No. 2) and cross-checked
// against the part's own STEP-file bounding box. Source:
// .research/findings/2026-11-15-encoder-ec11e18244au-specs.md,
// "Body height above PCB: CORRECTED" section. These supersede the
// stale "~7-7.5mm body height" figure that this bead's own comment
// log (and the task brief that spawned this work) still carry -- that
// number was a misread of a FOOTPRINT (plan-view) dimension, not a
// height above the board. See the finding for the full correction.
ENCODER_HOUSING_H   = 4.5;  // housing top above PCB
ENCODER_BUSHING_H   = 11.5; // bushing top above PCB
ENCODER_SHAFT_TIP_H = 24.5; // shaft tip above PCB

// Clearance check (arithmetic only, not a modeled dimension): the
// housing top sits at PCB + 4.5mm = FRONT_SHELL_DEPTH - 4.5 = 3.75mm
// from the outer face (3.0 before pilink-crd), i.e. about 1.75mm BEHIND this
// file's inner face plane (FACE_T = 2.0mm) using the corrected housing height. Unlike
// the stale ~7.5mm figure, the housing does NOT need a deep pocket to
// avoid hitting the plate. This file still adds a shallow countersink
// (ENCODER_POCKET_* below) as a tolerance buffer against that ~1mm
// margin, and because the bead explicitly asks for a recessed pocket
// -- not because the corrected numbers show a hard interference.

// Bushing diameter: NOT CONFIRMED by any source read for this bead
// (checked the proposal, the ADR, and the encoder research finding --
// none states a bushing OD; a web search for this specific part
// number also came up empty on this one dimension). ASSUMED 7mm (a
// common Alps EC11-family bushing OD) plus clearance. FLAG FOR
// CONFIRMATION against a real part or Alps' own CAD/drawing before
// finalizing -- if the real bushing is bigger, only
// ENCODER_SHAFT_HOLE_DIA needs to grow, nothing else here depends on
// the exact value.
ENCODER_BUSHING_DIA_ASSUMED = 7.0;  // UNCONFIRMED, see comment above
ENCODER_SHAFT_HOLE_DIA = ENCODER_BUSHING_DIA_ASSUMED + 1.5; // 8.5mm through-plate hole

// Inner-face countersink/pocket, sized to clear the encoder body's
// 12.0 x 11.6mm footprint (bounding circle ~16.7mm) plus margin.
ENCODER_POCKET_DIA   = 18.0;
ENCODER_POCKET_DEPTH = 1.2; // mm, leaves FACE_T - this = 0.8mm of
                             // solid plate at the hole's narrow part

// Knob cap -- informational only, NOT a hole in this shell (the cap
// sits proud, outside the face, on the end of the shaft).
// Source: proposal 6c "Dimensions": knob cap Ø18mm (9mm radius);
// proud figure corrected to ~17mm above the face,
// .research/findings/2026-11-15-encoder-ec11e18244au-specs.md.
KNOB_CAP_DIA  = 18.0; // informational only
KNOB_PROUD_MM = ENCODER_SHAFT_TIP_H - FRONT_SHELL_DEPTH; // informational only: 16.25 since pilink-crd (was 17.0)

/* ============================ A/B/X/Y buttons ============================
   C&K PTS645 (SW305-SW308), diamond layout. Names below (Y/X/B/A) are
   BUTTON LABELS, not coordinate axes -- don't confuse e.g. "BTN_Y"
   with a Y coordinate. */

// Diamond positions: BTN_Y/BTN_X/BTN_B/BTN_A in common.scad (pilink-4qc:
// centre (108.25, 25), 8mm pitch; PCB SW308/SW307/SW306/SW305).
// U201 (ESP32-WROOM-32UE) is on the BACK of the board (B.Cu) since
// pilink-hdl -- no longer in a front-side pocket above the diamond, so
// there is nothing to check against on the front any more (the old
// "~0.6mm gap above the shifted diamond" note is obsolete). The diamond's
// F.CrtYd (place.py: x:[88.93,115.07] y:[13.58,36.43]) is unchanged from
// the pre-pilink-2yw layout; U201's B.Cu courtyard (y:[1.75,21.95]) overlaps
// it in XY by design -- opposite board faces, no clash. This file's
// button bores only cut the 2.0mm face plate regardless (Z 0..FACE_T).
// J501 (display FPC connector, F.Cu) courtyard bottom y=31.53 and the
// raised J401 courtyard (B.Cu) y:[34.32,39.68] are not modelled here.

// Cap size / bore clearance.
// Source: bead description + hardware/README.md: "4 A/B/X/Y plunger
// bores (diamond, caps O8mm, +/-8mm centres)".
BUTTON_CAP_DIA = 8.0;
BUTTON_BORE_CLEARANCE = 0.4; // mm diametral, own choice
BUTTON_BORE_DIA = BUTTON_CAP_DIA + BUTTON_BORE_CLEARANCE;
// Entry chamfer on the OUTER face (Z=0) side of each bore (pilink-ci0):
// 45-degree lead-in, BORE_CHAMFER mm wide/deep, so the bore mouth is
// BUTTON_BORE_DIA + 2*BORE_CHAMFER = 9.2mm at Z=0, tapering to the straight
// 8.4mm bore by Z=BORE_CHAMFER. Eases cap insertion; cosmetic edge break.
BORE_CHAMFER = 0.4; // mm

BUTTON_POSITIONS = [
    [board_to_x(BTN_Y[0]), board_to_y(BTN_Y[1])],
    [board_to_x(BTN_X[0]), board_to_y(BTN_X[1])],
    [board_to_x(BTN_B[0]), board_to_y(BTN_B[1])],
    [board_to_x(BTN_A[0]), board_to_y(BTN_A[1])],
];

/* =============== Top-edge service pinholes (SW101/SW102) ===============
   Side-actuated SMD tact switches (BOOTSEL/RESET) at the PCB's top
   edge, reached straight down through the top wall.
   Source: ADR, "front-side SMD ... reached by paperclip pinholes in
   the top edge ... pressed straight down through about a 1.5mm
   pinhole"; positions from hardware/README.md placement table:
   "SW101 (42, 2.7), SW102 (52, 2.7)". */

PINHOLE_DIA = 1.5;

// SW101_BOARD / SW102_BOARD: common.scad.
PINHOLE_X = [board_to_x(SW101_BOARD[0]), board_to_x(SW102_BOARD[0])]; // [44.5, 54.5]

// Depth (Z) position: the switches sit on the PCB's front surface, at
// Z = FRONT_SHELL_DEPTH in this file's convention, right at this
// shell's own rear opening. Not independently re-derived from a
// switch footprint -- this file doesn't model the switch itself, only
// reserves straight pinhole access to roughly where it sits.
PINHOLE_Z = FRONT_SHELL_DEPTH - 1.0;

/* ================ Antenna clearance zone (reserved only) ================
   This bead does NOT design the antenna mount -- that is
   pilink-8hx.4's own bead (`enclosure/antenna_mount.scad`), merged
   separately, which owns the real antenna geometry. This file only
   marks a debug-only, non-cutting X zone in the top wall (OpenSCAD "%"
   modifier -- previews in F5, excluded from the actual solid/STL, cuts
   or adds nothing real) so a human looking at this file's render isn't
   misled about where the antenna actually ended up.
   UPDATED: the original marker (board-local X 5-23, centered 14) cited
   the ADR's pilink-5g8 verification note about U201's U.FL-connector
   edge -- stale (U201 is now on the BACK of the board at x~99,
   pilink-hdl, and its U.FL faces the back shell); pilink-8hx.4's own fix rounds moved the REAL antenna element/mount
   well away from there, to face-local X 58.25-106.05mm (per
   enclosure/README.md's antenna_mount.scad section / the file itself),
   clear of SW101/SW102's pinhole channels. Marker moved to roughly
   match that real position instead of the stale U.FL-pad location, so
   it no longer actively misleads -- the real geometry is
   antenna_mount.scad's, this is only an approximate visual flag. */

// face-local mm, matches antenna_mount.scad's MOUNT_X_MIN/MAX (58.25..106.05):
// SW102 pinhole edge + 3.0mm margin, 47.8mm long.
ANT_ZONE_X0 = board_to_x(SW102_BOARD[0]) + PINHOLE_DIA / 2 + 3.0;
ANT_ZONE_X1 = ANT_ZONE_X0 + 47.8;

/* ===================== Shell fasteners (pilink-8hx.7) =====================
   One insert standoff per PCB mounting hole H1..H4 (PCB_MOUNT_HOLES_BOARD),
   from the inner face (Z = FACE_T) to the PCB front (Z = FRONT_SHELL_DEPTH),
   so the PCB sits on the standoff tops and the M2 screw from the back
   (common.scad: M2x12, head in the back-shell counterbore) runs through the
   PCB into a brass "M2x4x3.2" heat-set insert pressed flush into the top.
   The pocket is INSERT_LEN + INSERT_POCKET_EXTRA deep, blind, and stays in the
   standoff: its floor (Z 3.25 since pilink-crd) is above the inner face, the
   face plate is untouched. The front of the board has no part within 6mm of
   any hole (courtyards read off hardware/pico-link-hw.kicad_pcb), so a plain
   cylinder clears; check_fit.py checks it against the envelope.

   pilink-crd: H4 (board (29, 2.5)) and the flipped panel. The panel's
   top-knob corner (board (29.38, 4.0)) lies 1.55mm from H4's axis, inside
   both the 7.5mm standoff and the 3.25mm insert hole in plan, so a full
   standoff would sit on the panel. The panel is only Z 1.2..3.5 deep,
   though, and the insert Z 4.25..8.25 (FRONT_CAVITY 6.25), so they pass in
   depth: the standoff is notched by display_panel_clearance() (panel outline
   + POCKET_CLEARANCE, up to PANEL_CLEAR_Z1 = back face + PANEL_BACK_GAP),
   which leaves the standoff whole outside the panel and stops it 0.2mm
   behind the panel's corner (it doubles as a rigid stop there), and the
   insert pocket's floor is raised to NOTCH_ROOF_T above that notch wherever
   the hole comes within NOTCH_WALL_MIN of the panel outline, so no melt can
   run into the panel corner. The screw clamp is unchanged: same M2x12, same
   3.6mm engagement, tip 0.55mm above H4's raised floor (asserted). */
STANDOFF_OD = INSERT_OD + 2 * STANDOFF_WALL; // 6.0
INSERT_POCKET_DEPTH = INSERT_LEN + INSERT_POCKET_EXTRA; // 5.0
INSERT_POCKET_FLOOR_Z = FRONT_SHELL_DEPTH - INSERT_POCKET_DEPTH; // 3.25 (pilink-crd; was 2.5)
// pilink-crd: plastic kept between a raised insert-pocket floor and the panel
// notch below it (2 layers at 0.2), and the lateral wall below which a hole
// counts as reaching the notch.
NOTCH_ROOF_T = 0.4;
NOTCH_WALL_MIN = 0.4;
// A standoff that would leave a slot narrower than STANDOFF_MIN_GAP against a
// cavity wall (unprintable, and a line contact if tangent) grows until it
// fuses STANDOFF_FUSE into that wall instead -- H4, 3.5mm below the top wall,
// gets 7.5 (the back shell's H4 boss is 7.5 for the same reason).
STANDOFF_MIN_GAP = 1.0;
STANDOFF_FUSE = 0.25;
function wall_dist(p) = min(p[0] - WALL, FACE_W - WALL - p[0], p[1] - WALL, FACE_H - WALL - p[1]);
function standoff_od(p) = STANDOFF_OD / 2 > wall_dist(p) - STANDOFF_MIN_GAP
    ? max(STANDOFF_OD, 2 * (wall_dist(p) + STANDOFF_FUSE)) : STANDOFF_OD;
STANDOFF_POSITIONS = [ for (h = PCB_MOUNT_HOLES_BOARD) [board_to_x(h[0]), board_to_y(h[1])] ];

// Distance from point p to an axis-aligned w x h rectangle centred on c.
function rect_dist(p, c, w, h) = norm([max(abs(p[0] - c[0]) - w / 2, 0), max(abs(p[1] - c[1]) - h / 2, 0)]);
// ... and to a rectangle given by its X / Q ranges.
function range_dist(p, x0, x1, q0, q1) = rect_dist(p, [(x0 + x1) / 2, (q0 + q1) / 2], x1 - x0, q1 - q0);
// pilink-crd: distance from a standoff axis to the panel pocket outline, and
// the insert pocket floor there (raised over the panel notch, see above).
function pocket_dist(p) = rect_dist(p, [PANEL_CX, PANEL_CY], POCKET_W, POCKET_H);
function insert_floor_z(p) = pocket_dist(p) < INSERT_HOLE_D / 2 + NOTCH_WALL_MIN
    ? max(INSERT_POCKET_FLOOR_Z, PANEL_CLEAR_Z1 + NOTCH_ROOF_T) : INSERT_POCKET_FLOOR_Z;

assert(len([ for (l = SCREW_LENGTHS_ON_HAND) if (l == SCREW_LEN) l ]) == 1, "SCREW_LEN is not a length on hand");
assert(SCREW_ENGAGEMENT >= SCREW_MIN_ENGAGEMENT, "screw too short: thread engagement in the insert below SCREW_MIN_ENGAGEMENT");
assert(SCREW_TIP_Z >= INSERT_POCKET_FLOOR_Z + 0.5, "screw too long: tip within 0.5mm of the insert pocket floor");
assert(INSERT_POCKET_FLOOR_Z >= FACE_T, "insert pocket cuts into the face plate");
// pilink-8hx.9: the upper bound allows the MODELLED hole to exceed the knurl
// OD by no more than the LOW end of the FDM small-hole undersize
// (INSERT_HOLE_D's comment: ~0.1-0.2), so the PRINTED hole stays at or under
// the OD across that whole range: INSERT_OD + 0.1 = 3.3. Customizer values
// above that (3.35, 3.4) stop the render on purpose. (Was INSERT_HOLE_D <
// INSERT_OD, which the requested 3.25 fails.)
FDM_HOLE_UNDERSIZE_MIN = 0.1;
assert(INSERT_HOLE_D <= INSERT_OD + FDM_HOLE_UNDERSIZE_MIN && INSERT_HOLE_D > SCREW_D + 0.5, "insert melt-in hole vs knurl OD / screw");
for (i = [0 : len(STANDOFF_POSITIONS) - 1]) {
    p = STANDOFF_POSITIONS[i];
    r = standoff_od(p) / 2;
    // pilink-crd: either clear of the panel pocket by a printable gap, or
    // notched over it (no sliver either way); a notched standoff's insert
    // must sit behind the panel, with plastic between, and keep the screw
    // stack's margins.
    pd = pocket_dist(p);
    notched = pd < r;
    fz = insert_floor_z(p);
    assert(notched ? r - pd >= 0.5 : pd - r >= 0.8, str("H", i + 1, " standoff leaves a sliver against the panel pocket"));
    assert(fz <= FRONT_SHELL_DEPTH - INSERT_LEN, str("H", i + 1, " insert pocket floor above the insert's bottom"));
    assert(SCREW_TIP_Z >= fz + 0.5, str("H", i + 1, " screw tip within 0.5mm of the (raised) insert pocket floor"));
    assert(!notched || FRONT_SHELL_DEPTH - INSERT_LEN >= PANEL_CLEAR_Z1 + NOTCH_ROOF_T,
           str("H", i + 1, " insert reaches into the panel notch"));
    // Retainers: >= 0.8mm between (posts / walls), not fused.
    for (e = [[PANEL_Q1, 1], [PANEL_Q0, -1]]) {
        qa = e[0] + e[1] * POCKET_CLEARANCE;
        qb = e[0] + e[1] * (POCKET_CLEARANCE + CLIP_BEAM_T + CLIP_POST_OUT);
        assert(range_dist(p, CLIP_X0, CLIP_X1, min(qa, qb), max(qa, qb)) >= r + 0.8, str("H", i + 1, " standoff vs a panel clip"));
    }
    assert(range_dist(p, PANEL_X1 + POCKET_CLEARANCE, PANEL_X1 + POCKET_CLEARANCE + RETAINER_WALL, PANEL_Q0, PANEL_Q1) >= r + 0.8,
           str("H", i + 1, " standoff vs the panel lip wall"));
    // (the relief is cut in the plate, below the standoff's foot: it must
    // only not undercut it; H4 is 0.25 clear)
    assert(range_dist(p, PANEL_X0 - POCKET_CLEARANCE - RIBBON_RELIEF_W, PANEL_X0, RIBBON_RELIEF_Q0, RIBBON_RELIEF_Q1) >= r + 0.2,
           str("H", i + 1, " standoff undercut by the ribbon relief"));
    // Knob pocket and button bores: >= 1mm of plate between.
    assert(norm(p - [ENCODER_CX, ENCODER_CY]) >= ENCODER_POCKET_DIA / 2 + r + 1.0, str("H", i + 1, " standoff vs encoder pocket"));
    for (b = BUTTON_POSITIONS)
        assert(norm(p - b) >= BUTTON_BORE_DIA / 2 + BORE_CHAMFER + r + 1.0, str("H", i + 1, " standoff vs a button bore"));
    echo(str("[pilink-8hx.7] H", i + 1, " standoff at (", p[0], ", ", p[1], ") d", 2 * r,
             notched ? str(", NOTCHED over the panel (overlap ", r - pd, "), insert pocket floor Z ", fz)
                     : str(", ", pd - r, " clear of the panel pocket")));
}
echo(str("[pilink-8hx.7] M2x", SCREW_LEN, ": head seat Z ", SCREW_SEAT_Z, ", tip Z ", SCREW_TIP_Z,
         ", insert Z ", FRONT_SHELL_DEPTH - INSERT_LEN, "..", FRONT_SHELL_DEPTH, ", engagement ", SCREW_ENGAGEMENT,
         ", tip to pocket floor ", SCREW_TIP_Z - INSERT_POCKET_FLOOR_Z, " (H4: ", SCREW_TIP_Z - insert_floor_z(STANDOFF_POSITIONS[3]), ")"));

/* ================================ Geometry ================================ */

module rounded_rect(w, h, r) {
    rr = min(r, min(w, h) / 2 - 0.01);
    hull() {
        for (sx = [-1, 1]) for (sy = [-1, 1])
            translate([sx * (w / 2 - rr), sy * (h / 2 - rr)])
                circle(r = rr);
    }
}

// Solid outer shell: face plate + perimeter skirt, as one extruded
// rounded-rect prism. Cavities/openings are cut out separately below.
module shell_solid() {
    linear_extrude(height = FRONT_SHELL_DEPTH)
        translate([FACE_W / 2, FACE_H / 2])
            rounded_rect(FACE_W, FACE_H, CORNER_RADIUS);
}

// Interior hollow: inset by WALL on all 4 sides, from just behind the
// front plate (Z = FACE_T) through the rear opening.
module shell_cavity() {
    translate([0, 0, FACE_T])
        linear_extrude(height = FRONT_SHELL_DEPTH - FACE_T + 1)
            translate([FACE_W / 2, FACE_H / 2])
                rounded_rect(FACE_W - 2 * WALL, FACE_H - 2 * WALL,
                             max(CORNER_RADIUS - WALL, 0.1));
}

module z_box(w, h, z0, z1, cx, cy) {
    translate([cx - w / 2, cy - h / 2, z0])
        cube([w, h, z1 - z0]);
}

module encoder_cutouts() {
    // through-plate hole for the bushing/shaft
    translate([ENCODER_CX, ENCODER_CY, -0.5])
        cylinder(h = FACE_T + 1, d = ENCODER_SHAFT_HOLE_DIA);
    // shallow inner-face countersink/pocket, tolerance buffer for the
    // encoder housing's wider footprint (see comment above)
    translate([ENCODER_CX, ENCODER_CY, FACE_T - ENCODER_POCKET_DEPTH])
        cylinder(h = ENCODER_POCKET_DEPTH + 0.5, d = ENCODER_POCKET_DIA);
}

module button_cutouts() {
    for (p = BUTTON_POSITIONS)
        translate([p[0], p[1], 0]) {
            translate([0, 0, -0.5])
                cylinder(h = FACE_T + 1, d = BUTTON_BORE_DIA);
            // outer-face entry chamfer (pilink-ci0): 45-degree cone,
            // extended 0.5mm below Z=0 (same slope) for a clean cut
            translate([0, 0, -0.5])
                cylinder(h = BORE_CHAMFER + 0.5,
                         d1 = BUTTON_BORE_DIA + 2 * BORE_CHAMFER + 1,
                         d2 = BUTTON_BORE_DIA);
        }
}

module pinhole_cutouts() {
    for (x = PINHOLE_X)
        translate([x, FACE_H - WALL - 0.5, PINHOLE_Z])
            rotate([-90, 0, 0])
                cylinder(h = WALL + 1, d = PINHOLE_DIA);
}

// pilink-6lz: relief in the top wall so the Ø1.13 pigtail can cross the PCB
// plane above the board's (now 1.0mm) top-edge gap; see common.scad.
// (pilink-8hx.7: runs on through the seam lip, which it removes over the
// notch's width.)
module pigtail_notch_cutout() {
    translate([PIGTAIL_NOTCH_X0, FACE_H - WALL - 0.01, PIGTAIL_NOTCH_Z0])
        cube([PIGTAIL_NOTCH_X1 - PIGTAIL_NOTCH_X0, PIGTAIL_NOTCH_DEPTH + 0.01,
              LIP_TOP_Z + 1 - PIGTAIL_NOTCH_Z0]);
}

module antenna_zone_marker() {
    %translate([ANT_ZONE_X0, FACE_H - WALL, 0])
        cube([ANT_ZONE_X1 - ANT_ZONE_X0, WALL, FRONT_SHELL_DEPTH]);
}

// pilink-8hx.7: insert standoffs, inner face -> PCB front (see "Shell
// fasteners" above). Start 0.01 inside the plate so they fuse with it.
// pilink-crd: notched where they overlap the panel (display_panel_clearance()).
module standoff_solids() {
    difference() {
        for (p = STANDOFF_POSITIONS)
            translate([p[0], p[1], FACE_T - 0.01])
                cylinder(h = FRONT_SHELL_DEPTH - FACE_T + 0.01, d = standoff_od(p));
        display_panel_clearance();
    }
}

module insert_pockets() {
    for (p = STANDOFF_POSITIONS)
        translate([p[0], p[1], insert_floor_z(p)])
            cylinder(h = FRONT_SHELL_DEPTH - insert_floor_z(p) + 0.5, d = INSERT_HOLE_D, $fn = 32);
}

// pilink-8hx.7: seam lip (common.scad LIP_*). The inner LIP_T of the
// perimeter wall carries on LIP_H past the PCB front surface, its inner face
// flush with the cavity wall (so the board edges keep BOARD_CLEARANCE_X/Y to
// it) and its outer face LIP_CLEARANCE inside the back shell's rabbet.
// Concentric with the outer corners, like the cavity, so it is LIP_T thick
// round them too; the board's square corners clear the cavity's 1mm inner
// corner radius by 0.5mm.
LIP_TOP_Z = FRONT_SHELL_DEPTH + LIP_H; // 10.0
assert(LIP_TOP_Z >= Z_PCB_BACK + 0.5, "seam lip must cover the PCB edge over its whole thickness, plus a lead-in");
module seam_lip() {
    translate([0, 0, FRONT_SHELL_DEPTH - 0.01])
        linear_extrude(height = LIP_H + 0.01)
            translate([FACE_W / 2, FACE_H / 2])
                difference() {
                    rounded_rect(FACE_W - 2 * (WALL - LIP_T), FACE_H - 2 * (WALL - LIP_T),
                                 CORNER_RADIUS - (WALL - LIP_T));
                    rounded_rect(FACE_W - 2 * WALL, FACE_H - 2 * WALL,
                                 max(CORNER_RADIUS - WALL, 0.1));
                }
}

module front_shell() {
    difference() {
        union() {
            difference() {
                shell_solid();
                shell_cavity();
            }
            standoff_solids();
            seam_lip();
            display_fixed_retainers();   // pilink-crd: lip + wall, clip posts, corner stub
        }
        display_cutouts();               // window, panel pocket, ribbon relief
        encoder_cutouts();
        button_cutouts();
        pinhole_cutouts();
        pigtail_notch_cutout();
        insert_pockets();
    }
    display_clip_beams();                // pilink-crd: flex clips (barbs reach into the panel by CLIP_PRELOAD)
    antenna_zone_marker();
}

/* ============================== Printable part ==============================
   pilink-8hx.9. front_shell() above is built in the face frame: X left ->
   right as seen from the front, Q up, Z = 0 at the outer face and increasing
   INTO the body. With X and Q fixed that way, a Z axis pointing away from the
   viewer makes the frame left-handed (the back shell's local frame, whose bz
   points TOWARD the front viewer, is the right-handed one and needs no
   correction). Rendered as-is, the solid is the mirror image of the real
   shell: seen from the front (from -Z, Q up) its X runs right -> left.

   The PCB fixes which one is right. In KiCad's top (F.Cu) view, x runs right
   and y down, and that is the board as seen from the front of the product
   (its component side faces the face plate): knob SW303 at board x 14.25 on
   the left, the A/B/X/Y diamond SW305-308 at x 100.25-116.25 on the right,
   H1/H4 (x 10 / 29) beside the knob and H2/H3 (x 116.5) beside the buttons.

   front_shell_printable() mirrors X about the face's vertical centreline,
   model X = FACE_W - face X, which turns the solid into the real shell: the
   outer face, looked at from the front, now shows face X left -> right like
   the board's F.Cu side. Only the handedness changes. Print orientation
   (outer face on the bed, open side up), every face-frame constant, echo and
   assert above, and the shell's fit against the back shell are untouched.
   Tools that place this shell in the face frame (enclosure/scripts/
   check_fit.py, preview/scripts/export_enclosure.py) call front_shell()
   themselves, or undo this mirror, before their own face -> world Z mirror. */
module front_shell_printable() {
    translate([FACE_W, 0, 0])
        mirror([1, 0, 0])
            front_shell();
}

front_shell_printable();

/* ================================ Open items ================================
   (summarized here for anyone reading just this file; also in the PR
   body for pilink-8hx.2)
   1. No OpenSCAD render/fit check was possible -- not installed in
      this environment. Needs a human with OpenSCAD, ideally once
      pilink-8hx.1 (back shell) also exists, to confirm real fit
      (pilink-8hx.5).
   2. Encoder bushing diameter is an ASSUMED 7mm, not confirmed from
      any source read for this bead -- confirm against a real part or
      Alps' CAD drawing before finalizing ENCODER_SHAFT_HOLE_DIA.
   3. RESOLVED: the board<->face mapping is defined once in common.scad
      (pilink-6lz) and shared with every other part.
   4. RESOLVED (pilink-4qc + pilink-6lz): the display window is centred on
      the face (WINDOW_CX == FACE_W / 2, WINDOW_CY == FACE_H / 2).
   5. This is a flat rectangular shell, not the ADR's ~15-degree-
      leaning body profile, and has no final corner/edge styling pass.
   6. RESOLVED (pilink-8hx.7): four M2x12 socket head screws from the
      back, through counterbored back-shell bosses and the PCB's H1..H4,
      into M2x4x3.2 heat-set inserts in this shell's standoffs; nothing
      shows on the face (aesthetic ADR). A seam lip locates the PCB and
      registers the back shell's rabbet. Still needs a printed fit check
      (insert hole, lip/rabbet clearance, screw feel): pilink-8hx.5.
   7. pilink-6lz: re-derived for the 122.5 x 50 board of pilink-4qc, face
      127.5 x 56, 0.5mm (X) / 1.0mm (Y) board clearance per side. Every
      board-local position now comes from common.scad.
   8. pilink-crd: flipped panel (ribbon to the knob), 0.2mm pocket, panel
      held by a fixed lip + two printed flex clips (display_mount.scad), H4
      standoff notched over the panel corner, FRONT_CAVITY 6.25. Needs a
      printed fit check: display_fit_test.scad first (pocket, window, clip
      grip, lip swing-in), then the shell (H4 corner, ribbon fold).
*/
