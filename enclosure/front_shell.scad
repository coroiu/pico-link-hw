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
// display glass now actually registers at Z=RECESS_DEPTH (1.2mm then; 0.8 since pilink-crd) below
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
// corner reaches the H4 standoff: the panel sits PANEL_DROP (0.85mm) below the
// face centre so the pocket outline clears H4's insert hole, and every
// standoff stops at the pocket outline over its full height, so nothing
// rigid hangs over the panel's way in from the back (review of PR #118; the
// standoffs now live in front_standoffs.scad, shared with the test print).
// FRONT_CAVITY grew 5.5 -> 6.25 (common.scad). After the first test print
// fit (2026-12-05): the plate in front of the panel is thinner (RECESS_DEPTH
// 1.2 -> 0.8, the 0.4 goes behind the panel), and the window shows 0.8mm of
// black round the active area with a 45-degree bevel to the face ([Display
// window] below; display_mount.scad). 2026-12-06: a self-tapping M2 did not
// start in a printed 1.7mm pilot, so the heat-set inserts stay; their hole
// is 3.1 (3.25 was slightly loose on the user's printer) and PANEL_DROP
// 0.85 (was 1.0: the screen 0.15mm higher).
//
// REVISION pilink-1c1 (2026-12-09): two snap clips in the side walls' seam
// lip hold the PCB down on the standoffs before the back shell goes on (user
// feedback: the board moved around while the back shell was fitted). This
// revisits the 2026-11-18 "no snap tabs" decision (user decision; see "PCB
// retention clips" below and enclosure/README.md). The screws stay the clamp.
// =================================================================

/* [Fasteners] */
// Melt-in hole for the M2x4x3.2 heat-set insert, mm: 3.1 (pilink-crd, 2026-12-06: measured on the user's printer, the insert went into 3.25 well but slightly loose; 3.25 was pilink-8hx.9's +0.25 over the earlier 3.0). 0.1 under the 3.2 knurl OD, so the knurl cuts in. Insert hole-size charts give 3.0-3.2 for M2 as printed. Tune to the printer; above 3.1 the H4 hole gets closer than 0.6 to the panel pocket and the render stops (front_standoffs.scad).
INSERT_HOLE_D = 3.1; // [2.6:0.05:3.4]
// Extra pocket depth below the insert, mm: room for displaced plastic and for the screw tip.
INSERT_POCKET_EXTRA = 1.0; // [0.3:0.1:1.5]
// Standoff wall around the insert's knurl OD, mm (>= 1.2: 3 perimeters at 0.4).
STANDOFF_WALL = 1.4; // [1.2:0.1:2.5]

/* [Display window] */
// Plate thickness in front of the panel = depth of the glass below the outer face, mm. Was 1.2; 0.8 puts the screen closer to the face (the 0.4 goes behind the panel; FRONT_CAVITY unchanged).
RECESS_DEPTH = 0.8; // [0.6:0.1:1.4]
// Black border shown round the active area at the screen plane, mm per side.
WINDOW_REVEAL = 0.8; // [0:0.1:1.4]
// Straight land at the screen plane before the 45-degree bevel toward the outer face, mm.
WINDOW_LAND = 0.2; // [0.1:0.05:0.6]

/* [Display panel fit] */
// Pocket clearance around the panel frame, mm per side. 0.2 with a printer good to ~0.1 (printed 61 x 44 pocket measured 60.9 x 44.03) against the measured 59.0 x 41.95 frame; the first display_fit_test.scad print (2026-12-05) fit perfectly with this group's values. Tune there, then copy here.
POCKET_CLEARANCE = 0.2; // [0.05:0.05:0.6]
// Gap between the panel's back face and the rigid button-side lip, mm. Absorbs thickness tolerance and lip droop; with RETAINER_LIP_OVERLAP it sets how steeply the panel can be swung in under the lip (display_mount.scad echoes the limit).
PANEL_BACK_GAP = 0.2; // [0.05:0.05:0.5]
// How far the button-side lip reaches over the panel's back edge, mm. Longer = less tilt possible while swinging the panel in (INSERT_TILT_DEG must still fit, asserted).
RETAINER_LIP_OVERLAP = 0.8; // [0.4:0.1:1.0]
// Flex clips: how far below the panel's back face the barb ramp starts, mm. This is the grip: more = tighter, presses the panel harder onto the window. 0 = no preload.
CLIP_PRELOAD = 0.1; // [0:0.05:0.3]
// Flex clips: how far the barb reaches over the panel edge, mm (needs that much beam deflection on the way in).
CLIP_BARB = 0.4; // [0.2:0.05:0.6]
// Flex clips: beam thickness across the edge, mm (0.8 = two 0.4mm lines). Thicker = stiffer and more strain.
CLIP_BEAM_T = 0.8; // [0.6:0.1:1.2]

