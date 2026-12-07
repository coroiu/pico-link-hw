// =================================================================
// Pico Link -- A/B/X/Y button plunger/cap
// Bead: pilink-8hx.3 (button-plunger portion only -- see "Scope" below)
//
// NOT RENDERED, NOT DIMENSION-CHECKED. OpenSCAD is not installed in
// the environment this file was authored in (see enclosure/README.md
// / AGENTS.md's "quality gates" section) -- no fit check has been
// run. Every dimension below is cited to a source doc or to
// enclosure/front_shell.scad's own already-merged constants; anything
// with no real source is explicitly marked as this file's own
// assumption. A human with OpenSCAD still needs to open this (ideally
// test-fit against a real front_shell.scad print and a real PTS645
// part) -- that's pilink-8hx.5/.6, not done here.
//
// SCOPE: this file designs the plunger/cap that sits IN the four
// Ø8.4mm button bores enclosure/front_shell.scad (pilink-8hx.2,
// merged) already cuts for A/B/X/Y -- not the bores themselves, which
// are out of scope here (front_shell.scad is an already-merged
// enclosure file; this bead only adds the part that occupies its
// holes). The encoder's own knob/shaft treatment, also named in this
// bead's acceptance criteria, is NOT covered by this file -- see the
// "Encoder knob" note at the bottom of this comment block.
//
// ============================== Why this geometry ==============================
//
// Real switch: SW305-SW308 are C&K PTS645SK50SMTR92LFS (LCSC
// C221872), confirmed from hardware/BOM.md's BOM table (grep
// "SW305" there). This is a 6x6mm SMD tactile switch, "PTS645"
// family. Per C&K's own PTS645 ordering key (decoded against this
// exact part number in
// .research/findings/2026-11-15-encoder-ec11e18244au-specs.md's
// "Lower-force PTS645 mitigation options" section): the force letter
// is "K" (2.6N actuation force), and the trailing digits "50" encode
// the part's overall height above the PCB mounting surface -- 5.0mm,
// "matching the current footprint/courtyard exactly". That 5.0mm
// figure is this file's SWITCH_HEIGHT_ABOVE_PCB below.
//
// Switch travel: NOT independently confirmed against this exact LCSC
// SKU's own dimensioned drawing in this repo's research -- no finding
// here measures PTS645SK50SMTR92LFS's travel specifically. Using the
// well-documented generic figure for the whole PTS645 "5x" sub-family
// (C&K's own PTS645 series datasheet, ckswitches.com, states 0.25mm
// nominal travel across its standard-travel variants): SWITCH_TRAVEL
// = 0.25mm below is therefore flagged as THIS FILE'S ASSUMPTION, not
// an independently re-verified figure, per this bead's own
// instructions.
//
// Depth budget: enclosure/front_shell.scad's own FACE_T (2.0mm plate
// thickness) and FRONT_SHELL_DEPTH (7.5mm outer-face-to-PCB depth) are
// restated below with the same values and the same citation (the
// upright-desk-clock ADR / product-layout-proposal 6c). Combined with
// the switch height above, this reproduces a number the proposal
// *already* explains deliberately: section 6c's body-thickness
// breakdown is "face 2.0, 5.5mm to the PCB (5.0mm switches, 3.3mm
// panel stack, J501 about 2mm)" -- i.e. the 5.5mm inner-face-to-PCB
// gap was *sized* against the switches' own 5.0mm height, leaving
// exactly 0.5mm of spare depth at the button locations. That 0.5mm
// (INNER_FACE_TO_ACTUATOR_GAP below) is this file's real, tight,
// *intentional* design budget for the whole retention-shoulder +
// stem + working-clearance stack -- not a bug, but still worth
// flagging loudly: 0.5mm split three ways leaves sub-millimetre
// features that are genuinely tight for FDM. See "OPEN ITEMS" at the
// bottom.
//
// Retention: a flange/shoulder (now a ring, with a relief pocket over
// the actuator -- see FLANGE_DIA/RELIEF_DIA below) wider than the
// Ø8.4mm bore, sitting on the inner-face side, physically cannot pass
// out through the bore. It only stops OUTWARD travel (the switch's
// own spring pushing the cap out the front). INWARD travel is stopped
// by the switch itself; before the back shell/PCB is fitted nothing
// stops the cap falling back into the cavity. The cap must be dropped into the shell cavity from behind
// (inside) before the two shells are joined, since the flange is wider
// than the bore it sits behind -- an assembly-order note, not modeled
// here.
//
// Encoder knob: this bead's own acceptance criteria also names the
// EC11E18244AU encoder's knob/shaft treatment ("confirmed against the
// actual encoder part's datasheet, not assumed"). That is a
// genuinely separate design problem (a knob press-fit or screwed onto
// a 6mm D-shaft, not a plunger through a bore) and is NOT designed in
// this file -- out of the task scope this file was written against.
// Filed as a follow-up bead (discovered-from pilink-8hx.3) rather than
// silently left undone; see that bead for the open AC gap this
// creates against pilink-8hx.3 as a whole.
//
// pilink-9ly (2026-12-07): the cap used to sit exactly flush with the
// outer face at rest. After a physical test print the user found the caps
// did not stick out enough for a good press and asked for about 0.5mm
// above the face (CAP_PROTRUSION below). Only the head got longer, on its
// outer end. The flange still sits on the plate's inner face (Z = FACE_T)
// and the stem still starts there, so STEM_LEN, WORKING_CLEARANCE and the
// stem tip's depth below the face (ACTUATOR_Z - WORKING_CLEARANCE) are the
// same as before: the switch is neither preloaded nor short of travel.
//
// pilink-ctx (2026-12-07): second round of tuning after a print/press test
// of the pilink-9ly caps. Three changes, each documented at its constant:
//   - CAP_PROTRUSION 0.5 -> 1.0mm (user asked for more after living with
//     0.5). Same pattern as pilink-9ly: only the head's outer end grows.
//   - CAP_DIA 8.0 -> 8.1mm, so CAP_CLEARANCE_PER_SIDE 0.2 -> 0.15mm. The
//     caps rattled radially in the bore. Done on the cap side only; the
//     bore (front_shell.scad's BUTTON_BORE_DIA, 8.4mm) is unchanged.
//   - WORKING_CLEARANCE 0.1 -> 0.05mm, less dead travel before the stem
//     meets the actuator. Still nonzero on purpose; see its comment.
// =================================================================