/* [PCB retention clips] */
// pilink-1c1: two snap clips, one in the seam lip of each side wall, hold the PCB down on the standoffs once it is pressed in, so it stays put while the back shell goes on. An assembly aid only: the four back-shell screws stay the clamp. false = the plain lip, as before.
PCB_CLIP_ENABLED = true;
// Free length of each clip beam along the side wall, mm. Longer = softer and less strain (worst case asserted <= 2.5%), but a longer bridge to print.
PCB_CLIP_LEN = 22; // [20:1:30]
// How far each barb reaches over the board's back face past its nominal edge, mm. The board has BOARD_CLEARANCE_X (0.5) of play each way, so pushed fully to the other side it keeps this - 0.5 of grip.
PCB_CLIP_BARB = 0.7; // [0.6:0.05:0.9]
// Gap between a barb and the back of a nominal 1.6mm board at its nominal edge, mm: how far the board can lift before the clips catch it. A board at the +0.16 thickness limit takes up 0.16 of it and deflects the beams by the rest (they must stay clear of the back shell's rabbet, asserted).
PCB_CLIP_PLAY = 0.05; // [0:0.05:0.3]

/* [Styling] */
// pilink-4pk: "gem-cut" corners: a 45-degree plan-view clip on all four vertical corners (carried on through back_shell.scad), a bevel round the whole face perimeter and a facet across each face corner. Dimensions are shared with the back shell in common.scad ("Faceted corners"). false = the plain CORNER_RADIUS rounds. Keep back_shell.scad's FACETED_CORNER_ENABLED the same, or the outline steps at the seam.
FACETED_CORNER_ENABLED = true;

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
// shared in common.scad (FRONT_CAVITY = 6.25, Z_PCB_FRONT = 8.25).
// Origin: proposal 6c "Body thickness": "face 2.0, 5.5 mm to the PCB
// (5.0 mm switches, 3.3 mm panel stack, J501 about 2 mm)" -> 2.0 + 5.5
// = 7.5 mm, the depth until pilink-crd added 0.75mm behind the measured
// 2.3mm panel (user decision 2026-12-05): 2.0 + 6.25 = 8.25 mm.
GAP_FACE_TO_PCB = FRONT_CAVITY; // 6.25 mm, inner face surface to PCB front surface
FRONT_SHELL_DEPTH = FACE_T + GAP_FACE_TO_PCB; // 8.25 mm (= Z_PCB_FRONT)
assert(FRONT_SHELL_DEPTH == Z_PCB_FRONT, "front shell depth must match the shared stack");

// Corner radius: own styling choice, NOT sourced from a doc -- the
// aesthetic ADR (.planning/decisions/2026-11-15-enclosure-aesthetic-
// direction.md) only says "deliberate but not aggressive corner
// radii", no number given. Pick something modest; easy to retune in
// a later styling pass.
//
// pilink-lmg: 3.0mm, matching back_shell.scad's CORNER_R, so the outer rim
// no longer steps at the butt joint (Z 8.25 since pilink-crd; was 6.0 here vs 3.0 there).
// Picked 3.0 over 6.0 because the back shell's cavity corner radius derives
// from CORNER_R and its cavity must clear the PCB's square 122.5x50 corners
// (pilink-cix), and a smaller radius only ADDS material at the four outer
// corners / frees cavity corner volume (inner radius 6-2=4 -> 3-2=1), so
// no face feature (display window, encoder bore, button bores, SW101/102
// pinholes, mounting bosses) loses any clearance. check_fit.py reads this
// value for its rim-mismatch check.
// pilink-4pk: the corners are faceted instead, unless
// FACETED_CORNER_ENABLED is false (see "Faceted corners" below).
CORNER_RADIUS = 3.0;

/* ========================= Faceted corners (pilink-4pk) =========================
   "Gem-cut" corners, explored on the top-left corner over several rounds of
   throwaway prototypes and approved by the user (2026-12-08; prototype
   "Variant A + tiltF45 + back-shell continuation"), then widened by the user
   to all four corners and the whole face perimeter. Shared dimensions and the
   modules: common.scad "Faceted corners". In corner-local coordinates u, v
   (in from the corner along the top/bottom and the side edge) and w = Z:
     1. Clip: 45 degrees in plan, FACET_CLIP (2.0) legs, on all four corners,
        the full depth of this shell; back_shell.scad carries the same clips
        to the back face. The outline, cavity and seam lip all come from
        common.scad faceted_outline(), i.e. the clips are offset inward with
        them: the skirt keeps WALL (2.0), the lip LIP_T (0.85) and the back
        rabbet LIP_CLEARANCE (0.15) along each clip. Each cavity corner becomes
        a chamfer at u + v = FACET_CLIP + WALL * sqrt(2) (4.83), whose clearance
        to the board's square corner (u 2.5, v 3.0; the board is centred, so
        the same at all four) is FACET_BOARD_CLEAR (0.47; 0.5 at the rounds),
        asserted.
     2. Bevel: FACET_BEVEL_W (2.0) wide at FACET_BEVEL_ANGLE (50 deg) from the
        face plane, i.e. FACET_BEVEL_INSET (1.29) in on the face and
        FACET_BEVEL_RISE (1.53) up the wall, round the whole face perimeter
        (the bottom edge too: on this shell it is the FRONT-bottom edge, ~9mm
        above the table at LEAN 30; the bed datum is the back shell's
        bottom-REAR edge, not bevelled). The four edge bevels meet inside the
        corner facets. 50 deg (40 from vertical) prints face-down with no
        support -- a hard constraint, asserted.
     3. Corner facet at each face corner: the plane u/FACET_CUT_U +
        v/FACET_CUT_V + w/FACET_CUT_W = 1 (9 / 9 / 6.5), FACET_CUT_ANGLE =
        45.6 deg from the bed: the most front-facing tilt that still prints
        face-down unsupported ("tiltF45"; 9/9/4, 32 deg, needed support and
        was rejected). It meets the clip at Z FACET_CUT_Z_AT_CLIP (5.06), well
        in front of the seam (asserted).
     4. Gusset: at the cavity's corner chamfer the facet plane reaches Z 3.0,
        past the face plate (Z 2.0), so each cut would open 0.71mm into the
        cavity. The cavity is cut back by a second plane parallel to the
        facet, FACET_MIN_WALL (1.6) behind it: a small wedge in each cavity
        corner, up to FACET_GUSSET_Z (5.30) deep and FACET_GUSSET_REACH (7.40)
        along the walls from the corner (prototype: ~1.6 on its simplified
        box; re-derived here on the real cavity). It faces up and in, so it
        prints without support. Gussets and facets are asserted >= 1mm clear,
        in plan, of every standoff, the panel pocket / ribbon relief / panel
        retainers, the knob cap and encoder pocket, the button bores, the
        SW101/SW102 pinholes, the pigtail notch and the antenna zone; the
        gussets also end >= 1mm in front of the PCB. */
FACET_MIN_PRINT_ANGLE = 45;  // least facet angle from the bed that prints face-down unsupported, deg
FACET_CUT_ANGLE = acos(FACET_N[2] / norm(FACET_N));        // 45.6 deg from the bed
FACET_CAV_UV = FACET_CLIP + WALL * sqrt(2);                // 4.83: cavity corner chamfer, u + v
FACET_BOARD_CLEAR = (MARGIN_X + FACE_H - QTOP - FACET_CAV_UV) / sqrt(2); // 0.47: board corner to the cavity chamfer
// least FACET_N . [u, v] on the cavity's corner chamfer (an end of it)
FACET_CAV_MIN = min(WALL / FACET_CUT_U + (FACET_CAV_UV - WALL) / FACET_CUT_V, (FACET_CAV_UV - WALL) / FACET_CUT_U + WALL / FACET_CUT_V);
FACET_CAV_OPEN = (1 - FACET_CAV_MIN - FACE_T / FACET_CUT_W) / norm(FACET_N); // 0.71: how far the cavity pokes past the facet (> 0: gusset needed)
FACET_GUSSET_Z = FACET_CUT_W * (FACET_GUSSET_C - FACET_CAV_MIN);             // 5.30: gusset depth at the cavity corner
FACET_GUSSET_REACH = max(FACET_CUT_U * (FACET_GUSSET_C - WALL / FACET_CUT_V - FACE_T / FACET_CUT_W), FACET_CUT_V * (FACET_GUSSET_C - WALL / FACET_CUT_U - FACE_T / FACET_CUT_W)); // 7.40: along the top / left wall from the corner
FACET_BEVEL_WALL = (WALL / FACET_BEVEL_INSET + FACE_T / FACET_BEVEL_RISE - 1) / norm([1 / FACET_BEVEL_INSET, 1 / FACET_BEVEL_RISE]); // 1.83: wall left behind the bevel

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
   2.37mm left of the window, which stays centred on the face left-right; up
   and down both sit PANEL_DROP (0.85mm) below the face centre, to clear H4's
   insert (common.scad). Window, pocket, ribbon relief and retainers:
   display_mount.scad (WINDOW_CX/CY, PANEL_CX/CY, PANEL_X0.. are face-frame
   values from there). */
echo(str("[pilink-6lz] window centre (", WINDOW_CX, ", ", WINDOW_CY, ") vs face centre (",
         FACE_W / 2, ", ", FACE_H / 2, "); knob (", ENCODER_CX, ", ", ENCODER_CY,
         "); diamond centre X ", board_to_x(BTN_Y[0])));
assert(abs(WINDOW_CX - FACE_W / 2) < 1e-6, "display window not centred left-right on the face");
assert(abs(FACE_H / 2 - WINDOW_CY - PANEL_DROP) < 1e-6 && PANEL_DROP >= 0 && PANEL_DROP <= 1.0,
       "display window must sit PANEL_DROP (0..1mm, brief) below the face centre");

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
// J501 (display FPC connector, F.Cu) and J401 (USB-C, B.Cu) are not
// modelled here and no front-shell geometry depends on where they are, so
// this file has no BOARD_REV (pilink-u01; back_shell.scad's toggle moves
// the USB-C opening). J501 is at board (65.52, 18) on Rev A, reached through
// the bench FPC extension, and under the panel at (56.40, 33.10) on Rev B
// (pilink-jro), where check_fit.sh --board-rev B checks the tail's run to it
// against this shell. J401's courtyard y:[34.31,39.69] is the same on both.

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

   pilink-crd: H4 (board (29, 2.5)) and the flipped panel. The standoff
   geometry now lives in front_standoffs.scad (shared with the display fit
   test print). Every standoff stops at the display pocket's outline over its
   full height, because the panel goes in from the open back; only H4 reaches
   it. To keep H4's insert out of the panel's path, the panel sits PANEL_DROP
   (0.85mm) low (common.scad): its pocket outline is then 0.61mm outside the
   3.1mm insert hole, so the hole keeps a closed wall and the brass knurl
   (3.2) is 0.56mm clear of the pocket. The screw clamp is unchanged: same M2x12, same
   3.6mm engagement, standard pocket floor. */