/* [Cap] */
// How far the cap's outer face stands above the front plate's outer face at rest, mm. 1.0 (pilink-ctx, 2026-12-07; was 0.5 from pilink-9ly, and flush (0) before that): the user's request after living with 0.5 on a test print. Not derived from anything else. At full press the cap still stands CAP_PROTRUSION - SWITCH_TRAVEL - WORKING_CLEARANCE proud (0.7 at 1.0).
CAP_PROTRUSION = 1.0; // [0:0.1:1.5]

/* [Hidden] */
$fn = 48;

/* ====================== Shell geometry (restated, cited) ======================
   Values copied from enclosure/front_shell.scad (pilink-8hx.2, merged)
   rather than `include`d, to keep this file's own units self-
   contained and independently readable -- re-derive/cross-check
   against that file's own constants if either ever changes. */

// Face-plate thickness. Source: front_shell.scad's FACE_T (== WALL,
// 2.0mm), itself from docs/plans/2026-11-15-product-layout-proposal.md
// section 6c, "Body thickness": "face 2.0 ...".
FACE_T = 2.0;

// Outer-face-to-PCB depth. Source: front_shell.scad's
// FRONT_SHELL_DEPTH (== FACE_T + GAP_FACE_TO_PCB = 2.0 + 6.25 = 8.25mm,
// common.scad Z_PCB_FRONT). Was 2.0 + 5.5 = 7.5mm from proposal 6c until
// pilink-crd deepened the front cavity 0.75mm for the display panel's
// measured 2.3mm thickness and its folded ribbon; check_fit.py checks the
// stem against the switch actuators, so a stale value here shows up there.
FRONT_SHELL_DEPTH = 8.25;

// Button bore diameter actually cut in front_shell.scad
// (BUTTON_BORE_DIA = BUTTON_CAP_DIA + BUTTON_BORE_CLEARANCE = 8.0 +
// 0.4 = 8.4mm). Restated here, not re-derived -- this file's cap must
// fit the bore front_shell.scad already committed to.
BORE_DIA = 8.4;

/* ============================ Switch (SW305-308) ============================
   C&K PTS645SK50SMTR92LFS, LCSC C221872. Source: hardware/BOM.md's
   BOM table row for SW305-SW308, and
   .research/findings/2026-11-15-encoder-ec11e18244au-specs.md's
   decode of this exact part's ordering-key suffix. */