// (included here, after FACE_T / FRONT_SHELL_DEPTH, so check_fit.py's
// line-by-line reader sees them first)
include <front_standoffs.scad>
assert(len([ for (l = SCREW_LENGTHS_ON_HAND) if (l == SCREW_LEN) l ]) == 1, "SCREW_LEN is not a length on hand");
assert(SCREW_ENGAGEMENT >= SCREW_MIN_ENGAGEMENT, "screw too short: thread engagement in the insert below SCREW_MIN_ENGAGEMENT");
assert(SCREW_TIP_Z >= INSERT_POCKET_FLOOR_Z + 0.5, "screw too long: tip within 0.5mm of the insert pocket floor");
assert(INSERT_POCKET_FLOOR_Z >= FACE_T, "insert pocket cuts into the face plate");
// pilink-8hx.9: the upper bound allows the MODELLED hole to exceed the knurl
// OD by no more than the LOW end of the FDM small-hole undersize
// (~0.1-0.2), so the PRINTED hole stays at or under the OD across that whole
// range: INSERT_OD + 0.1 = 3.3. Customizer values above that (3.35, 3.4) stop
// the render on purpose. (Was INSERT_HOLE_D < INSERT_OD, which pilink-8hx.9's
// 3.25 failed; the 3.1 of pilink-crd passes both.)
FDM_HOLE_UNDERSIZE_MIN = 0.1;
assert(INSERT_HOLE_D <= INSERT_OD + FDM_HOLE_UNDERSIZE_MIN && INSERT_HOLE_D > SCREW_D + 0.5, "insert melt-in hole vs knurl OD / screw");
for (i = [0 : len(STANDOFF_POSITIONS) - 1]) {
    p = STANDOFF_POSITIONS[i];
    r = standoff_od(p) / 2;
    // (panel pocket, clips, lip wall, ribbon relief: front_standoffs.scad)
    // Knob pocket and button bores: >= 1mm of plate between.
    assert(norm(p - [ENCODER_CX, ENCODER_CY]) >= ENCODER_POCKET_DIA / 2 + r + 1.0, str("H", i + 1, " standoff vs encoder pocket"));
    for (b = BUTTON_POSITIONS)
        assert(norm(p - b) >= BUTTON_BORE_DIA / 2 + BORE_CHAMFER + r + 1.0, str("H", i + 1, " standoff vs a button bore"));
}
echo(str("[pilink-8hx.7] M2x", SCREW_LEN, ": head seat Z ", SCREW_SEAT_Z, ", tip Z ", SCREW_TIP_Z,
         ", insert Z ", FRONT_SHELL_DEPTH - INSERT_LEN, "..", FRONT_SHELL_DEPTH, ", engagement ", SCREW_ENGAGEMENT,
         ", tip to pocket floor ", SCREW_TIP_Z - INSERT_POCKET_FLOOR_Z));

/* =================== Faceted corner checks (pilink-4pk) ===================
   Constants and rationale: "Faceted corners" above. Only checked when the
   corners are on; with FACETED_CORNER_ENABLED = false none of the geometry is
   built. Plan clearances use common.scad facet_min_dist(): the footprint of a
   facet is widest on the face (Z 0, c = 1), of a gusset on the inner face
   (Z FACE_T). */
FACET_GUSSET_PLAN_C = FACET_GUSSET_C - FACE_T / FACET_CUT_W;
// Round features [centre, radius] in the cavity / plate, face frame.
FACET_ROUND_FEATURES = concat(
    [ for (p = STANDOFF_POSITIONS) [p, standoff_od(p) / 2] ],
    [ for (b = BUTTON_POSITIONS) [b, BUTTON_BORE_DIA / 2 + BORE_CHAMFER] ],
    [ for (x = PINHOLE_X) [[x, FACE_H - WALL], PINHOLE_DIA / 2] ],
    [[[ENCODER_CX, ENCODER_CY], max(ENCODER_POCKET_DIA, KNOB_CAP_DIA) / 2]]);
// Rectangular zones [X0, X1, Q0, Q1]: panel pocket + ribbon relief + retainers,
// pigtail notch, antenna mount zone (front_shell's marker, 3mm deep).
FACET_PANEL_ZONE_DQ = POCKET_CLEARANCE + CLIP_BEAM_T + CLIP_POST_OUT;
FACET_RECT_FEATURES = [
    [PANEL_X0 - POCKET_CLEARANCE - RIBBON_RELIEF_W, PANEL_X1 + POCKET_CLEARANCE + RETAINER_WALL,
     PANEL_Q0 - FACET_PANEL_ZONE_DQ, PANEL_Q1 + FACET_PANEL_ZONE_DQ],
    [PIGTAIL_NOTCH_X0, PIGTAIL_NOTCH_X1, FACE_H - WALL, FACE_H],
    [ANT_ZONE_X0, ANT_ZONE_X1, FACE_H - WALL - 3, FACE_H]];
// Least plan clearance of all the features above to the footprints at c.
function facet_feature_margin(c) = min(concat(
    [ for (f = FACET_ROUND_FEATURES) facet_min_dist([f[0]], c) - f[1] ],
    [ for (r = FACET_RECT_FEATURES) facet_min_dist([[r[0], r[2]], [r[1], r[2]], [r[0], r[3]], [r[1], r[3]]], c) ]));
FACET_GUSSET_MARGIN = facet_feature_margin(FACET_GUSSET_PLAN_C);
FACET_CUT_MARGIN = facet_feature_margin(1);
if (FACETED_CORNER_ENABLED) {
    assert(FACET_BEVEL_ANGLE >= FACET_MIN_PRINT_ANGLE, "corner bevel too shallow to print face-down without support");
    assert(FACET_CUT_ANGLE >= FACET_MIN_PRINT_ANGLE, str("corner facet at ", FACET_CUT_ANGLE, " deg from the bed: needs support face-down (deepen FACET_CUT_W)"));
    assert(FACET_CUT_U > FACET_CLIP + FACET_BEVEL_INSET && FACET_CUT_V > FACET_CLIP + FACET_BEVEL_INSET, "corner facet smaller than the clip + bevel it truncates");
    assert(FACET_CUT_Z_AT_CLIP <= FRONT_SHELL_DEPTH - 1.0, "corner facet reaches the seam: the clip must run through it at full size");
    assert(FACET_BEVEL_RISE <= FRONT_SHELL_DEPTH - 1.0 && FACET_BEVEL_WALL >= 1.2, "corner bevel too deep: wall behind it < 1.2mm");
    assert(FACET_BOARD_CLEAR >= 0.4, "cavity corner chamfer within 0.4mm of the board's corner (common.scad tolerance budget)");
    assert(FACET_GUSSET_Z <= FRONT_SHELL_DEPTH - 1.0, "corner gusset within 1mm of the PCB front");
    assert(FACET_GUSSET_MARGIN >= 1.0, str("a corner gusset is within 1mm (", FACET_GUSSET_MARGIN, ") of a standoff / bore / pinhole / the panel zone / notch"));
    assert(FACET_CUT_MARGIN >= 1.0, str("a corner facet is within 1mm (", FACET_CUT_MARGIN, ") of the knob cap / a bore / a standoff / the panel zone"));
    echo(str("[pilink-4pk] faceted corners (all 4): clip ", FACET_CLIP, ", perimeter bevel ", FACET_BEVEL_W, " @ ", FACET_BEVEL_ANGLE,
             " deg (inset ", FACET_BEVEL_INSET, ", rise ", FACET_BEVEL_RISE, ", wall behind ", FACET_BEVEL_WALL,
             "), facets ", FACET_CUT_U, "/", FACET_CUT_V, "/", FACET_CUT_W, " at ", FACET_CUT_ANGLE,
             " deg from the bed, meet the clips at Z ", FACET_CUT_Z_AT_CLIP, "; cavity past a facet ", FACET_CAV_OPEN,
             " -> gussets ", FACET_MIN_WALL, " thick, Z <= ", FACET_GUSSET_Z, ", reach ", FACET_GUSSET_REACH,
             "; least plan clearance to a feature: gussets ", FACET_GUSSET_MARGIN, ", facets ", FACET_CUT_MARGIN,
             "; board corner to cavity chamfer ", FACET_BOARD_CLEAR));
} else {
    echo("[pilink-4pk] faceted corners OFF: plain CORNER_RADIUS rounds");
}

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
// pilink-4pk: with FACETED_CORNER_ENABLED the outline (and the cavity and
// seam lip below, inset from it) has the four corner clips (common.scad
// faceted_outline()); otherwise it is the plain rounded rectangle as before.
// The faceted variant also carries the seam lip's outer prism (see seam_lip()
// below): the one cavity cut then forms the skirt's inner wall and the lip's
// inner face together, so the two never meet as separately built coincident
// faces (which left a non-manifold edge in the exported STL).
module shell_solid() {
    if (FACETED_CORNER_ENABLED) {
        linear_extrude(height = FRONT_SHELL_DEPTH)
            faceted_outline();
        translate([0, 0, FRONT_SHELL_DEPTH - 0.01])
            linear_extrude(height = LIP_H + 0.01)
                faceted_outline(WALL - LIP_T);
    } else
        linear_extrude(height = FRONT_SHELL_DEPTH)
            translate([FACE_W / 2, FACE_H / 2])
                rounded_rect(FACE_W, FACE_H, CORNER_RADIUS);
}

// Interior hollow: inset by WALL on all 4 sides, from just behind the
// front plate (Z = FACE_T) through the rear opening. pilink-4pk: minus the
// gussets behind the corner facets, and (faceted) on through the seam lip.
module shell_cavity() {
    difference() {
        translate([0, 0, FACE_T])
            linear_extrude(height = (FACETED_CORNER_ENABLED ? LIP_TOP_Z : FRONT_SHELL_DEPTH) - FACE_T + 1)
                if (FACETED_CORNER_ENABLED)
                    faceted_outline(WALL);
                else
                    translate([FACE_W / 2, FACE_H / 2])
                        rounded_rect(FACE_W - 2 * WALL, FACE_H - 2 * WALL,
                                     max(CORNER_RADIUS - WALL, 0.1));
        if (FACETED_CORNER_ENABLED)
            facet_gussets();
    }
}

/* ---- Faceted corners (pilink-4pk): modules in common.scad ---- */

// Gussets: the corner regions behind the four facets, kept solid.
module facet_gussets() {
    for (c = FACET_CORNERS) facet_at(c) facet_corner_region(FACET_GUSSET_C);
}