// Overall switch height above the PCB mounting surface, at rest
// (actuator top). Source: the "50" suffix in PTS645SK50SMTR92LFS, per
// the research finding above -- "the digits after the force letter
// (50) are the 5.0mm actuator height, matching the current
// footprint/courtyard exactly".
SWITCH_HEIGHT_ABOVE_PCB = 5.0;

// Switch travel (how far the actuator depresses before bottoming out).
// ASSUMPTION, not confirmed against this exact SKU's own datasheet in
// this repo -- using C&K's generic published PTS645-series figure
// (ckswitches.com PTS645 datasheet, standard-travel variants: 0.25mm
// nominal). Flagged per this bead's own instructions; informational
// only below (used for the optional "pressed" preview, not consumed by
// the resting-position geometry).
SWITCH_TRAVEL = 0.25; // mm, ASSUMED generic PTS645 figure, not SKU-specific

// Actuator's own round contact-button diameter. NOT confirmed from any
// dimensioned PTS645SK50SMTR92LFS drawing read for this bead --
// ASSUMED conservatively small (most 6x6mm PTS645-family actuator caps
// are roughly 3.1-4.3mm across) so this file's narrow stem (below)
// reliably lands within the real button's area regardless of the
// exact figure.
SWITCH_ACTUATOR_DIA_ASSUMED = 3.5; // mm, ASSUMED

/* ========================== Depth budget (derived) ========================== */

// Distance from the outer face to the actuator's resting top surface.
ACTUATOR_Z = FRONT_SHELL_DEPTH - SWITCH_HEIGHT_ABOVE_PCB; // 8.25 - 5.0 = 3.25mm

// Spare depth between the plate's inner face and the actuator's
// resting top -- this is the ENTIRE budget available for this file's
// retention flange + stem + working clearance. Matches proposal 6c's
// own "5.5mm to PCB (5.0mm switches...)" breakdown (5.5 - 5.0 = 0.5mm
// spare) almost exactly -- not a coincidence, the enclosure's own
// depth stack-up was sized against this switch height. pilink-crd: 1.25mm
// since the front cavity is 6.25 (6.25 - 5.0); the stem below grows to match.
INNER_FACE_TO_ACTUATOR_GAP = ACTUATOR_Z - FACE_T; // 3.25 - 2.0 = 1.25mm

/* ============================== Plunger geometry ============================== */

// Per-side clearance to the bore. pilink-ctx: 0.15mm (was 0.2mm). The
// bead pilink-8hx.3 suggested 0.15-0.2mm/side as the FDM clearance range;
// 0.2 sat at its loose end and the caps rattled radially on the print/press
// test. That got easier to notice once the cap stood proud of the face
// (pilink-9ly): any tilt inside the bore shows up as wobble at the exposed
// tip, and the bore guides the head over only FACE_T - BORE_CHAMFER = 1.6mm
// of straight wall (front_shell.scad's 0.4mm entry chamfer takes the rest).
// 0.15 is the tight end of that same range, not below it, so the cap should
// still slide freely. Not checked against a real print yet: if the next
// print binds, 0.175 is the obvious step back.
CAP_CLEARANCE_PER_SIDE = 0.15; // mm, own choice within the cited range

// Cap diameter, derived from the bore so the clearance above is what
// actually prints. pilink-ctx: 8.1mm (= 8.4 - 2*0.15; was 8.0, which
// matched front_shell.scad's BUTTON_CAP_DIA, the figure that file built
// BORE_DIA around). The tightening is done here on the cap, not by
// shrinking the bore: front_shell.scad is out of this bead's scope and its
// BUTTON_BORE_DIA stays 8.4mm. Its BUTTON_CAP_DIA (8.0) is now only the
// nominal it derives the bore from, no longer this part's real diameter.
CAP_DIA = BORE_DIA - 2 * CAP_CLEARANCE_PER_SIDE; // 8.4 - 0.3 = 8.1mm
assert(CAP_CLEARANCE_PER_SIDE > 0,
    "CAP_CLEARANCE_PER_SIDE <= 0 -- the cap would not fit the bore");

// Head (shaft) length: fills the ENTIRE bore depth (FACE_T, 2.0mm) for
// a long, non-wobbly guided fit -- own choice, not independently sourced
// beyond matching FACE_T -- plus CAP_PROTRUSION (1.0mm since pilink-ctx,
// 0.5mm in pilink-9ly; user requests after test prints) standing above the
// outer face at rest. Was FACE_T alone (flush cap). The head spans
// Z = -CAP_PROTRUSION .. FACE_T, so its inner end, where the flange and
// stem start, is still the plate's inner face.
CAP_HEAD_LEN = FACE_T + CAP_PROTRUSION; // 2.0 + 1.0 = 3.0mm

// Z of the head's inner end (= flange seat = stem root): the plate's inner
// face, whatever CAP_PROTRUSION is.
CAP_HEAD_INNER_Z = CAP_HEAD_LEN - CAP_PROTRUSION; // = FACE_T = 2.0mm
assert(abs(CAP_HEAD_INNER_Z - FACE_T) < 1e-9,
    "the head's inner end must sit on the plate's inner face (Z = FACE_T), or the flange no longer seats there");
assert(CAP_PROTRUSION >= 0,
    "CAP_PROTRUSION < 0 would sink the cap below the outer face at rest");

// Small cosmetic bevel on the cap's outer (visible) edge only -- own
// styling choice, not sourced, same spirit as front_shell.scad's
// CORNER_RADIUS ("own styling choice ... easy to retune in a later
// styling pass"). Purely a surface chamfer on material that stays
// above the bore -- does not change the fit inside the bore itself.
CAP_CHAMFER = 0.3;

// Retention flange/shoulder: wider than the bore so it cannot pass
// out through it -- the "simple retention feature" this bead's
// description asks for. It only stops OUTWARD travel; inward travel is
// stopped by the switch.
//
// REVIEW FIX (PR #56, NOT APPROVED round 1): the original FLANGE_DIA
// (11.0mm) was too wide on two independent counts, both checked
// against front_shell.scad's (pilink-8hx.2, merged) own geometry:
//   - front_shell.scad's panel_ledge() (front_shell.scad:476-483) is
//     a rectangle PANEL_W + 2*LEDGE_W wide (59 + 2*2 = 63mm) centred
//     on PANEL_CX (board x 57.5 at that review; 63.62 since pilink-4qc);
//     its right edge then sat at board x = 57.5 + 59/2 + 2.0 = 89.0mm.
//     The X button (BTN_X, board (94,25) at that review; (100.25,25) now)
//     was only 94 - 89 = 5.0mm from that edge -- so the flange radius at
//     that button must stay under 5.0mm. The old Ø11 flange (radius
//     5.5mm) intruded ~0.5mm into the ledge there -- the X cap
//     physically couldn't seat.
//   - the diamond's own button pitch is 8mm in both board X and Y
//     (front_shell.scad BTN_Y/BTN_X/BTN_B/BTN_A), so the diagonal
//     pitch between adjacent buttons (e.g. X to Y, X to A) is
//     hypot(8,8) = 11.3137mm. With Ø11 flanges that left only 0.31mm
//     nominal gap between adjacent flanges -- less than the caps'
//     own BORE_DIA-CAP_DIA = 0.4mm of bore play, so adjacent flanges
//     could touch/bind if both caps shifted toward each other.
// ROUND 3 FIX: FLANGE_DIA = BORE_DIA + 0.6mm (Ø9.0mm, radius 4.5mm;
// 0.3mm radial overlap past the bore edge each side, still a positive
// stop under the ~2.6N switch load). Ledge clearance at the X button
// (5.0mm edge distance): 0.5mm nominal; 0.3mm worst case once the
// cap's 0.2mm radial bore play is included (cap shifted toward the
// ledge). pilink-6lz re-check after the pilink-4qc re-placement: panel
// centre board x 63.62, ledge right edge 63.62 + 31.5 = 95.12, X button at
// board x 100.25 -> 5.13mm edge distance, so 0.63mm nominal / 0.43mm worst
// case (was 0.5 / 0.3); the diamond pitch is unchanged. Board-space and
// face-space distances are the same (board_to_x is a pure offset,
// common.scad). Diagonal gap to the next flange: 11.31 - 9.0 = ~2.3mm
// nominal, ~1.9mm worst case with both caps shifted toward each other
// (0.2mm each) -- far above zero. Retention holds: Ø9.0 > Ø8.4 bore.
// pilink-crd: panel_ledge() is gone (the panel moved 4.74mm toward the knob
// and is held by display_mount.scad's retainers); the nearest display part
// to the X button is now the button-side lip wall, outer face at face X
// 93.08, 9.67mm from the X button's centre: 5.2mm clear of the flange.
// pilink-ctx: radial bore play is 0.15mm now (was 0.2), so the worst cases
// above only get better: diagonal flange-to-flange 11.31 - 9.0 - 2*0.15 =
// ~2.0mm. FLANGE_DIA is still derived from BORE_DIA, not CAP_DIA, so the
// fatter cap does not change it or the 0.3mm radial overlap that retains it.
FLANGE_DIA = BORE_DIA + 0.6; // 9.0mm, radius 4.5mm