// Everything the faceted corners remove from the shell: the four perimeter
// bevels (each from a corner along +u: top and bottom along X, the two sides
// with u and v swapped) and the four corner facets. The bevels meet inside
// the facets.
module facet_cuts() {
    facet_at(FACET_CORNERS[0]) {
        facet_bevel_cutter(FACE_W);                          // top edge
        mirror([1, -1, 0]) facet_bevel_cutter(FACE_H);       // left edge
    }
    facet_at(FACET_CORNERS[1]) mirror([1, -1, 0]) facet_bevel_cutter(FACE_H);  // right edge
    facet_at(FACET_CORNERS[2]) facet_bevel_cutter(FACE_W);  // bottom edge
    for (c = FACET_CORNERS) facet_at(c) facet_corner_region(1);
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

// pilink-8hx.7: insert standoffs and their melt-in pockets (standoff_solids(),
// insert_pockets()) are in front_standoffs.scad since pilink-crd.

// pilink-8hx.7: seam lip (common.scad LIP_*). The inner LIP_T of the
// perimeter wall carries on LIP_H past the PCB front surface, its inner face
// flush with the cavity wall (so the board edges keep BOARD_CLEARANCE_X/Y to
// it) and its outer face LIP_CLEARANCE inside the back shell's rabbet.
// Concentric with the outer corners, like the cavity, so it is LIP_T thick
// round them too; the board's square corners clear the cavity's 1mm inner
// corner radius by 0.5mm.
LIP_TOP_Z = FRONT_SHELL_DEPTH + LIP_H; // 10.75 (10.0 before pilink-crd)
assert(LIP_TOP_Z >= Z_PCB_BACK + 0.5, "seam lip must cover the PCB edge over its whole thickness, plus a lead-in");
// pilink-4pk: with FACETED_CORNER_ENABLED the lip is built by shell_solid()
// (outer prism, faceted_outline() inset WALL - LIP_T) and shell_cavity()
// (inner face, inset WALL), so it follows the clip, LIP_T thick along it.
module seam_lip() {
    if (!FACETED_CORNER_ENABLED)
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

/* ===================== PCB retention clips (pilink-1c1) =====================
   User feedback 2026-12-09: with the shell face down the PCB only sits on the
   standoffs inside the lip, so it moves around while the back shell is fitted.
   This revisits the 2026-11-18 "no snap tabs / crush ribs" decision (user
   decision, enclosure/README.md "Shell fasteners and assembly"): two small
   snap clips hold the board down on the standoffs until the screws go in. The
   screws stay the clamp; the clips only have to survive handling, and the
   board comes out again with a deliberate pull (45-degree catch ramps) or by
   spreading the two beams outward.

   Where: one clip in the seam lip of each SIDE wall, centred on the board's
   horizontal centreline (Q 28), facing each other. Side walls because their
   board clearance is the smaller one (BOARD_CLEARANCE_X 0.5, vs 1.0 at the top
   and bottom), so the barb reaches less far, and because nothing else is in
   the lip there: the top wall carries the pigtail notch, the SW101/SW102
   pinholes, the antenna mount and H4 (fused into it and cut back to the panel
   pocket); the bottom wall has H1/H3 close by. The pair is opposed because a
   barb must out-reach the board's lateral play: pushed away from one clip the
   board runs into the other's ramp, which pushes it back to the centre.

   How (the display flex clips' pattern, display_mount.scad: a beam printed as
   a bridge, bending IN the face plane so its strain runs along the printed
   lines; hooks standing up off the plate were rejected there for strain
   across layers, and the PCB edge here is ~6mm from the plate anyway):
     - beam: the seam lip itself over PCB_CLIP_LEN of the wall, PCB_CLIP_BEAM_T
       thick (inner face still flush with the cavity wall, so the board keeps
       its BOARD_CLEARANCE_X), freed from the rim below by a PCB_CLIP_FLOAT slot
       and held only by the lip at its two ends. It bends outward, where there
       is nothing but air until the back shell goes on; afterwards its outer
       face is PCB_CLIP_RIM_CLEAR inside the back shell's rabbet rim.
     - barb, PCB_CLIP_BARB_LEN long at mid-span: a 45-degree catch ramp
       underneath that passes PCB_CLIP_PLAY above the board's back edge at its
       nominal position (so a nominal board does not preload the beams and
       the PCB slab never overlaps the shell), a flat tip PCB_CLIP_REACH in
       from the cavity wall, and a 45-degree lead-in on top that the board's
       edge pushes aside on the way in. Above the lip's top (LIP_TOP_Z) the
       barb keeps PCB_CLIP_TOP_CLEAR off the cavity wall, where the back
       shell's wall comes back to full thickness above its rabbet.
   Print (face down): the beam is a PCB_CLIP_LEN bridge over the slot, the
   ramp a 45-degree overhang, the lead-in and the beam's chamfered top face up.
   No supports. */
PCB_T_TOL = 0.16;             // JLCPCB thickness tolerance of the 1.6mm board (+/-10%)
PCB_CLIP_BEAM_T = 0.8;        // beam thickness across the wall, X (two 0.4mm lines)
PCB_CLIP_FLOAT = 0.7;         // slot between the rim and the beam's underside (the bridge)
PCB_CLIP_BARB_LEN = 4.0;      // barb length along the wall, at mid-span
PCB_CLIP_TIP_FLAT = 0.2;      // flat between ramp and lead-in at the barb tip
PCB_CLIP_TOP_CLEAR = 0.25;    // barb above LIP_TOP_Z: kept this far in from the cavity wall
PCB_CLIP_CHAMFER = 0.4;       // 45-degree chamfer on the beam's top outer edge (lead-in for the back shell's rim)
PCB_CLIP_QC = QTOP - BOARD_H / 2;                        // 28: board centreline, face Q
PCB_CLIP_Q0 = PCB_CLIP_QC - PCB_CLIP_LEN / 2;            // 17
PCB_CLIP_Q1 = PCB_CLIP_QC + PCB_CLIP_LEN / 2;            // 39
PCB_CLIP_Z0 = FRONT_SHELL_DEPTH + PCB_CLIP_FLOAT;        // 8.95: beam underside
PCB_CLIP_Z1 = LIP_TOP_Z;                                 // 10.75: beam top = lip top
PCB_CLIP_REACH = BOARD_CLEARANCE_X + PCB_CLIP_BARB;      // 1.2: barb tip, in from the cavity wall
PCB_CLIP_ZC = Z_PCB_BACK + PCB_CLIP_PLAY;                // 9.9: ramp height over the board's nominal edge
PCB_CLIP_ZR0 = PCB_CLIP_ZC - BOARD_CLEARANCE_X;          // 9.4: ramp foot, on the beam's inner face
PCB_CLIP_ZT0 = PCB_CLIP_ZC + PCB_CLIP_BARB;              // 10.6: tip, bottom
PCB_CLIP_ZT1 = PCB_CLIP_ZT0 + PCB_CLIP_TIP_FLAT;         // 10.8: tip, top
PCB_CLIP_ZPEAK = PCB_CLIP_ZT1 + PCB_CLIP_REACH - PCB_CLIP_TOP_CLEAR; // 11.75: top of the lead-in
// Fixed-fixed beam, load at mid-span: strain = 12 * deflection * thickness / length^2.
// Board centred, it pushes each barb out by PCB_CLIP_BARB on the way in; pushed
// against one beam, that one goes all the way out (PCB_CLIP_REACH).
PCB_CLIP_STRAIN = 12 * PCB_CLIP_BARB * PCB_CLIP_BEAM_T / (PCB_CLIP_LEN * PCB_CLIP_LEN);
PCB_CLIP_STRAIN_WORST = 12 * PCB_CLIP_REACH * PCB_CLIP_BEAM_T / (PCB_CLIP_LEN * PCB_CLIP_LEN);
// Seated: a board at the thickness limit, centred, holds each beam out by this.
PCB_CLIP_REST_DEFL = max(0, PCB_T_TOL - PCB_CLIP_PLAY);  // 0.11
// ... leaving this to the back shell's rabbet rim (LIP_CLEARANCE from the lip's outer face).
PCB_CLIP_RIM_CLEAR = LIP_T + LIP_CLEARANCE - PCB_CLIP_BEAM_T - PCB_CLIP_REST_DEFL; // 0.09
PCB_CLIP_GRIP_MIN = PCB_CLIP_BARB - BOARD_CLEARANCE_X;   // 0.2: barb over the board, board pushed to the far wall
// Plan footprint of a clip (left wall; the right one is its mirror image).
PCB_CLIP_X0 = WALL - LIP_T;
PCB_CLIP_X1 = WALL + PCB_CLIP_REACH;
if (PCB_CLIP_ENABLED) {
    assert(PCB_CLIP_BEAM_T <= LIP_T, "PCB clip beam thicker than the seam lip it is cut from");
    assert(PCB_CLIP_FLOAT >= 0.6, "PCB clip beam too close to the rim (needs a gap to flex over)");
    assert(PCB_CLIP_ZR0 >= PCB_CLIP_Z0 + 0.2, "PCB clip catch ramp starts below the beam");
    assert(PCB_CLIP_ZPEAK >= PCB_CLIP_Z1, "PCB clip lead-in ends below the lip top");
    assert(PCB_CLIP_GRIP_MIN > 0, "PCB clip barb does not out-reach the board's lateral play (PCB_CLIP_BARB <= BOARD_CLEARANCE_X)");
    assert(PCB_CLIP_STRAIN_WORST <= 0.025, str("PCB clip beam strain ", PCB_CLIP_STRAIN_WORST * 100, "% over 2.5%: lengthen PCB_CLIP_LEN or shorten PCB_CLIP_BARB"));
    assert(PCB_CLIP_RIM_CLEAR >= 0.05, str("PCB clip beam ", PCB_CLIP_RIM_CLEAR, " from the back shell's rabbet rim with a thick board: raise PCB_CLIP_PLAY"));
    assert(PCB_CLIP_TOP_CLEAR - PCB_CLIP_REST_DEFL >= 0.1, "PCB clip barb too close to the back shell's wall above the rabbet");
    assert(PCB_CLIP_Q0 >= WALL + FACET_CLIP + 5 && PCB_CLIP_Q1 <= FACE_H - WALL - FACET_CLIP - 5, "PCB clip runs into a cavity corner");
    // >= 1mm of air to every standoff, both walls.
    for (i = [0 : len(STANDOFF_POSITIONS) - 1]) {
        p = STANDOFF_POSITIONS[i];
        assert(min(range_dist(p, PCB_CLIP_X0, PCB_CLIP_X1, PCB_CLIP_Q0, PCB_CLIP_Q1),
                   range_dist(p, FACE_W - PCB_CLIP_X1, FACE_W - PCB_CLIP_X0, PCB_CLIP_Q0, PCB_CLIP_Q1)) >= standoff_od(p) / 2 + 1.0,
               str("PCB clip within 1mm of the H", i + 1, " standoff"));
    }
    echo(str("[pilink-1c1] PCB clips x2 (side walls, Q ", PCB_CLIP_Q0, "..", PCB_CLIP_Q1, "): beam ", PCB_CLIP_BEAM_T, " x Z ",
             PCB_CLIP_Z0, "..", PCB_CLIP_Z1, ", barb tip ", PCB_CLIP_REACH, " in from the wall (", PCB_CLIP_BARB,
             " over the board, ", PCB_CLIP_GRIP_MIN, " with it pushed across), ramp ", PCB_CLIP_PLAY, " above the PCB back (Z ",
             Z_PCB_BACK, "), barb top Z ", PCB_CLIP_ZPEAK, "; strain ", PCB_CLIP_STRAIN * 100, "% (worst ",
             PCB_CLIP_STRAIN_WORST * 100, "%), thick-board deflection ", PCB_CLIP_REST_DEFL, ", ", PCB_CLIP_RIM_CLEAR,
             " to the back rabbet rim"));
} else {
    echo("[pilink-1c1] PCB retention clips OFF");
}

// Applies its children (built at the left wall) to both side walls.
module pcb_clip_both_walls() {
    children();
    translate([FACE_W, 0, 0]) mirror([1, 0, 0]) children();
}

// Prism along Q from q0 to q1 with cross-section pts = [[X, Z], ...].
module pcb_clip_prism(q0, q1, pts) {
    translate([0, q1, 0]) rotate([90, 0, 0]) linear_extrude(height = q1 - q0) polygon(pts);
}

// Cut from the shell: the slot under the beam, the strip of lip outside it,
// and the chamfer on its top outer edge.
module pcb_clip_cuts() {
    pcb_clip_both_walls() {
        xo = WALL - PCB_CLIP_BEAM_T;   // beam outer face
        translate([PCB_CLIP_X0 - 0.01, PCB_CLIP_Q0, FRONT_SHELL_DEPTH])
            cube([LIP_T + 0.02, PCB_CLIP_LEN, PCB_CLIP_FLOAT]);
        translate([PCB_CLIP_X0 - 0.01, PCB_CLIP_Q0, FRONT_SHELL_DEPTH])
            cube([xo - PCB_CLIP_X0 + 0.01, PCB_CLIP_LEN, LIP_H + 0.01]);
        pcb_clip_prism(PCB_CLIP_Q0, PCB_CLIP_Q1,
                       [[xo - 0.01, PCB_CLIP_Z1 - PCB_CLIP_CHAMFER - 0.01], [xo - 0.01, PCB_CLIP_Z1 + 0.01],
                        [xo + PCB_CLIP_CHAMFER + 0.01, PCB_CLIP_Z1 + 0.01]]);
    }
}

// The barbs, added after the shell's cutouts. Each overlaps its beam by 0.1.
module pcb_clip_barbs() {
    pcb_clip_both_walls()
        pcb_clip_prism(PCB_CLIP_QC - PCB_CLIP_BARB_LEN / 2, PCB_CLIP_QC + PCB_CLIP_BARB_LEN / 2,
                       [ for (p = [[-0.1, PCB_CLIP_ZR0], [0, PCB_CLIP_ZR0], [PCB_CLIP_REACH, PCB_CLIP_ZT0],
                                   [PCB_CLIP_REACH, PCB_CLIP_ZT1], [PCB_CLIP_TOP_CLEAR, PCB_CLIP_ZPEAK],
                                   [PCB_CLIP_TOP_CLEAR, PCB_CLIP_Z1], [-0.1, PCB_CLIP_Z1]]) [WALL + p[0], p[1]] ]);
}

// beams = false leaves out the two flex clip beams (check_fit.py's insertion
// path test treats them separately: they are meant to deflect).
module front_shell(beams = true) {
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
        if (FACETED_CORNER_ENABLED)
            facet_cuts();                // pilink-4pk: perimeter bevel + corner facets
        if (PCB_CLIP_ENABLED)
            pcb_clip_cuts();             // pilink-1c1: free the two side-wall lip beams
    }
    if (PCB_CLIP_ENABLED)
        pcb_clip_barbs();                // pilink-1c1: PCB retention barbs
    if (beams)
        display_clip_beams();            // pilink-crd: flex clips (barbs reach into the panel by CLIP_PRELOAD)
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
      held by a fixed lip + two printed flex clips (display_mount.scad),
      panel and window 0.85mm below the face centre so H4's standoff can
      stop at the pocket outline with its insert whole (insert hole 3.1), FRONT_CAVITY 6.25. Needs
      a printed fit check: display_fit_test.scad first (pocket, window, clip
      grip, swing-in under the lip, the H4 corner with an insert set), then
      the shell (ribbon fold).
   9. pilink-4pk: first corner/edge styling item -- all four corners are
      faceted (clips, perimeter bevel, corner facets + gussets, see "Faceted
      corners"), FACETED_CORNER_ENABLED = false reverts it. Needs a
      printed check that the 45.6-degree facet and 50-degree bevel really
      print face-down without support on the user's printer, and a look.
  10. pilink-1c1: PCB retention clips (two side-wall lip beams with barbs,
      see "PCB retention clips"); PCB_CLIP_ENABLED = false reverts to the
      plain lip. Needs a printed check: the 22mm beam bridges, press-in and
      pull-out force, and whether they hold the board while the back shell
      goes on.
*/