// Thickness: a real structural ring now (not the old fragile 0.2mm
// single-layer disc cantilevered off the stem -- also a review
// finding). Picked from the 1.0-1.4mm range the review suggested,
// sized against the RELIEF_DIA pocket below rather than the tight
// on-axis INNER_FACE_TO_ACTUATOR_GAP budget.
FLANGE_T = 1.2; // mm

// Relief pocket: REVIEW FIX for the "Important" finding that the
// original design applied the full on-axis INNER_FACE_TO_ACTUATOR_GAP
// (0.5mm) budget to the flange EVERYWHERE, when that worst case only
// actually applies directly over the switch's actuator. Off-axis
// (beside the actuator, over the switch's own housing) there's more
// real clearance: the switch housing sits SWITCH_BODY_OFFAXIS_RELIEF
// lower than the actuator's own resting top there, per the review.
// That figure is NOT independently confirmed against this exact SKU's
// own dimensioned drawing in this repo's research (same tier of
// assumption as SWITCH_TRAVEL/SWITCH_ACTUATOR_DIA_ASSUMED above, and
// not tightened further here per the review's own note not to rely on
// anything tighter than what's already flagged) -- it is used as-is,
// giving an off-axis budget of INNER_FACE_TO_ACTUATOR_GAP +
// SWITCH_BODY_OFFAXIS_RELIEF = 0.5 + 1.5 = 2.0mm for the flange RING
// (the part of the flange outside this pocket), with FLANGE_T (1.2mm)
// using well under that (0.8mm to spare).
//
// The pocket itself is a through-void in the flange's centre,
// concentric with the stem, so the stem can pass through the flange's
// thickness unobstructed and keep going to reach the actuator (see
// STEM_LEN below) without the flange's own material bottoming out on
// the actuator first. Diameter kept bigger than both STEM_DIA (3.0mm)
// and SWITCH_ACTUATOR_DIA_ASSUMED (3.5mm), with margin, so neither the
// stem nor the actuator can catch on the ring's inner edge.
SWITCH_BODY_OFFAXIS_RELIEF = 1.5; // mm, per PR #56 code review finding, ASSUMED (not re-confirmed against a dimensioned drawing)
RELIEF_DIA = 4.5; // mm, > STEM_DIA and > SWITCH_ACTUATOR_DIA_ASSUMED

assert(FLANGE_T <= INNER_FACE_TO_ACTUATOR_GAP + SWITCH_BODY_OFFAXIS_RELIEF,
    "FLANGE_T exceeds the off-axis clearance budget -- the flange ring would bottom out on the switch housing beside the actuator");

// Working clearance: the stem is deliberately built a touch SHORT of
// the actuator's exact resting height, so ordinary print tolerance
// (over-extrusion, first-layer squish) is more likely to leave a tiny
// DEAD-TRAVEL gap than to PRELOAD the switch (i.e. hold it
// permanently, marginally pressed) -- preload is the worse failure
// mode for a tact switch. Own choice, not sourced.
//
// pilink-ctx: 0.05mm (was 0.1mm). The user wanted the caps to sit snugger
// on the actuator: less dead travel before the press starts. Half of the
// old value is this file's own judgement call, not a sourced figure, and it
// has NOT been checked against a measured print. Why it should still not
// preload the switch:
//   - The print/press test of the 0.1mm version showed dead travel the user
//     could feel, not preload. So the real printed + assembled stack (stem
//     length, plate thickness, PCB seating, switch height) ended up at or
//     beyond the nominal gap, not short of it. Taking back half the gap
//     keeps leaning the same way. This is an inference from feel, not a
//     measurement of the actual gap.
//   - With 1.0mm protrusion the printed part is CAP_HEAD_LEN + STEM_LEN =
//     3.0 + 1.2 = 4.2mm tall and the stem 1.2mm long, both whole multiples
//     of 0.1 and 0.2mm layers. The slicer should not round the stem tip to
//     the next layer up, which at an odd height can add up to a layer of
//     length (more than this whole margin).
//   - It stays above zero, enforced by the assert below.
// The risk, said plainly: 0.05mm is smaller than ordinary FDM Z error
// (about +/-0.1mm) and smaller than the switch's own height tolerance (not
// known for this SKU). A print that over-extrudes the stem or a switch at
// the tall end of its tolerance could preload it. Preload this small on
// 0.25mm of travel (SWITCH_TRAVEL, itself assumed) would most likely be
// felt as a stiffer, shorter press rather than a switch held on, but check
// on the next print: every button must click and release on its own. If one
// sticks or feels stiff, go back to 0.1.
WORKING_CLEARANCE = 0.05; // mm, own judgement, not verified on a print
assert(WORKING_CLEARANCE > 0,
    "WORKING_CLEARANCE must stay > 0 -- at 0 or below, print tolerance preloads the switch");

// Stem: the narrow part that actually reaches the actuator. Diameter
// kept at/under SWITCH_ACTUATOR_DIA_ASSUMED so it lands within the
// real button's own contact area regardless of the surrounding
// housing's exact height (unconfirmed from a dimensioned drawing --
// see the switch section above), and under RELIEF_DIA so it clears
// the flange ring's inner edge as it passes through the pocket.
//
// REVIEW FIX: length is now the full on-axis budget minus only the
// working clearance -- NOT minus FLANGE_T any more. The flange's own
// thickness no longer sits stacked on the stem's on-axis path (it's
// a ring in the relief pocket's off-axis annulus instead, see
// RELIEF_DIA above), so it no longer eats into this length.
//
// pilink-9ly: CAP_PROTRUSION does not change this length. The stem is
// measured from the plate's inner face (CAP_HEAD_INNER_Z), not from the
// cap's outer face; the extra 0.5mm went onto the head's outer end. The
// part is 0.5mm longer overall (cap face to stem tip: CAP_HEAD_LEN +
// STEM_LEN = 2.5 + 1.15 = 3.65mm, was 3.15mm), which is exactly the
// protrusion, so the stem tip lands at the same depth as before.
// pilink-ctx: the protrusion's further 0.5mm again goes onto the head only.
// STEM_LEN does change, by +0.05mm, but only because WORKING_CLEARANCE
// shrank: 1.25 - 0.05 = 1.2mm. Cap face to stem tip is now 3.0 + 1.2 =
// 4.2mm, and the stem tip sits at Z = 3.2, 0.05mm short of the actuator.
// FLANGE_T is also 1.2, so the ring and the stem tip now end level; the
// ring is off-axis over the switch housing, 1.5mm lower (assumed), so that
// is fine (assert on FLANGE_T above).
STEM_DIA = 3.0; // mm, own choice, < SWITCH_ACTUATOR_DIA_ASSUMED (3.5mm) and < RELIEF_DIA (4.5mm)
STEM_LEN = INNER_FACE_TO_ACTUATOR_GAP - WORKING_CLEARANCE;
// = 1.25 - 0.05 = 1.2mm since pilink-ctx; 1.25 - 0.1 = 1.15mm from
// pilink-crd to pilink-ctx (was 0.5 - 0.1 = 0.4mm before pilink-crd,
// sub-millimetre and the highest-risk dimension in this file for a real
// FDM print; the deeper front cavity removes most of that risk).
// See OPEN ITEMS below for what pilink-8hx.5/.6 needs to verify.

assert(STEM_LEN > 0,
    "STEM_LEN went non-positive -- WORKING_CLEARANCE exceeds the on-axis depth budget (INNER_FACE_TO_ACTUATOR_GAP), re-check the constants above");

// Stem tip at rest, measured from the outer face: must stay exactly
// WORKING_CLEARANCE short of the actuator, independent of CAP_PROTRUSION.
STEM_TIP_Z = CAP_HEAD_INNER_Z + STEM_LEN; // 2.0 + 1.2 = 3.2mm
assert(abs(STEM_TIP_Z - (ACTUATOR_Z - WORKING_CLEARANCE)) < 1e-9,
    "stem tip no longer stops WORKING_CLEARANCE short of the actuator -- the cap would preload the switch or lose travel");

/* ============== Optional preview: cap depressed by SWITCH_TRAVEL ==============
   Purely informational -- shifts the whole plunger back by
   SWITCH_TRAVEL + WORKING_CLEARANCE to show where the cap face ends up
   at full press: CAP_PROTRUSION - 0.3 = 0.7mm still proud of the outer
   face since pilink-ctx (0.15mm in pilink-9ly; it used to recess 0.35mm
   below it, when the cap was flush at rest). Not used for the resting-position
   geometry above; does not change CAP/FLANGE/STEM sizing. */
PREVIEW_PRESSED = false;
preview_offset = PREVIEW_PRESSED ? (SWITCH_TRAVEL + WORKING_CLEARANCE) : 0;

/* ================================ Geometry ================================ */

// One A/B/X/Y plunger, modeled with Z=0 at the outer (visible) face
// and Z increasing INTO the enclosure, matching front_shell.scad's own
// convention. The resting position (PREVIEW_PRESSED = false) has the
// cap's outer face CAP_PROTRUSION above the outer face, at Z =
// -CAP_PROTRUSION (pilink-9ly; was flush at Z=0). check_fit.py and the
// preview place this module in that face frame; the print plate below
// lifts it back onto Z=0.
module button_plunger() {
    translate([0, 0, preview_offset - CAP_PROTRUSION]) {
        // Head: fills the bore and stands CAP_PROTRUSION proud (local Z
        // 0 .. CAP_HEAD_LEN, i.e. face-frame Z -CAP_PROTRUSION .. FACE_T),
        // small cosmetic chamfer on the visible top edge only.
        translate([0, 0, CAP_CHAMFER])
            cylinder(h = CAP_HEAD_LEN - CAP_CHAMFER, d = CAP_DIA);
        cylinder(h = CAP_CHAMFER, d1 = CAP_DIA - 2 * CAP_CHAMFER, d2 = CAP_DIA);

        // Retention flange: right behind the head, wider than the
        // bore -- cannot pass out through it (outward travel only). Now a
        // RING, not a solid disc: the relief pocket (RELIEF_DIA) is
        // removed from its centre so the stem can pass straight
        // through it to reach the actuator, and so the ring's own
        // thickness only has to clear the switch housing OFF-axis
        // (see RELIEF_DIA/SWITCH_BODY_OFFAXIS_RELIEF above), not the
        // tight on-axis actuator gap.
        translate([0, 0, CAP_HEAD_LEN])
            difference() {
                cylinder(h = FLANGE_T, d = FLANGE_DIA);
                translate([0, 0, -0.5])
                    cylinder(h = FLANGE_T + 1, d = RELIEF_DIA);
            }

        // Stem: narrow, reaches toward the actuator, starting right
        // after the head and passing through the flange's own relief
        // pocket (same start Z as the flange -- they occupy different
        // radii, not different Z ranges, so neither needs to wait for
        // the other to end). Its free (far) end sits WORKING_CLEARANCE
        // short of the actuator's real resting height (ACTUATOR_Z) --
        // see WORKING_CLEARANCE above.
        translate([0, 0, CAP_HEAD_LEN])
            cylinder(h = STEM_LEN, d = STEM_DIA);
    }
}

// Four identical plungers laid out on a flat print plate for
// convenience (A/B/X/Y all share this same geometry -- only their
// bore position on the real board differs, which is front_shell.scad's
// concern, not this part's). Spacing is an arbitrary, generous pitch
// for slicer clearance between prints, not a reference to the
// diamond's real board-space geometry.
PRINT_PITCH = 16; // mm, own choice, print-plate spacing only
module button_plungers_x4() {
    // + CAP_PROTRUSION: cap face back on the bed (Z=0), pilink-9ly.
    for (ix = [0, 1]) for (iy = [0, 1])
        translate([ix * PRINT_PITCH, iy * PRINT_PITCH, CAP_PROTRUSION])
            button_plunger();
}

button_plungers_x4();

/* ================================ Open items ================================
   1. No OpenSCAD render/fit check was possible -- not installed in
      this environment. Needs a human with OpenSCAD AND, ideally, a
      real printed sample test-fitted against a real
      PTS645SK50SMTR92LFS part and a real front_shell.scad print
      (pilink-8hx.5/.6).
   2. (pilink-crd: STEM_LEN is 1.15mm now that the front cavity is
      6.25mm; the history below is about the old 0.4mm stem.)
      STEM_LEN (0.4mm) is now only a short boss inside a deeper
      ring (the 1.2mm flange ring surrounds the relief pocket). FLAG
      FOR THE TEST PRINT: check whether the stem is needed at all, or
      whether the cap/ring can press the actuator directly. STEM_LEN
      is sub-millimetre, drawing on the
      intentionally tight 0.5mm on-axis depth budget
      (INNER_FACE_TO_ACTUATOR_GAP) that the enclosure's own 5.5mm
      face-to-PCB gap was sized against (5.5mm gap - 5.0mm switch
      height = 0.5mm spare, per proposal 6c). REVIEW FIX (round 2):
      the flange itself no longer shares that same on-axis budget --
      it's now a thicker (1.2mm) ring sitting in a relief pocket
      (RELIEF_DIA) that only has to clear the switch housing OFF-axis
      (a 2.0mm budget, per SWITCH_BODY_OFFAXIS_RELIEF), not stacked on
      top of the stem's own on-axis path. STEM_LEN is still the
      single highest-risk dimension in this file for real FDM
      printing -- more so than the general "not rendered" caveat. If
      a real print shows the stem too fragile/short to reliably
      engage, the two documented mitigations are: (a) trim
      WORKING_CLEARANCE within the same 0.5mm (the only other term in
      STEM_LEN's formula now), which this file's named constants make
      a one-line change; or (b) revisit GAP_FACE_TO_PCB in
      front_shell.scad itself for more depth at the button locations
      specifically -- out of this file's scope (front_shell.scad is a
      separate, already-merged file), filed as a question for a
      human/follow-up bead rather than silently reworked here.
      SWITCH_BODY_OFFAXIS_RELIEF (1.5mm) itself is also unverified
      against a dimensioned drawing (see its own comment) -- the
      relief-pocket fix depends on that figure being roughly right.
   3. SWITCH_TRAVEL (0.25mm) is a generic PTS645-family figure, not
      independently confirmed against PTS645SK50SMTR92LFS's own
      dimensioned drawing in this repo's research -- flagged per the
      task brief's own instruction. Informational only; does not drive
      the resting-position geometry.
   4. SWITCH_ACTUATOR_DIA_ASSUMED (3.5mm) and the derived STEM_DIA
      (3.0mm) are this file's own assumption -- no PTS645SK50SMTR92LFS
      dimensioned drawing confirming the real actuator button diameter
      was found. If the real button is smaller than assumed, the stem
      may not land centered on it; confirm against a real part or a
      C&K mechanical drawing before finalizing.
   5. The bore itself (front_shell.scad, merged, out of scope here) is
      a straight-cut cylinder with no entry chamfer, even though this
      bead's own original description mentions "chamfered bores" --
      noted as a discrepancy between the bead text and the already-
      landed shell geometry. Per the PR #56 code review, this is filed
      as its own follow-up bead (pilink-ci0, discovered-from
      pilink-8hx.3) rather than fixed here (would require editing
      front_shell.scad, outside this file's scope). This cap's own
      CAP_CHAMFER is a cosmetic edge bevel on the cap only and does not
      address that gap.
   6. This file does NOT cover the encoder (SW303, EC11E18244AU) knob/
      shaft treatment that this bead's acceptance criteria also names.
      Filed as a separate follow-up bead (discovered-from
      pilink-8hx.3) -- see the PR/bead notes for pilink-8hx.3.
   7. pilink-9ly: CAP_PROTRUSION (0.5mm) is the user's ask after one test
      print, not a derived figure; re-check the feel on the next print and
      tune it in the Customizer. Raising the cap does not change the bore
      depth needed (the head still fills exactly FACE_T inside the plate)
      or STEM_LEN; only the visible part of the head got longer.
   8. pilink-ctx: CAP_PROTRUSION 1.0, CAP_CLEARANCE_PER_SIDE 0.15 and
      WORKING_CLEARANCE 0.05 all need the next print to confirm: caps
      slide without binding, no radial rattle, and every button clicks
      and springs back on its own (no preload). WORKING_CLEARANCE is the
      riskiest of the three; its comment says what to fall back to.
*/
