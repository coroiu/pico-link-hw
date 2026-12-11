// GENERATED FILE -- do not edit. Single-file Customizer copy of
// enclosure/back_shell.scad with its includes inlined, for online OpenSCAD
// configurators (e.g. MakerWorld's Parametric Model Maker). Edit the source
// and regenerate: python3 enclosure/scripts/make_customizer.py
// Default overrides vs. the source:
//   PART defaults to "back_shell" here (see TARGETS in the script).

// Pico Link enclosure -- back shell + rear fin stand (pilink-8hx.1, pilink-s98)
//
// Scope of THIS file: the back shell (PCB-mounting bosses, the clearance
// cavity behind the PCB, the rear USB-C cutout with its shroud (pilink-ipr)
// and the top-wall pigtail notch) plus the stand: two flat triangular fins off the
// back wall, each carrying two rubber-foot pads, printed in one piece with
// the shell (pilink-s98, replaces the glued two-leg A-frame and the base
// strip with feet). The front shell, knob, plungers and antenna mount are
// their own files.
//
// The user-tunable parameters come first, with OpenSCAD Customizer
// annotations (/* [Section] */ headers, `// [min:step:max]` ranges, a
// description comment on the line above each). They are literals placed
// BEFORE `include <common.scad>` so the Customizer lists them; everything
// after /* [Hidden] */ is derived. Every fin, pad and recess dimension below
// follows from these, from LEAN_DEG and from the shell constants -- no fin
// geometry is hard-coded. Rendered and checked with OpenSCAD 2021.01 and
// enclosure/scripts/check_fit.sh; see enclosure/README.md (pilink-s98).
//
// ---------------------------------------------------------------------
// Coordinate frames used in this file
// ---------------------------------------------------------------------
// 1. "Local" frame (back_shell_local() and everything it contains):
//      X = Pface  -- lateral position across the face, 0 at the face's
//                     left edge, FACE_W (127.5mm) at its right edge.
//      Y = Qface  -- position up the face, 0 at the face's bottom edge,
//                     FACE_H (56mm) at its top edge. This is exactly the
//                     "N mm up the face" quantity the ADR and
//                     hardware/README.md use.
//      Z = bz     -- depth, 0 at the back wall's OUTER (world-facing)
//                     surface, increasing toward the open front rim
//                     where this shell meets the front shell / the PCB's
//                     own front surface (bz = BACK_SHELL_DEPTH there).
//    This frame is NOT tilted -- it's the shell "unfolded" flat, which is
//    the natural frame for anything that has to line up with the PCB
//    (bosses, the USB-C cutout) since the PCB itself is flat.
// 2. "World" frame (the fins, the feet and the top-level assembly):
//      X unchanged (lateral position is unaffected by the body's lean).
//      Y = height, Z = forward (+) / back (-).
//    World = rotate([-LEAN_DEG, 0, 0]) applied to the local frame, so the
//    datum (world Y = 0, Z = 0) is the back wall's bottom-outer edge (local
//    Qface = 0, bz = 0). With the body leaning back, that edge is the
//    body's LOWEST point (the bottom face rises toward the front at
//    LEAN_DEG), so "the body's bottom edge" below always means this edge.
//    The fin bottoms sit at world Y = -FLOAT_GAP; the table is a further
//    FOOT_H - FOOT_RECESS_DEPTH lower (rubber feet, not modelled in the
//    printed part).
//
// ---------------------------------------------------------------------
// Source documents (every dimension below cites one of these)
// ---------------------------------------------------------------------
//   ADR   = .planning/decisions/2026-11-15-upright-desk-clock-form-factor.md
//   PROP  = docs/plans/2026-11-15-product-layout-proposal.md, section 6c
//   PCB   = hardware/README.md, "PCB layout (pilink-7el.12 ...)" section
//           (board-local coordinates, origin top-left, X right, Y down)
//   USBC  = .research/findings/2026-11-15-vertical-usb-c-receptacle-selection.md
//   ENC   = .research/findings/2026-11-15-encoder-ec11e18244au-specs.md
//   AES   = .planning/decisions/2026-11-15-enclosure-aesthetic-direction.md

/* [Stand] */
// Body lean back from vertical, degrees (30: user decision 2026-12-02, pilink-8hx.10, after a printed sample tipped forward too easily at 25, the 2026-11-17 value; the ADR started from ~15). Fins, pads and the tip-over estimate all follow it. A smaller lean moves the CoG forward: with the front pads flush behind the rear-bottom edge (FRONT_FOOT_OFFSET 0) the forward tip-over margin (body CoG, fins left out; check_fit.sh 2026-12-02) is ~3.8mm at 30 (with the bottom fill, pilink-8hx.11; ~4.0 without), ~1.2 at 25, and negative below ~22.6 (the assert stops the render; raise FRONT_FOOT_OFFSET to compensate: each +1 adds ~1mm). At the FRONT_FOOT_OFFSET 6 default (pilink-dfr) the scad echo gives 9.40 at 30, 6.77 at 25, and the assert trips below ~12.1.
LEAN_DEG = 30; // [8:1:40]
// How far the fin bottoms reach below the body's lowest (rear-bottom) edge, mm. 0 = flush: the float then comes from the rubber feet only. 6 (pilink-ipr, user request 2026-12-08: the cable interferes with the table and tips the unit, so the stance is raised; was 0, 8 in the first cut): J401 sits 6mm higher, a 6.3mm cable boot reaches the table 36.8mm along the cable instead of 24.8, and the bottom fill (off by default since pilink-72x) grows down to the bed. The owner's pick after seeing the tip-over trade-off at 8, to be paired with rear ballast later (pilink-19v); retune after a real test. Static tip-over (check_fit.sh mass model, vs 0): front margin 3.08mm (3.22), but the CoG is 4.7mm higher, so it tips forward after 5.0 deg of tilt (6.0) and a button press tips it back at 3.90 N (7.45; the ADR's press estimate is ~2.5 N). Those are with the bottom fill; with it off (pilink-72x default): 3.40mm, 5.2 deg, 3.65 N. The model does NOT cover a cable pulling sideways or back on J401, which has more leverage at the taller stance.
FLOAT_GAP = 6; // [0:0.5:15]

/* [Fins] */
// Fin thickness, mm (lateral). The fins stay this thin except at the foot pads.
FIN_T = 3.0; // [2:0.5:6]
// Lateral offset of each fin from the face centreline, mm (+/-30 = the removed base strip's foot positions).
FIN_OFFSET_X = 30; // [12:1:58]
// Height of each fin's top corner up the back, measured along the face from its bottom edge, mm.
FIN_TOP_Q = 40; // [10:1:52]
// Rear foot centre, horizontal distance behind the body's rear-bottom edge, mm (45: user decision 2026-11-17; a button press tips it back at ~2.5 N, about where the feet would slide anyway).
FIN_REACH = 45; // [15:1:70]
// Radius of the fin's rounded rear tip (side view), mm: the hypotenuse rolls over this arc into the short upright heel that rises out of the rear foot pad.
FIN_TIP_R = 6; // [2:0.5:15]

/* [Feet] */
// Rubber foot diameter, mm.
FOOT_DIA = 6.5; // [3:0.5:15]
// Depth of the centring recess in each foot pad, mm.
FOOT_RECESS_DEPTH = 0.6; // [0:0.1:1.5]
// Diametral clearance of the recess around the foot, mm.
FOOT_RECESS_CLEARANCE = 0.4; // [0:0.1:1]
// Pad rim width outside the recess, mm.
FOOT_PAD_RIM = 1.2; // [0.8:0.1:4]
// How each foot pad grows out of its fin. boss: a round bun on the foot axis; flare: the fin's bottom edge widens over FOOT_FLARE_LEN into the pad; runner: the fin's whole bottom edge is a pad-wide rail, both feet recessed in it.
FOOT_STYLE = "runner"; // [boss, flare, runner]
// Height of the pad's short upright outer side, mm; above it the section rolls over a convex round (FOOT_PAD_ROUND) and a concave fillet into the fin.
FOOT_PAD_T = 0.8; // [0.4:0.1:3]
// Convex round on the pad's top outer edge, mm. The concave fillet into the fin takes the rest of the pad's overhang beyond the fin, (pad d - FIN_T)/2.
FOOT_PAD_ROUND = 1.6; // [0.5:0.1:3]
// flare: how far along the fin the flare runs from each foot centre, mm.
FOOT_FLARE_LEN = 14; // [6:0.5:30]
// Front foot pad: position of the pad disc's FRONT edge relative to the body's rear-bottom edge, mm (+ = forward, under the body). 0 = flush behind that edge, the whole pad under the fin (user decision 2026-11-17), at any LEAN_DEG / FOOT_DIA. 6 (pilink-dfr, user decision 2026-12-09): the pad's front 6mm under the body, forward tip-over margin 9.40mm / 14.1 deg of tilt (3.40mm / 5.2 deg at 0; check_fit.sh, fill off). Each +1 adds ~1mm of margin. The fin's front edge follows the pad's front edge up into the bottom wall at any value >= 0.
FRONT_FOOT_OFFSET = 6; // [-10:0.5:15]
// pilink-o9t: how far the foot rail runs on ahead of the fin's front upright, mm -- the upright (where the rail turns up into the body) moves this far back, the rail and front pad stay at FRONT_FOOT_OFFSET, so the rail reaches forward under the body on its own with daylight above it. 0 = the upright rises flush from the pad's front edge, exactly as before. runner only. The rail lies on the bed, so this is not a print overhang. Past ~6 the upright is behind the body and meets the back wall higher up: the fin's joint to the body shortens by ~2mm per mm (scad echo), see enclosure/README.md.
RAIL_OVERHANG = 22.5; // [0:0.5:30]
// pilink-o9t: leans the fin's front upright forward by up to this angle from vertical, degrees, above the rail's top (the pivot), so the rail still runs RAIL_OVERHANG ahead of it at rail level while the upright meets the body lower down and the fin's joint to the body grows. At RAIL_OVERHANG 10, straight style (measured fin cross-section at the back wall, per fin): 94.7 mm2 upright, 105.2 at 15 (+11%), 111.2 at 30 (+17%), 115.7 at 45 (+22%; 140.1 at RAIL_OVERHANG 0); the slot's height at the upright drops from 9.1mm to 6.2 / 4.5 / 3.3. 0 = vertical, exactly as with RAIL_OVERHANG alone. Needs RAIL_OVERHANG > 0. It is the face's print overhang, so it is capped at PRINT_MAX_OVERHANG (asserted). 36.5 deg (user decision 2026-12-11) matches the fin's own TOP-to-POST_TOP edge angle from vertical, so the raked face reads as a continuation of that edge rather than an arbitrary cut. See enclosure/README.md.
ROOT_RAKE = 36.5; // [0:1:45]
// pilink-o9t: shape of the raked face (only with ROOT_RAKE > 0). straight: one flat face leaning ROOT_RAKE all the way up from the rail's top: the longest joint for a given overhang. curved: a circular arc, vertical at the rail's top (a square root corner, full 2mm fillet) and leaning ROOT_RAKE where it meets the body: a softer look and more slot left open, but a shorter joint at the same ROOT_RAKE (RAIL_OVERHANG 10, 45 deg: 108.9 mm2 vs 115.7 straight; 30 deg: 105.5 vs 111.2). Both print without support up to ROOT_RAKE. See enclosure/README.md.
ROOT_RAKE_STYLE = "straight"; // [straight, curved]
// Rubber foot height, mm -- DISPLAY ONLY (assembly view); no printed geometry uses it.
FOOT_H = 2.0; // [0.5:0.1:8]
// Show the rubber feet in the assembly view.
SHOW_FEET = true;

/* [Fasteners] */
// Screw clearance hole through each boss, mm (M2: ISO 273 medium 2.4; FDM holes print a little small).
SCREW_CLEARANCE_D = 2.4; // [2.1:0.05:2.8]
// Counterbore diameter for the M2 socket head (3.8 max), mm.
CBORE_D = 4.4; // [4.0:0.1:5.2]
// Nominal gap between the two shells' rims, mm. The PCB, not the rims, is the stop: with a gap the four screws always clamp the board (JLCPCB 1.6mm is +/-0.16), with 0 a thin board would rattle.
SEAM_GAP = 0.2; // [0:0.05:0.4]

/* [Printing] */
// Steepest overhang the printer handles without support, degrees from vertical (45 = the usual FDM rule). Sets the angle of the bottom fill's chamfer faces.
PRINT_MAX_OVERHANG = 45; // [30:5:60]
// Fill under the bottom wall (pilink-8hx.11): the shell prints upright on its fins, and the bottom wall's underside rises off the bed at LEAN_DEG (30 deg from horizontal), which needs support. The fill is a solid wedge from the bed up to that underside, ending in a chamfer at PRINT_MAX_OVERHANG that meets the rim's bottom edge, so it prints with no support. With FLOAT_GAP > 0 it reaches down to the bed and closes the float under the body. OFF BY DEFAULT since pilink-72x (user decision 2026-12-08: at FLOAT_GAP 6 the wedge is an 11.2mm-tall full-width ramp): the underside then needs slicer support, with REAR_EDGE_FLAT_W's flat as the support interface. Support under this underside printed badly once (2026-12-02, before the fill and before the flat); the owner's test print of the fill-off configuration with the flat and slicer support worked (reported 2026-12-09).
BOTTOM_FILL = false;
// pilink-72x (owner test print with slicer support worked, 2026-12-09): width (front to back) of a flat facet, parallel to the print bed, that replaces the sharp bottom-rear edge, mm, so slicer support under the bottom wall has a flat face to start on instead of a knife edge. Only applied with BOTTOM_FILL off. 0 = the sharp edge. Max ~3.5 at LEAN 30: wider leaves under 1.2mm over the cavity corner (asserted).
REAR_EDGE_FLAT_W = 2.5; // [0:0.1:3.5]

/* [Styling] */
// pilink-4pk: faceted corners matching the front shell: 45-degree plan-view clips (common.scad FACET_CLIP, 2.0mm legs) on all four vertical corners instead of the CORNER_R rounds, a bevel along the rear face's top and side edges (not the bottom-rear edge, the print-bed datum) and corner facets at the two top rear corners (the bottom rear ones would need support). false = the plain rounds. Keep front_shell.scad's FACETED_CORNER_ENABLED the same, or the outline steps at the seam.
FACETED_CORNER_ENABLED = true;

/* [USB-C opening] */
// pilink-ipr: a shroud inside the back wall that closes the view past J401 into the cavity: the plug opening steps down, just behind the receptacle's mating face, to a collar hugging the connector's 9.0 x 3.2 shell. false = the plain opening cut straight through into the cavity.
USBC_SHROUD = true;
// Gap per side between the collar and J401's shell, mm. 0.5 covers the back shell's float on the board (lip 0.15 + board hole 0.1), the connector in its holes (~0.1), the shell's 9.0 vs ~9.2 drawing measurement and FDM hole shrink; it is also the width of the dark ring left visible round the connector.
USBC_SHROUD_CLEARANCE = 0.5; // [0.3:0.05:1.5]
// Collar thickness along the connector axis, mm. Looking in more than atan(clearance / depth) off axis (18 deg at 0.5 / 1.5), the ring shows the collar's own wall, not the cavity.
USBC_SHROUD_DEPTH = 1.5; // [0.8:0.1:3]
// Extra per side on the plug opening over the 13.2 x 7.4 it had before pilink-ipr (a max-spec 12.35 x 6.5 overmould + ~0.85), mm. 1.25 -> 15.7 x 9.9, ~1.7 per side round a max-spec overmould: the plug now runs 0.8mm further down the opening before it meets the step, and the owner, looking at the first render (0.5 -> 14.2 x 8.4, 0.93 per side), wanted the plug to read as clearly clear of the shroud, not just clear by the numbers (pilink-ipr review, 2026-12-08). The collar round the shell does not change with it.
USBC_OPENING_GROW = 1.25; // [0:0.05:2]

/* [Board] */
// Which PCB revision the shell is for (pilink-u01). "A" = the boards fabricated and assembled (git tag rev-a): J401 (USB-C) at board (61.25, 37), on the face centreline. "B" = the unbuilt Rev B layout: J401 moved 10mm toward the buttons (pilink-jro) and 7.5mm up the back (pilink-d3o) to (71.25, 29.5), so the plug opening and its shroud move with it. Only the USB-C opening/shroud differ; check_fit.sh takes the same --board-rev.
BOARD_REV = "A"; // [A, B]

/* [Render] */
// What to render: the assembly view, or the printable back shell (with its fins) alone.
PART = "back_shell"; // [assembly, back_shell]

/* [Hidden] */
// =====================================================================
// Constants
// =====================================================================

// --- Overall envelope ---
// pilink-6lz: board size, wall, board clearance, FACE_W/FACE_H, the
// board<->face mapping (board_to_face(), MARGIN_X, QTOP) and the board-local
// mounting-hole positions are defined once in common.scad, shared with the
// front shell and every other part. The board is centred in this shell's
// cavity with BOARD_CLEARANCE_X (0.5mm) / BOARD_CLEARANCE_Y (1.0mm) per side
// (supersedes pilink-mav's 0.00mm bottom gap and the old 0.00/0.4mm side
// gaps). Customizer note: this include makes the file depend on
// common.scad. For a single-file upload (MakerWorld's Parametric Model
// Maker and similar online configurators) use the generated
// enclosure/dist/back_shell_customizer.scad, which has it inlined
// (pilink-c6z: enclosure/scripts/make_customizer.py). Keep this include
// after /* [Hidden] */ -- the generator refuses it otherwise.
// ===== BEGIN inlined common.scad (was: include <common.scad>) =====
// =================================================================
// Pico Link enclosure -- shared board/face geometry (pilink-6lz)
//
// ONE definition of the board-to-face mapping, included by
// front_shell.scad, back_shell.scad and antenna_mount.scad
// (button_plunger.scad and knob.scad are board-independent and do not), and read (as plain `NAME = expr;`
// lines) by enclosure/scripts/check_fit.py and
// preview/scripts/export_enclosure.py. It instantiates no geometry (it
// defines the faceted-corner modules of pilink-4pk, but calls none), so it is
// not rendered on its own (check_fit.py skips it).
//
// KEEP EVERY ASSIGNMENT HERE ON ONE LINE (`NAME = expr;`, trailing
// `// comment` allowed): the Python scripts evaluate these with a
// line-based regex, not an OpenSCAD parser. Functions are fine (they are
// ignored by the scripts, which re-implement them from the constants).
//
// Frames (unchanged from the earlier shells):
//   board frame : origin = board top-left corner, x right, y DOWN.
//   face frame  : X = left -> right across the face (0 = left outer edge),
//                 Q = up the face (0 = bottom outer edge, FACE_H = top),
//                 Z = depth, 0 at the outer face surface.
//   X = board_x + MARGIN_X          (MARGIN_X = WALL + BOARD_CLEARANCE_X)
//   Q = QTOP - board_y              (QTOP = FACE_H - WALL - BOARD_CLEARANCE_Y)
// =================================================================

/* ============================ Board (as routed) ============================ */
// hardware/pico-link-hw.kicad_pcb Edge.Cuts, after pilink-4qc (PR #86).
BOARD_W = 122.5;
BOARD_H = 50.0;

/* ===================== Walls and board clearance ===================== */
// Shell wall / face-plate thickness (proposal 6c: "face 2.0 ... 2.0 mm back wall").
WALL = 2.0;

// Running clearance between the board's edge and the cavity wall, per side
// (pilink-6lz, supersedes pilink-mav). Budget the real tolerances: JLCPCB
// outline +/-0.2mm, FDM cavity wall +/-0.1-0.2mm, so +/-0.4mm worst case on
// each side; 0.5mm (X) / 1.0mm (Y) leaves >= 0.1mm worst case, i.e. the board
// never touches a wall even stacked at the extremes, and is not loose.
//  - X: 0.5mm/side widens the face from the earlier 122 to 127.5mm.
//  - Y: FACE_H stays 56mm (ADR/proposal figure, fin/USB-C numbers all
//    key off it), which leaves exactly 1.0mm/side; the old layout had 0.00mm at
//    the bottom and 2.00mm at the top.
BOARD_CLEARANCE_X = 0.5;
BOARD_CLEARANCE_Y = 1.0;

// Face outline: board + clearance + wall, so the board is centred in the
// cavity on both axes by construction.
FACE_W = BOARD_W + 2 * (WALL + BOARD_CLEARANCE_X); // 127.5
FACE_H = BOARD_H + 2 * (WALL + BOARD_CLEARANCE_Y); // 56.0

// Offsets of the board's top-left corner into the face frame.
MARGIN_X = WALL + BOARD_CLEARANCE_X;      // 2.5
QTOP = FACE_H - WALL - BOARD_CLEARANCE_Y; // 53.0 -- Q of board y = 0

function board_to_x(bx) = bx + MARGIN_X;
function board_to_q(by) = QTOP - by;
function board_to_face(bx, by) = [board_to_x(bx), board_to_q(by)];

/* ===================== Display panel (Crystalfontz CFAF240320A0) =====================
   pilink-crd (2026-12-05): the panel is mounted FLIPPED against pilink-4qc's
   placement -- its wide COG/connector border and its ribbon are on the KNOB
   side (-x), which is the orientation that works on the bench with the FPC
   extension, and the one Rev B keeps (user decision). The window (active area)
   stays centred on the face left-right, so the panel itself now sits
   (AA_INSET_RIBBON - AA_INSET_FAR) / 2 = 2.37mm LEFT of the window centre:
   board x 29.38..88.38 (was 34.12..93.12), y 4.85..46.85 (PANEL_DROP below).
   Size: datasheet frame 59.0 x 42.0 x 2.1; user's calipers 59.0 x 41.95 and
   2.3 thick (2026-12-05). The pocket is sized from W/H below (datasheet,
   within 0.05 of measured); the thickness is the MEASURED 2.3 -- the
   datasheet's 2.1 would leave the clips loose. Active-area insets are the
   datasheet's, confirmed by a photo of the real panel (pixel-measured from
   the frame: ribbon side 7.41, far side 2.64, long sides ~2.5/2.7, +/-0.1-0.2). */
PANEL_W = 59.0;          // frame, landscape (datasheet; measured 59.0)
PANEL_H = 42.0;          // frame, landscape (datasheet; measured 41.95)
PANEL_T = 2.3;           // frame thickness, MEASURED (datasheet 2.1)
AA_W = 48.96;            // active area, landscape (datasheet)
AA_H = 36.72;
AA_INSET_RIBBON = 7.39;  // frame -> AA on the ribbon / COG-ledge edge: KNOB side (-x) since pilink-crd
AA_INSET_FAR = 2.65;     // frame -> AA on the opposite short edge: button side (+x)
AA_INSET_TB = 2.64;      // frame -> AA on each long edge (top / bottom)
// Window centred on the face left-right: AA centre at face X FACE_W / 2.
// Up-down it sits PANEL_DROP below the face centre (pilink-crd review,
// 2026-12-05): centred, the flipped panel's top-knob corner (board (29.38, 4))
// came 1.55mm from H4's axis, inside the 3.2mm insert's knurl, so the panel
// could not pass the insert on its way into the pocket. 1mm down (the most
// the brief allows) put the pocket outline 0.68mm outside H4's then 3.25mm
// insert hole and let the H4 standoff stop at the pocket outline over its full
// height (front_shell.scad / front_standoffs.scad assert both).
// 2026-12-06: the user asked for the screen 0.2mm higher (0.8) now that the
// insert hole is 3.1mm. At 0.8 the hole's wall to the pocket corner is 0.56,
// under front_standoffs.scad STANDOFF_PANEL_WALL_MIN (0.6); 0.85 is the
// smallest 0.05 step that keeps 0.6 (0.61). (A self-tapping M2 straight into
// the plastic, which would have allowed 0, did not start in a 1.7mm pilot on
// the user's printer, so the inserts stay.)
PANEL_DROP = 0.85;
PANEL_BOARD_X0 = FACE_W / 2 - MARGIN_X - AA_W / 2 - AA_INSET_RIBBON; // 29.38 (knob-side edge)
PANEL_BOARD_X1 = PANEL_BOARD_X0 + PANEL_W; // 88.38 (button-side edge)
PANEL_BOARD_Y0 = QTOP - FACE_H / 2 - PANEL_H / 2 + PANEL_DROP; // 4.85 (top edge)
PANEL_BOARD_Y1 = PANEL_BOARD_Y0 + PANEL_H; // 46.85 (bottom edge)

/* ===================== Input parts (board-local) ===================== */
// Alps EC11E18244AU shaft/knob centre (pilink-4qc): (14.25, 25).
ENCODER_BOARD_CX = 14.25;
ENCODER_BOARD_CY = 25.0;

// A/B/X/Y diamond (C&K PTS645), centre (108.25, 25), 8mm pitch.
BTN_Y = [108.25, 17]; // top
BTN_X = [100.25, 25]; // left
BTN_B = [116.25, 25]; // right
BTN_A = [108.25, 33]; // bottom

// SW101 / SW102 (BOOTSEL / RESET) side-actuated tact switches at the top edge.
SW101_BOARD = [42, 2.7];
SW102_BOARD = [52, 2.7];

// M2 mounting holes H1..H4 (pilink-4qc): NPTH 2.2mm. Each carries one shell
// screw (pilink-8hx.7): back-shell boss -> PCB -> front-shell standoff insert.
PCB_MOUNT_HOLES_BOARD = [[10, 44], [116.5, 6], [116.5, 44], [29, 2.5]];

/* ===================== Body stack along the face normal (face-frame Z) =====================
   Proposal 6c "Body thickness": face 2.0, 5.5mm to the PCB (5.0 switches, 3.3
   panel stack, J501 ~2mm), PCB 1.6, then the rear cavity and a 2.0mm back wall.
   Shared by both shells since pilink-8hx.7 (the screw stack crosses both); the
   rear-cavity envelope table that sets REAR_CLEARANCE stays in back_shell.scad.
   pilink-crd (user decision 2026-12-05): FRONT_CAVITY 5.5 -> 6.25, i.e. 0.75mm
   more room behind the display panel (measured 2.3 thick, not 2.1) for its
   folded ribbon and the FPC extension. Everything below Z_PCB_FRONT follows:
   standoffs, screw stack (same M2x12, same engagement), plunger stems, knob,
   pinholes, pigtail notch, BODY_T 18.1 -> 18.85. */
FRONT_CAVITY = 6.25;    // front shell inner face -> PCB front surface (pilink-crd: was 5.5)
PCB_T = 1.6;            // PCB thickness, hardware/README.md
REAR_CLEARANCE = 7.0;   // PCB back surface -> back wall inner face (pilink-9i4, see back_shell.scad)
BACK_WALL_T = WALL;     // ADR: "a 2.0mm back wall"
Z_PCB_FRONT = WALL + FRONT_CAVITY;                  // 8.25: PCB front = front-shell standoff tops
Z_PCB_BACK = Z_PCB_FRONT + PCB_T;                   // 9.85: PCB back = back-shell boss tops
BODY_T = Z_PCB_BACK + REAR_CLEARANCE + BACK_WALL_T; // 18.85: outer face -> back wall outer face

/* ===================== Shell fasteners (pilink-8hx.7) =====================
   User decision 2026-11-18: one M2 screw per PCB mounting hole H1..H4, driven
   from the BACK through a counterbored back-shell boss and the PCB into a brass
   heat-set insert in a front-shell standoff; the PCB is clamped between the
   boss and the standoff, nothing shows on the face. Hardware is what the user
   already has (photos 2026-11-18), not a generic assumption:
     - inserts "M2x4x3.2": M2 thread, 4.0mm long, 3.2mm knurl OD;
     - M2 socket head cap screws (ISO 4762 / DIN 912: head 3.80 max dia x 2.00
       max high), lengths 4/6/8/12/16/20/25mm.
   The axis stack (face-frame Z, measured from the outer face):
     head bearing face  SCREW_SEAT_Z = BODY_T - counterbore depth   = 16.65
     tip                SCREW_TIP_Z  = SCREW_SEAT_Z - SCREW_LEN       =  4.65
     insert             Z_PCB_FRONT - INSERT_LEN .. Z_PCB_FRONT       = 4.25 .. 8.25
     engagement         Z_PCB_FRONT - SCREW_TIP_Z                     =  3.6
   (pilink-crd: every term moved 0.75 deeper with FRONT_CAVITY; engagement is
   unchanged.) M2x12 is the only length on hand that works: x8 ends 0.4mm
   short of the insert (tip Z 8.65, inside the PCB), x16 would end at Z 0.65,
   through the insert pocket floor and most of the face plate.
   front_shell.scad / back_shell.scad assert each side of this. */
SCREW_LENGTHS_ON_HAND = [4, 6, 8, 12, 16, 20, 25];
SCREW_LEN = 12;          // M2x12 ISO 4762, length under the head
SCREW_D = 2.0;           // M2 nominal (shank model in check_fit.py)
SCREW_HEAD_D = 3.8;      // ISO 4762 M2 dk max
SCREW_HEAD_H = 2.0;      // ISO 4762 M2 k max
SCREW_HEAD_RECESS = 0.2; // head top sits this far below the back wall's outer face
SCREW_MIN_ENGAGEMENT = 3.0; // 1.5 x d, the usual minimum thread engagement in brass
INSERT_OD = 3.2;         // "M2x4x3.2" knurl OD (melt-in hole: front_shell.scad INSERT_HOLE_D)
INSERT_LEN = 4.0;        // "M2x4x3.2" length
CBORE_DEPTH = SCREW_HEAD_H + SCREW_HEAD_RECESS;     // 2.2, from the back wall's outer face
SCREW_SEAT_Z = BODY_T - CBORE_DEPTH;                // 16.65
SCREW_TIP_Z = SCREW_SEAT_Z - SCREW_LEN;             // 4.65
SCREW_ENGAGEMENT = Z_PCB_FRONT - SCREW_TIP_Z;       // 3.6 (insert top flush with the standoff top)

/* ===================== Seam lip (pilink-8hx.7) =====================
   Assembly is face-down (front shell on its face -> plungers -> PCB onto the
   standoffs -> back shell -> screws), so the FRONT shell has to locate the PCB
   laterally before the back shell goes on. Its rim used to stop exactly at the
   PCB front surface (Z_PCB_FRONT), i.e. it never reached the board edge. The
   inner LIP_T of its wall now carries on past the seam as a lip, LIP_H deep,
   flush with the cavity wall, so the board edges sit inside it with the same
   BOARD_CLEARANCE_X/Y as the cavity, and it lifts straight out. The back shell
   has the matching rabbet (inner LIP_T + LIP_CLEARANCE of its wall removed
   over the lip's depth + LIP_Z_CLEARANCE), which also registers the shells. */
LIP_T = 0.85;            // lip thickness (2 perimeters at 0.4mm)
LIP_CLEARANCE = 0.15;    // radial gap lip -> back-shell rabbet (leaves the back rim WALL - 1.0 = 1.0mm)
LIP_H = 2.5;             // lip depth past the seam: covers the 1.6mm PCB edge + 0.9mm lead-in
LIP_Z_CLEARANCE = 0.2;   // lip tip -> rabbet floor

/* ===================== Faceted corners (pilink-4pk) =====================
   "Gem-cut" body corners instead of the plain CORNER_RADIUS / CORNER_R rounds.
   The look was explored on the top-left corner only (throwaway prototypes,
   approved by the user 2026-12-08); the user then asked for all four corners
   and every edge to match, the back corners included. Each shell has its own
   FACETED_CORNER_ENABLED toggle (Customizer, default true; false gives that
   shell its plain rounds back). Keep the two the same: check_fit.py WARNs if
   not, and measures the seam outline at all four corners.
     - Clip: 45 degrees in plan, FACET_CLIP legs, on all four vertical corners,
       the full depth of both shells, so each reads as one straight line from
       the face to the back face.
     - Bevel: FACET_BEVEL_W wide at FACET_BEVEL_ANGLE from the face plane.
       Front shell: the whole face perimeter. Back shell: the top and side
       edges of the rear face, NOT the bottom-rear edge (the print-bed datum
       of the back shell, which prints standing on its fins; back_shell.scad).
     - Corner facet: the plane u/FACET_CUT_U + v/FACET_CUT_V + w/FACET_CUT_W
       = 1 in corner-local coordinates (u, v in from the two edges, w in from
       the face). Front shell: all four face corners. Back shell: the two top
       rear corners only (back_shell.scad: printability and the bed datum).
   These dimensions are shared, so the two shells cannot drift apart; their
   printability is asserted in each shell for its own print orientation. */
FACET_CLIP = 2.0;        // plan-view 45-degree clip leg on each vertical corner, mm
FACET_BEVEL_W = 2.0;     // bevel facet width (slant), mm
FACET_BEVEL_ANGLE = 50;  // bevel angle from the face plane, deg (front shell, face-down: 40 from vertical)
FACET_CUT_U = 9.0;       // corner facet: reach along the top/bottom edge from the corner, mm
FACET_CUT_V = 9.0;       // corner facet: reach along the side edge from the corner, mm
FACET_CUT_W = 6.5;       // corner facet: reach in depth from the face, mm (tiltF45: 45.6 deg from the front shell's bed; 4.0 gave 32 deg and needed support)
FACET_MIN_WALL = 1.6;    // plastic kept behind a corner facet, normal to it (4 perimeters at 0.4): the gusset, mm
FACET_BEVEL_INSET = FACET_BEVEL_W * cos(FACET_BEVEL_ANGLE); // 1.29: bevel width on the face
FACET_BEVEL_RISE = FACET_BEVEL_W * sin(FACET_BEVEL_ANGLE);  // 1.53: bevel height up the side wall
FACET_N = [1 / FACET_CUT_U, 1 / FACET_CUT_V, 1 / FACET_CUT_W]; // facet plane: FACET_N . [u, v, w] = 1
FACET_GUSSET_C = 1 + FACET_MIN_WALL * norm(FACET_N);       // gusset plane: FACET_N . [u, v, w] = this
FACET_CUT_Z_AT_CLIP = FACET_CUT_W * (1 - FACET_CLIP / max(FACET_CUT_U, FACET_CUT_V)); // 5.06: deepest point of a facet on the outer silhouette (on the clip)
// The four corners as [X0, Q0, sx, sq]: corner-local u = sx * (X - X0), v = sq * (Q - Q0).
FACET_CORNERS = [[0, FACE_H, 1, -1], [FACE_W, FACE_H, -1, -1], [0, 0, 1, 1], [FACE_W, 0, -1, 1]];

// Outer silhouette in the face frame (X right, Q up, origin at the face's
// bottom-left outer corner; the back shell's local X/Y are the same), inset by
// i: an octagon, every corner clipped at 45 degrees with FACET_CLIP legs, the
// clips moved i inward with the sides (vertices k = FACET_CLIP + i * (sqrt(2)
// - 1) from each corner along each edge). That is offset(delta = -i) of the
// i = 0 outline, so every wall, lip and rim derived from it keeps its full
// thickness along the clips too.
module faceted_outline(i = 0) {
    k = FACET_CLIP + i * (sqrt(2) - 1);
    polygon([[i, k], [k, i], [FACE_W - k, i], [FACE_W - i, k],
             [FACE_W - i, FACE_H - k], [FACE_W - k, FACE_H - i], [k, FACE_H - i], [i, FACE_H - k]]);
}

// Corner-local (u, v, w) -> the shell's frame (X, Q, depth from the face the
// facet is on), for corner c (an entry of FACET_CORNERS). Three corners are
// mirrored: the children are symmetric cutters, so handedness does not matter.
module facet_at(c) {
    multmatrix([[c[2], 0, 0, c[0]], [0, c[3], 0, c[1]], [0, 0, 1, 0]]) children();
}

// Corner-local region FACET_N . [u, v, w] < c (the facet at c = 1, the gusset
// plane at FACET_GUSSET_C) from 1mm outside the body (u, v, w >= -1): the
// tetrahedron between (-1, -1, -1) and the plane's three points with two
// coordinates at -1.
module facet_corner_region(c) {
    e = 1;
    a = c * FACET_CUT_U; b = c * FACET_CUT_V; d = c * FACET_CUT_W;  // the plane's intercepts
    hull()
        polyhedron(points = [[-e, -e, -e],
                             [a * (1 + e / b + e / d), -e, -e],
                             [-e, b * (1 + e / a + e / d), -e],
                             [-e, -e, d * (1 + e / a + e / b)]],
                   faces = [[0, 1, 2], [0, 3, 1], [0, 2, 3], [1, 3, 2]]);
}

// Bevel along corner-local +u: section in (v, w) with legs FACET_BEVEL_INSET /
// FACET_BEVEL_RISE, carried past the body so it cuts cleanly. Full size from
// u = -5 to len_full; with runout > 0 it then shrinks to nothing (a section
// wholly outside the body) over runout, otherwise it runs on full size to
// len_full + 5.
module facet_bevel_cutter(len_full, runout = 0) {
    B = FACET_BEVEL_INSET;
    HB = FACET_BEVEL_RISE;
    e = 0.01;
    hull() {
        for (u = runout > 0 ? [-5, len_full] : [-5, len_full + 5])
            translate([u, 0, 0]) rotate([90, 0, 90])
                linear_extrude(height = e)
                    polygon([[-5, -5], [B + 5 * B / HB, -5], [B, 0], [0, HB], [-5, HB + 5 * HB / B]]);
        if (runout > 0)
            translate([len_full + runout, 0, 0]) rotate([90, 0, 90])
                linear_extrude(height = e)
                    polygon([[-5, -5], [0, -5], [0, 0], [-5, 0]]);
    }
}

// Signed distance (mm, + = outside) from point p (shell frame X, Q) to the
// half-plane FACET_N[0] u + FACET_N[1] v < c of corner k: the plan footprint
// of a facet at depth w (c = 1 - w / FACET_CUT_W) or of a gusset. A lower
// bound for the distance to the footprint itself, which is inside it.
function facet_plan_dist(p, c, k) =
    let(u = k[2] * (p[0] - k[0]), v = k[3] * (p[1] - k[1]))
    (u * FACET_N[0] + v * FACET_N[1] - c) / norm([FACET_N[0], FACET_N[1]]);
// Least facet_plan_dist over the points pts and the corners ks.
function facet_min_dist(pts, c, ks = FACET_CORNERS) = min([ for (k = ks, p = pts) facet_plan_dist(p, c, k) ]);

/* ===================== Pigtail notch (top wall) =====================
   The gap between the board's top edge (Q = QTOP = 53) and the top wall's inner
   surface (Q = FACE_H - WALL = 54) is BOARD_CLEARANCE_Y = 1.0mm, under the
   Ø1.13mm U.FL coax plus the antenna mount's lip/element (0.7mm) -- so the
   pigtail cannot cross the PCB plane at the board edge without a local relief.
   A notch is cut into the top wall of BOTH shells, in FACE-frame coordinates
   (face X, Q, Z from the outer face), just right of the antenna mount's land
   (which ends at face X 106.05) and clear of H3's boss (Q <= 50.5). */
PIGTAIL_NOTCH_X0 = 107.0;    // face X
PIGTAIL_NOTCH_X1 = 114.0;    // face X
PIGTAIL_NOTCH_DEPTH = 1.0;   // mm into the top wall (Q 54 -> 55), 1.0mm of wall left
PIGTAIL_NOTCH_Z0 = Z_PCB_FRONT - 1.5; // face-frame Z: PCB slab +/- 1.5mm (6.75; pilink-crd: follows FRONT_CAVITY, was 6.0)
PIGTAIL_NOTCH_Z1 = Z_PCB_BACK + 1.5;  // 11.35 (was 10.6)
// ===== END inlined common.scad =====

WALL_T      = WALL;    // = 2.0mm side/top/bottom wall, same as the back wall

// --- Body thickness stack-up (PROP 6c: "about 14mm. That's face 2.0,
// 5.5mm to the PCB (5.0 switches, 3.3 panel stack, J501 ~2mm), PCB 1.6,
// 3mm behind the PCB for the encoder's leads, and a 2.0mm back wall.")
// Only the last three terms belong to the BACK shell; the first two
// (face wall + front cavity) are pilink-8hx.2's (front shell) to build.
// pilink-8hx.7: the whole stack (FRONT_CAVITY, PCB_T, REAR_CLEARANCE,
// BACK_WALL_T, BODY_T) now lives in common.scad, since the shell screws run
// through all of it; the reasoning for REAR_CLEARANCE stays here.
// pilink-9i4: REAR_CLEARANCE was 3.0 (ADR "3mm for the encoder's leads"). Deepened to 7.0 so
// the WHOLE rear cavity clears every B.Cu envelope with no local relief or
// raised pad on the outside of the back plate (the ESP32 relief used to show as
// a bump). Envelopes above the PCB back surface (mm):
//   J401 USB-C receptacle        6.5   (USBC_HEIGHT_ABOVE_PCB) -> 0.5 margin
//   U201 module body             3.2
//   U201 mated U.FL plug top     3.3   (U201_MODULE_PCB_TOP_H + 2.5)
//   coax centre leaving plug     ~3.0..3.3, Ø1.13; to reach the top-wall notch
//                                it must drop ~2mm to the PCB plane over the
//                                ~5mm run to the board edge: an R >= 4.5mm
//                                arc (min bend, TE/Data Alliance) fits in 7.0
//   encoder/through-hole leads   <= 3.0 (original ADR need)
// J401 sets the figure: 6.5 + 0.5 = 7.0. U201 + plug + bend then have 3.7mm
// of headroom. +4.0mm on BODY_T (14.1 -> 18.1; 18.85 since pilink-crd added
// 0.75mm to the FRONT cavity, which does not touch this shell's own stack).
// (REAR_CLEARANCE = 7.0 and BACK_WALL_T = WALL = 2.0: common.scad.)

BACK_SHELL_DEPTH = PCB_T + REAR_CLEARANCE + BACK_WALL_T;  // = 10.6mm --
                    // back-wall-outer (bz=0) to the PCB's front surface
                    // (bz=BACK_SHELL_DEPTH), where the front shell's rim is.
                    // pilink-8hx.7: this shell's own rim stops SEAM_GAP short
                    // of it (BACK_RIM_BZ), so the PCB clamp, not the rims,
                    // is the stop; the front shell's lip reaches into the
                    // rabbet below the rim.
BACK_RIM_BZ = BACK_SHELL_DEPTH - SEAM_GAP;  // 10.4
// BODY_T (common.scad) = 18.85mm (pilink-crd; 18.1 after pilink-9i4, 14.1 before; the ADR's "about 14mm" assumed
// a 3mm rear cavity -- the user chose a deeper cavity over any outside bump).

CORNER_R = 3.0;  // style choice (AES: "deliberate but not aggressive
                  // corner radii"), not a dimensioned source figure.

// pilink-4pk: faceted corners. The gem-cut look (clip + bevel + corner facet)
// was approved on the front shell's top-left corner (2026-12-08; rationale in
// front_shell.scad "Faceted corners"), then the user asked for all four
// corners and every edge to match, the back corners included. Shared
// dimensions and modules: common.scad "Faceted corners". This shell gets:
//   - Clips: the same 45-degree FACET_CLIP (2.0) clips on all four vertical
//     corners, from the same faceted_outline(), so each runs straight from the
//     face to the back with no step at the seam (check_fit.py measures it).
//     The seam rabbet's outer edge is inset from the same outline (offset by
//     RABBET_RIM_T), so the rim stays RABBET_RIM_T (1.0) thick along each clip
//     and the front lip keeps LIP_CLEARANCE to it (inset from the rounded
//     outline instead, as the throwaway prototype had it, the rim drops to
//     0.83 at the clip's middle, 0.03 over the 0.8 floor). Below the rabbet a
//     clip is FACET_BACK_WALL (1.41) from the cavity's square corner
//     (pilink-cix: 1.59 with the round), asserted >= 1.2.
//   - Rear bevel and rear corner facets: see "Faceted rear face" below. This
//     shell prints standing on its fins at LEAN_DEG, not face-down like the
//     front shell, so each face's printability is re-derived for that
//     orientation there; the bottom-rear edge (the print-bed datum) gets
//     neither.

// Outer silhouette (local X/Y = face X/Q), inset by i: the plain CORNER_R
// rounded rectangle, or with FACETED_CORNER_ENABLED the clipped octagon.
module body_outline(i = 0) {
    if (FACETED_CORNER_ENABLED)
        faceted_outline(i);
    else
        translate([i, i]) rounded_rect(FACE_W - 2*i, FACE_H - 2*i, CORNER_R - i);
}

// =====================================================================
// PCB mounting bosses (pilink-8hx.7: counterbored screw bosses; the PCB is
// clamped between these and the front shell's insert standoffs)
// =====================================================================
// Positions: hardware/README.md, "Mounting holes for back-shell bosses"
// row -- 4 M2 holes at board-local (10,44), (116.5,6), (116.5,44), (29,2.5)
// after pilink-4qc.
// (positions: PCB_MOUNT_HOLES_BOARD in common.scad)
PCB_MOUNT_HOLES_FACE  = [ for (p = PCB_MOUNT_HOLES_BOARD) board_to_face(p[0], p[1]) ];
// -> [[12.5,43], [119,47], [119,9], [31.5,50.5]] in (Pface, Qface).
//
// H4 (board (29,2.5), PCB_MOUNT_HOLES_BOARD in common.scad): the old
// "screw head on the FRONT vs the display panel" constraint (pilink-8ag,
// pilink-4qc) is gone since pilink-8hx.7 -- the heads are on the back now,
// and the front shell carries an insert standoff there instead (its
// clearance to the panel is asserted in front_shell.scad). Do not hard-code
// face coordinates here; derive them via board_to_face().
//
// Screw path (pilink-8hx.7; screw/insert facts and the axis stack are in
// common.scad): a CBORE_D counterbore CBORE_DEPTH (2.2) deep from the back
// wall's outer face, so the M2 socket head (3.8 x 2.0) sits 0.2mm below the
// surface, bearing on the boss; then a SCREW_CLEARANCE_D hole through the
// rest of the wall and the boss to the PCB. The pre-8hx.7 insert pockets
// (screws from the front into back-shell inserts) are gone.
BOSS_OD     = 7.0;   // the head (3.8) bears on the boss end; 2.3mm wall around the 2.4 hole
// pilink-i72: H2 (index 1, board (116.5,6)) uses the same 7.0mm boss as the
// others. Since pilink-4qc moved H2 to x 116.5 its boss left edge is at face
// X 115.5, 4.7mm clear of the U201 relief pocket's right edge (110.8).

// =====================================================================
// Rear USB-C opening (J401, vertical-mount receptacle on the PCB back)
// =====================================================================
// Position, B.Cu, rot 0, by BOARD_REV (pilink-u01):
//   Rev A (the fabricated boards, tag rev-a): board-local (61.25, 37) after
//     pilink-4qc (was (59, 37)) -- on the face's vertical centreline
//     X = FACE_W / 2 = 63.75.
//   Rev B (unbuilt): (71.25, 29.5). pilink-jro moved it 10mm toward the
//     buttons, to clear J501's new spot in the panel tail band -> face X
//     73.75; pilink-d3o (user request 2026-12-09) raised it 7.5mm up the
//     back (board y 37 -> 29.5, Q 16 -> 23.5) so the cable's table-contact
//     point is further from the desk. The shroud's depth stack is the same
//     in both; the opening and its shroud block move with J401 (the fins at
//     FIN_X stay >= 5mm clear, asserted below; the block's boss margin is
//     asserted too), and the cable-vs-table echo below follows USBC_QFACE.
// pilink-3ym (2026-11-16): UPDATED for pilink-hdl's J401 raise
// (user decision) from (59, 45.5) to (59, 37); pilink-4qc moved it to
// x 61.25. Plug centreline Qface is now QTOP - 37 = 53 - 37 = 16.0 (was 15.0
// under the old Q = 52 - by mapping and 6.5 before that) -- the product-layout
// proposal's own "~15mm up the back" intent (section 6c). The old (59, 45.5) -> face (61, 6.5)
// position is history; every pilink-8ry table/strip number computed for
// it is recomputed in enclosure/README.md.
// check_fit.py reads J401_BOARD_REV_A / _B and checks the one selected by
// its --board-rev against J401 on the board it is given.
J401_BOARD_REV_A = [61.25, 37];
J401_BOARD_REV_B = [71.25, 29.5];
assert(BOARD_REV == "A" || BOARD_REV == "B", str("BOARD_REV must be \"A\" or \"B\", not ", BOARD_REV));
J401_BOARD = BOARD_REV == "B" ? J401_BOARD_REV_B : J401_BOARD_REV_A;
J401_FACE = board_to_face(J401_BOARD[0], J401_BOARD[1]); // Rev A (63.75, 16), Rev B (73.75, 23.5) in (Pface, Qface)
USBC_PFACE = J401_FACE[0];
USBC_QFACE = J401_FACE[1];
echo(str("[pilink-u01] BOARD_REV ", BOARD_REV, ": J401 at board ", J401_BOARD, " -> face (P, Q) ", J401_FACE));

// Connector geometry, all from USBC finding (TYPE-C-31-D-09, LCSC
// C7463258), datasheet-confirmed there:
USBC_SHELL_W          = 9.0;  // shell outer body, long axis
USBC_SHELL_H          = 3.2;  // shell outer body, short axis
USBC_PAD_EXTENT_W     = 8.6;  // copper/pad+peg extent (PCB-side only;
USBC_PAD_EXTENT_H     = 5.3;  // not needed for the enclosure cutout, kept
                               // here only so the two "~9x~5" figures in
                               // the finding aren't conflated)
USBC_HEIGHT_ABOVE_PCB = 6.5;  // component height above the PCB back
                               // surface -- this is the number that
                               // drives the local boss below.

// Footprint orientation, VERIFIED against hardware/pico-link-hw.kicad_pcb
// (PR #52 review minor item): J401's footprint instance is
// `(at 159 145.5)` at the time (now `(at 159 137)`, pilink-hdl/3ym) with no rotation field -- KiCad omits the angle when
// it's 0, so this is rot 0, matching this file's own J401_FACE comment
// above ("rot 0") and hardware/README.md's placement table, not a
// 270 deg rotation. The footprint's own pad geometry (A1..A12 signal pads span
// local X -3.85..+3.85 = 7.70mm, local Y only +/-0.675mm) confirms the
// long axis (matching the ~9.0mm shell width) is local X, which maps
// directly onto board/face X at rot 0. Being mounted on the back
// (B.Cu) mirrors X (KiCad auto-mirrors back-layer footprints) but a
// mirror doesn't swap which axis is long -- so "long axis horizontal"
// is a confirmed fact here, not an open assumption.

// The bare back cavity here is only BACK_WALL_T + REAR_CLEARANCE = 5.0mm
// deep (PCB back surface to back wall outer face), but the connector is
// 6.5mm tall -- it overhangs by 1.5mm. USBC finding's own recommendation:
// "add a ~1.5-2mm boss around the connector cutout". This file uses the
// upper end of that range for a bit of margin.
// pilink-9i4: NO boss any more -- REAR_CLEARANCE = 7.0 holds the 6.5mm
// connector entirely inside the cavity: its mating face ends 0.5mm clear of
// the wall's inner face (bz 2.5, i.e. 2.5mm behind the outer face).
USBC_BOSS_RISE = 0.0;

// Clear opening through the back wall / boss: sized to pass the
// connector's own shell (9.0 x 3.2mm) with margin. NOTE: this does NOT
// account for the mated USB-C PLUG's own molded cable boot, whose width
// varies a lot by cable and isn't confirmed against any datasheet in
// this project -- flagged as an open item, not resolved here. The figure
// below is this file's own reasonable allowance, not a cited spec.
// pilink-9i4: the receptacle's mating face is now recessed (see
// USBC_MATING_BZ), so a full-size plug has to pass the opening to seat. USB-IF
// Type-C spec (rev 1.2) max overmould is 12.35 x 6.5mm with 6.65mm of plug past
// it; opening = overmould + ~0.85mm FDM clearance, corners radiused.
// pilink-ipr: + USBC_OPENING_GROW per side (15.7 x 9.9 at the default), see
// "USB-C shroud" below. This is the opening at the back wall's outer face.
USBC_PLUG_OVERMOULD_W = 12.35;  // USB-IF Type-C rev 1.2 max overmould
USBC_PLUG_OVERMOULD_H = 6.5;
USBC_CUTOUT_W0  = 13.2;         // the opening before pilink-ipr
USBC_CUTOUT_H0  = 7.4;
USBC_CUTOUT_W   = USBC_CUTOUT_W0 + 2 * USBC_OPENING_GROW;   // 15.7
USBC_CUTOUT_H   = USBC_CUTOUT_H0 + 2 * USBC_OPENING_GROW;   // 9.9
USBC_CUTOUT_R   = 1.0;
USBC_MATING_BZ  = BACK_WALL_T + REAR_CLEARANCE - USBC_HEIGHT_ABOVE_PCB; // 2.5: mating face depth below the outer face
USBC_BOSS_PAD_W = 18.0;  // raised-boss footprint around the cutout
USBC_BOSS_PAD_H = 12.0;  // (generous, own choice -- not a cited figure)

// =====================================================================
// U201 (ESP32-WROOM-32UE) back-side envelope (pilink-3ym, reworked pilink-9i4)
// =====================================================================
// pilink-hdl (PR #60) moved U201 to B.Cu at board-local (99, 11.6), so the
// module body, its mated U.FL plug and the Ø1.13mm pigtail sit in the rear
// cavity. Until pilink-9i4 this had a local relief pocket plus a raised pad
// on the OUTSIDE of the back plate (a visible bump). The whole cavity is now
// deep enough (REAR_CLEARANCE = 7.0, see the stack-up above), so there is no
// relief at all: the module (3.2) and plug top (3.3) clear the wall by
// REAR_CLEARANCE - 3.3 = 3.7mm, room for the R >= 4.5mm coax bend.
//
// Sources: module 18.0 x 19.2 x 3.2mm (hardware/README.md U201 row,
// datasheet-confirmed for the external-antenna variants; F.Fab outline
// measured off the board: x:[90,108] y:[2.0,21.2]); mated U.FL-LP-066 plug
// max 2.5mm above the receptacle mounting surface (Hirose, quoted in
// hardware/README.md Known gap 8); module PCB top ~0.8mm above the host
// PCB (INFERRED as 3.2mm minus an assumed ~2.4mm shield can -- NOT
// verified, MEASURE a real module before trusting the 3.3mm figure).
U201_BOARD            = [99.0, 11.6];  // anchor, B.Cu (stored rot 180 = L/R mirror)
U201_MODULE_H         = 3.2;           // above the host PCB back surface
U201_MODULE_PCB_TOP_H = 0.8;           // INFERRED, see above
UFL_PLUG_ABOVE_RECEPTACLE = 2.5;       // Hirose max mated height
UFL_PLUG_TOP_H        = U201_MODULE_PCB_TOP_H + UFL_PLUG_ABOVE_RECEPTACLE; // 3.3mm
U201_BODY_X = [90.0, 108.0];   // board-local, measured off hardware/pico-link-hw.kicad_pcb
U201_BODY_Y = [2.0, 21.2];
// U.FL receptacle position (NOT in the footprint). VERIFIED in pilink-bl2
// from Espressif's ESP32-WROOM-32E/32UE datasheet v2.1 Figure 11: centre
// 3.07mm in from the antenna-end edge (board y 2.0) and 3.27mm in from the
// long edge on the pin 25-38 side (board x 90.0 on this B.Cu module), i.e.
// the corner beside the antenna notch, not module-centre X.
U201_UFL_BOARD_ASSUMED = [U201_BODY_X[0] + 3.27, U201_BODY_Y[0] + 3.07];  // [93.27, 5.07]
U201_UFL_FACE = board_to_face(U201_UFL_BOARD_ASSUMED[0], U201_UFL_BOARD_ASSUMED[1]);
U201_HEADROOM = REAR_CLEARANCE - max(U201_MODULE_H, UFL_PLUG_TOP_H);  // 3.7mm
assert(U201_HEADROOM >= 3.5, "rear cavity too shallow for U201 + plug + coax bend");

// pilink-1vs (user request, 2026-12-08): the printed post-and-lugs that wound
// the antenna's excess U.FL pigtail on the back wall (pilink-phg) is removed.
// Where that excess cable goes now is an OPEN QUESTION for the owner, not
// modelled here: see enclosure/README.md "Pigtail slack stowage".

echo(str("U201 headroom behind PCB: ", U201_HEADROOM, "mm; REAR_CLEARANCE ", REAR_CLEARANCE, ", BODY_T ", BODY_T));

// =====================================================================
// Helper modules
// =====================================================================

module rounded_rect(w, h, r) {
    hull() {
        translate([r, r])     circle(r = r, $fn = 48);
        translate([w - r, r]) circle(r = r, $fn = 48);
        translate([r, h - r]) circle(r = r, $fn = 48);
        translate([w - r, h - r]) circle(r = r, $fn = 48);
    }
}

// A plain boss cylinder (no hole of its own). The screw holes and
// counterbores are cut separately, in one difference() at the
// back_shell_local() level, because they run on through the back wall
// (pcb_mount_screw_holes() below).
module boss_solid(height, boss_d = BOSS_OD) {
    cylinder(h = height, d = boss_d, $fn = 32);
}

// =====================================================================
// Back shell (local frame)
// =====================================================================

module back_shell_shell() {
    difference() {
        // pilink-8hx.7: up to the rim (BACK_RIM_BZ), SEAM_GAP short of the
        // front shell's rim at the PCB front (BACK_SHELL_DEPTH).
        // pilink-4pk: body_outline() = the CORNER_R rounded rectangle, or the
        // clipped octagon.
        linear_extrude(height = BACK_RIM_BZ) body_outline();
        // Hollow it out: a through-cut from just above the back wall
        // (bz = WALL_T) out past the open front rim, inset by WALL_T on all
        // four sides. pilink-6lz: FACE_W/FACE_H are now BOARD_W/H plus
        // 2*(WALL + clearance) (common.scad), so this one cavity already
        // leaves the board BOARD_CLEARANCE_X = 0.5mm on each side and
        // BOARD_CLEARANCE_Y = 1.0mm top and bottom, centred. (Before, the X
        // side wall was thinned to 1.6mm to buy 0.4mm and Y had 0.00mm at the
        // bottom; the side wall is back to a full 2.0mm.)
        //
        // pilink-cix: the cavity's four corners are SQUARE (corner relief),
        // not rounded, so the board's square corners are never clipped
        // (Edge.Cuts has no corner arcs). With the outer corner at CORNER_R =
        // 3.0 (centre (3,3) from the face corner) the square inner corner at
        // (2.0, 2.0) is sqrt(1^2 + 1^2) = 1.41mm from that centre, so the wall
        // at the diagonal is 3.0 - 1.41 = 1.59mm: thinner than the 2.0mm walls
        // elsewhere, but still >= 3 perimeters of a 0.4mm nozzle.
        // pilink-4pk: with FACETED_CORNER_ENABLED, minus the gussets behind
        // the two rear corner facets ("Faceted rear face" below); the
        // rear-face bevel and facets are cut in back_shell_local().
        difference() {
            back_shell_cavity();
            if (FACETED_CORNER_ENABLED) rear_facet_gussets();
        }
    }
}

// pilink-6lz: H4 (board (29, 2.5) -> face (31.5, 50.5)) sits 3.5mm below the
// top wall's inner surface (Q 54), so a 7.0mm boss is exactly TANGENT to the
// wall -- a line contact that makes the STL non-manifold. A 7.5mm boss on H4
// overlaps the wall by 0.25mm instead and fuses with it cleanly (the boss
// stays behind the board, which ends at Q 53, so nothing else is affected).
BOSS_OD_H4 = BOSS_OD + 0.5;

module pcb_mount_boss_solids() {
    for (i = [0 : len(PCB_MOUNT_HOLES_FACE) - 1])
        translate([PCB_MOUNT_HOLES_FACE[i][0], PCB_MOUNT_HOLES_FACE[i][1], BACK_WALL_T])
            boss_solid(height = REAR_CLEARANCE,
                       boss_d = (i == 3) ? BOSS_OD_H4 : BOSS_OD);
            // Boss spans bz = BACK_WALL_T .. BACK_WALL_T+REAR_CLEARANCE
            // (= 5.0mm = exactly the PCB's back surface, see the
            // BACK_SHELL_DEPTH stack-up above).
}

// pilink-8hx.7: screw path through each boss, cut from the back. A counterbore
// (CBORE_D x CBORE_DEPTH from the outer face; the head seats on its floor,
// inside the boss) and a SCREW_CLEARANCE_D hole on through the boss to the
// PCB back surface (the boss top, bz = BACK_WALL_T + REAR_CLEARANCE).
module pcb_mount_screw_holes() {
    for (p = PCB_MOUNT_HOLES_FACE)
        translate([p[0], p[1], 0]) {
            translate([0, 0, -0.1])
                cylinder(h = CBORE_DEPTH + 0.1, d = CBORE_D, $fn = 32);
            translate([0, 0, -0.1])
                cylinder(h = BACK_WALL_T + REAR_CLEARANCE + 0.2, d = SCREW_CLEARANCE_D, $fn = 32);
        }
}

// pilink-8hx.7: rabbet for the front shell's seam lip (common.scad, LIP_*):
// the inner LIP_T + LIP_CLEARANCE of the wall is removed from LIP_H +
// LIP_Z_CLEARANCE below the PCB front surface up to the rim, leaving an outer
// rim of RABBET_RIM_T (1.0mm). Concentric with the outer corners, so the rim
// is that thick round them too. Its inner edge is LIP_CLEARANCE inside the
// cavity wall, so anything fused to the wall there (H4's boss) keeps clear of
// the lip's inner face.
RABBET_RIM_T = WALL_T - LIP_T - LIP_CLEARANCE;          // 1.0
RABBET_BZ0   = BACK_SHELL_DEPTH - LIP_H - LIP_Z_CLEARANCE; // 7.9
module seam_rabbet() {
    translate([0, 0, RABBET_BZ0])
        linear_extrude(height = BACK_SHELL_DEPTH + 1 - RABBET_BZ0)
            difference() {
                body_outline(RABBET_RIM_T);   // pilink-4pk: RABBET_RIM_T in from the clip too
                translate([WALL_T + LIP_CLEARANCE, WALL_T + LIP_CLEARANCE])
                    square([FACE_W - 2*(WALL_T + LIP_CLEARANCE), FACE_H - 2*(WALL_T + LIP_CLEARANCE)]);
            }
}
assert(RABBET_RIM_T >= 0.8, "seam lip + clearance leave the back shell's rim too thin");
// pilink-4pk: with the faceted corners the rim is RABBET_RIM_T along the
// clips as well (the rabbet is inset from the clipped outline), so the assert
// above covers it; below the rabbet each clip passes the cavity's square
// corner at:
FACET_BACK_WALL = (2 * WALL_T - FACET_CLIP) / sqrt(2);  // 1.41

// =====================================================================
// Faceted rear face (pilink-4pk)
// =====================================================================
// The user asked for the back corners and edges to match the front shell's
// (corner facet + bevel, not only the clips running through). This shell
// prints standing on its fins, leaning back LEAN_DEG (world = rotate([-LEAN,
// 0, 0]) of local, build direction world +Y), not face-down like the front
// shell, so the front's 45.6 / 50 deg figures do not carry over: each face is
// re-checked here for that orientation. A face whose outward unit normal n
// (local [X, Q, bz]) has world-up component
//     n_y = n_q * cos(LEAN_DEG) + n_bz * sin(LEAN_DEG)
// prints unsupported if it faces up (n_y >= 0) or, facing down, is tilted at
// least FACET_PRINT_MIN = 90 - PRINT_MAX_OVERHANG (45) deg from horizontal:
// acos(-n_y) >= FACET_PRINT_MIN. At LEAN 30 (and the shared 9 / 9 / 6.5,
// 2.0 @ 50 dimensions):
//   - top rear corner facets, n = [-+1/U, +1/V, -1/W]/|..|: n_y = +0.09, faces
//     up (nearly vertical): PRINTS. Built, same 9 / 9 / 6.5 as the front.
//   - bottom rear corner facets, n = [-+1/U, -1/V, -1/W]/|..|: n_y = -0.79,
//     38 deg from horizontal: NEEDS SUPPORT. Not built: with 9mm legs on
//     the face, the only support-free depths are W <= 2.9 (a shallow facet
//     facing mostly backwards, which the back wall and 2mm side walls barely
//     hold) or W >= 28 (deeper than the whole body, i.e. no facet). And any
//     facet there would also cut the ends off the bottom-rear edge, the
//     back shell's print-bed datum. Those two corners keep the clip only.
//   - gusset faces behind the top facets (n reversed): n_y = -0.09, 85 deg.
//   - rear bevel along the top edge, n = cos(b) [0,0,-1] + sin(b) [0,1,0]:
//     n_y = +0.34, faces up. Along the side edges, n = cos(b) [0,0,-1] +
//     sin(b) [+-1,0,0]: n_y = -0.32, 71 deg. Both PRINT. Along the
//     bottom-rear edge it would be n_y = -0.98 and, more to the point, that
//     edge was the print-bed datum at FLOAT_GAP 0 (fin bottoms and the bottom
//     fill's bed strip on the same plane), so it gets no bevel (pilink-72x
//     later gives it a bed-parallel flat instead, see "Bottom-rear edge
//     flat"): the side bevels run
//     full size down to REAR_BEVEL_END_Q + REAR_BEVEL_RUNOUT above the bottom
//     and taper to nothing at REAR_BEVEL_END_Q (= FACET_CUT_V, 9mm: where a
//     bottom corner facet would have ended), well clear of the bottom-rear
//     edge and of the bottom fill.
//   - clip faces at the two bottom corners, n = [-+1, -1, 0]/sqrt(2): n_y =
//     -0.61, 52 deg: PRINT (better than the CORNER_R rounds, whose lowest
//     strip was past the limit; see "Bottom fill").
// Gussets: the back cavity's corners are square (pilink-cix), so without one
// the top facets would open FACET_REAR_CAV_OPEN (1.13) into the cavity; it is
// cut back FACET_MIN_WALL (1.6) behind each facet, up to FACET_REAR_GUSSET_BZ
// (5.90, below the seam rabbet at 7.9) deep. Facets, gussets and bevels are
// asserted clear of the bosses, counterbores and the pigtail notch.
FACET_PRINT_MIN = 90 - PRINT_MAX_OVERHANG;                 // 45: least downward-facing tilt from horizontal, deg
function facet_down_tilt(ny) = acos(min(1, max(0, -ny)));  // tilt from horizontal of a face whose normal has world-up ny (90 = faces up)
FACET_REAR_NN = norm(FACET_N);
FACET_REAR_TOP_NY = (cos(LEAN_DEG) * FACET_N[1] - sin(LEAN_DEG) * FACET_N[2]) / FACET_REAR_NN;   // +0.09: top rear corner facets
FACET_REAR_BOT_NY = (-cos(LEAN_DEG) * FACET_N[1] - sin(LEAN_DEG) * FACET_N[2]) / FACET_REAR_NN;  // -0.79: bottom rear corner facets (not built)
FACET_REAR_GUSSET_NY = -FACET_REAR_TOP_NY;                                                      // their gusset faces
FACET_REAR_BEVEL_TOP_NY = sin(FACET_BEVEL_ANGLE) * cos(LEAN_DEG) - cos(FACET_BEVEL_ANGLE) * sin(LEAN_DEG); // +0.34
FACET_REAR_BEVEL_SIDE_NY = -cos(FACET_BEVEL_ANGLE) * sin(LEAN_DEG);                             // -0.32
FACET_CLIP_BOT_NY = -cos(LEAN_DEG) / sqrt(2);                                                   // -0.61: bottom clips
REAR_BEVEL_END_Q = FACET_CUT_V;      // side bevels taper to nothing this far above the bottom edge, mm
REAR_BEVEL_RUNOUT = 10.0;            // ...over this length
FACET_REAR_CORNERS = [FACET_CORNERS[0], FACET_CORNERS[1]];   // top-left, top-right
FACET_REAR_CAV_MIN = WALL_T * (FACET_N[0] + FACET_N[1]);    // facet plane term at the cavity's square corner
FACET_REAR_CAV_OPEN = (1 - FACET_REAR_CAV_MIN - BACK_WALL_T * FACET_N[2]) / FACET_REAR_NN; // 1.13
FACET_REAR_GUSSET_BZ = FACET_CUT_W * (FACET_GUSSET_C - FACET_REAR_CAV_MIN);               // 5.90
FACET_REAR_GUSSET_PLAN_C = FACET_GUSSET_C - BACK_WALL_T * FACET_N[2];
// Least plan clearance, top rear corners, of the bosses (gussets) and the
// counterbores (facets, on the rear face), and of the pigtail notch.
FACET_REAR_GUSSET_MARGIN = min(concat(
    [ for (i = [0 : len(PCB_MOUNT_HOLES_FACE) - 1])
        facet_min_dist([PCB_MOUNT_HOLES_FACE[i]], FACET_REAR_GUSSET_PLAN_C, FACET_REAR_CORNERS) - ((i == 3) ? BOSS_OD_H4 : BOSS_OD) / 2 ],
    [ facet_min_dist([[PIGTAIL_NOTCH_X0, FACE_H - WALL_T], [PIGTAIL_NOTCH_X1, FACE_H - WALL_T]], FACET_REAR_GUSSET_PLAN_C, FACET_REAR_CORNERS) ]));
FACET_REAR_CUT_MARGIN = min([ for (p = PCB_MOUNT_HOLES_FACE) facet_min_dist([p], 1, FACET_REAR_CORNERS) - CBORE_D / 2 ]);
// Counterbores vs the rear bevel strip (FACET_BEVEL_INSET in from the top and side edges).
FACET_REAR_BEVEL_MARGIN = min([ for (p = PCB_MOUNT_HOLES_FACE)
    min(p[0], FACE_W - p[0], FACE_H - p[1]) - CBORE_D / 2 - FACET_BEVEL_INSET ]);
if (FACETED_CORNER_ENABLED) {
    assert(FACET_BACK_WALL >= 1.2, "faceted corner clip too close to the cavity's square corner");
    assert(facet_down_tilt(FACET_REAR_TOP_NY) >= FACET_PRINT_MIN, str("top rear corner facets need support at LEAN_DEG ", LEAN_DEG));
    assert(facet_down_tilt(FACET_REAR_GUSSET_NY) >= FACET_PRINT_MIN, "top rear facet gussets need support");
    assert(facet_down_tilt(FACET_REAR_BEVEL_TOP_NY) >= FACET_PRINT_MIN && facet_down_tilt(FACET_REAR_BEVEL_SIDE_NY) >= FACET_PRINT_MIN,
           str("rear bevel needs support at LEAN_DEG ", LEAN_DEG));
    assert(facet_down_tilt(FACET_CLIP_BOT_NY) >= FACET_PRINT_MIN, str("bottom corner clips need support at LEAN_DEG ", LEAN_DEG));
    assert(FACET_CUT_Z_AT_CLIP <= BACK_RIM_BZ - 1.0, "rear corner facet reaches the seam");
    assert(FACET_REAR_GUSSET_BZ <= RABBET_BZ0 - 1.0, "rear facet gusset within 1mm of the seam rabbet");
    assert(FACET_REAR_GUSSET_MARGIN >= 1.0, str("a rear facet gusset is within 1mm (", FACET_REAR_GUSSET_MARGIN, ") of a boss / the pigtail notch"));
    assert(FACET_REAR_CUT_MARGIN >= 1.0, str("a rear corner facet is within 1mm (", FACET_REAR_CUT_MARGIN, ") of a counterbore"));
    assert(FACET_REAR_BEVEL_MARGIN >= 1.0, str("the rear bevel is within 1mm (", FACET_REAR_BEVEL_MARGIN, ") of a counterbore"));
    assert(REAR_BEVEL_END_Q + REAR_BEVEL_RUNOUT + FACET_CUT_V <= FACE_H, "rear side bevel runout longer than the side edge");
    echo(str("[pilink-4pk] faceted corners: clips x4 (rabbet rim along them ", RABBET_RIM_T, ", wall to the cavity corner ",
             FACET_BACK_WALL, "); rear facets ", FACET_CUT_U, "/", FACET_CUT_V, "/", FACET_CUT_W, " at the 2 top corners, ",
             facet_down_tilt(FACET_REAR_TOP_NY), " deg (90 = faces up); bottom rear facets NOT built (would be ",
             facet_down_tilt(FACET_REAR_BOT_NY), " deg < ", FACET_PRINT_MIN, ", and the bed datum); gussets: cavity past a facet ",
             FACET_REAR_CAV_OPEN, ", gusset to bz ", FACET_REAR_GUSSET_BZ, " (faces ", facet_down_tilt(FACET_REAR_GUSSET_NY),
             " deg), plan margin ", FACET_REAR_GUSSET_MARGIN, ", facet to counterbore ", FACET_REAR_CUT_MARGIN,
             "; rear bevel top ", facet_down_tilt(FACET_REAR_BEVEL_TOP_NY), " / sides ", facet_down_tilt(FACET_REAR_BEVEL_SIDE_NY),
             " deg, sides end ", REAR_BEVEL_END_Q, " above the bottom, counterbore margin ", FACET_REAR_BEVEL_MARGIN,
             "; bottom clips ", facet_down_tilt(FACET_CLIP_BOT_NY), " deg"));
} else {
    echo("[pilink-4pk] faceted corners OFF: plain CORNER_R rounds");
}

// Gussets behind the two top rear facets (kept solid in the cavity).
module rear_facet_gussets() {
    for (c = FACET_REAR_CORNERS) facet_at(c) facet_corner_region(FACET_GUSSET_C);
}

// Rear-face bevel (top edge full length; side edges from the top corners down,
// tapering out REAR_BEVEL_END_Q above the bottom; no bevel on the bottom-rear
// edge) and the two top rear corner facets. In the local frame bz = 0 is the
// rear face, so corner-local w = bz.
module rear_facet_cuts() {
    side = FACE_H - REAR_BEVEL_END_Q - REAR_BEVEL_RUNOUT;   // full-size length down each side
    facet_at(FACET_CORNERS[0]) {
        facet_bevel_cutter(FACE_W);                                          // top-rear edge
        mirror([1, -1, 0]) facet_bevel_cutter(side, REAR_BEVEL_RUNOUT);      // left-rear edge
    }
    facet_at(FACET_CORNERS[1]) mirror([1, -1, 0]) facet_bevel_cutter(side, REAR_BEVEL_RUNOUT);  // right-rear edge
    for (c = FACET_REAR_CORNERS) facet_at(c) facet_corner_region(1);
}
assert(RABBET_BZ0 > BACK_WALL_T + REAR_CLEARANCE - 1.5, "seam rabbet reaches too far down the walls");

// =====================================================================
// USB-C shroud (pilink-ipr)
// =====================================================================
// User request 2026-12-08: from outside you could see past J401 into the
// cavity. The plug opening (USBC_CUTOUT_W x _H, sized for a max-spec plug
// overmould) used to run straight through the 2mm back wall, and the
// connector's shell behind it is only 9.0 x 3.2 (USBC finding), so a
// straight-in view saw ~68 mm2 of the PCB's back round the shell.
//
// The shroud is a solid block on the back wall's inner face round the
// opening. The cut through it is:
//   - the plug opening, from the outer face (bz 0) down to the step plane
//     USBC_SHROUD_BZ0 = USBC_MATING_BZ (2.5) + USBC_SHROUD_PLUG_GAP (0.3) =
//     2.8. A mated plug's overmould stops at or short of the receptacle's
//     mating face (the plug's metal shell goes into the receptacle, the
//     overmould can't), so it never reaches the step; the 0.3 covers the
//     receptacle sitting a little low (height tolerance / seating).
//   - from there a collar hole USBC_SHROUD_DEPTH (1.5) deep, the shell's
//     outline grown by USBC_SHROUD_CLEARANCE (0.5) all round, then open
//     into the cavity. 10.0 x 4.2 at the defaults.
// Clearance: 0.5 per side, against a stack-up of the back shell's float on
// the board (seam lip LIP_CLEARANCE 0.15 to the front shell, which holds the
// board by the screws: ~0.1 in the board holes), the connector's float in its
// plated holes (~0.1), the shell's width (9.0 here; the finding re-measured
// ~9.2 off the drawing, +0.1 per side) and FDM holes printing small (~0.1).
// Worst case ~0.55, RSS ~0.3. The shell's corner shape isn't in the finding
// or the footprint (rectangles only), so the hole is the Minkowski offset of
// a SQUARE-cornered 9.0 x 3.2 box (USBC_SHELL_CORNER_R 0, ASSUMED): 0.5 clear
// everywhere, the same box check_fit.py models. A USB-C shell is normally
// obround; if this one is, the ring is wider at the four corners (up to
// ~1.2mm on the diagonal for R 1.6 ends) and USBC_SHELL_CORNER_R can be set
// from a measured part to close them.
// Straight in, the 0.5mm ring round the shell is all that still shows the
// cavity (~13 mm2, was ~68); more than atan(0.5 / 1.5) = 18 deg off axis
// (31 deg looking past the top, whose hole face is drafted, see below) it
// shows the collar's own wall.
// The collar ends USBC_SHROUD_BZ1 (4.3) deep, 4.7mm above the PCB's back
// surface (bz 9.0): it hugs only the top 1.8mm of the 6.5mm connector,
// where the body is the plain shell. The ~9.0 x 5.3 back-side courtyard of
// J401 is set by its pads and peg tabs at the PCB (USBC finding), well
// clear. Other B.Cu parts under the block: check_fit.py's envelope check.
//
// Printing: the shell prints standing on its fins at LEAN_DEG (see "Faceted
// rear face" for the n_y test). Every face of the shroud:
//   - step face and the plug opening's walls, n = [0, 0, -1]: n_y =
//     -sin(LEAN) = -0.5, 60 deg from horizontal: PRINTS (like the rear face).
//   - collar's inner end face, n = [0, 0, +1]: faces up.
//   - side faces (n = [+-1, 0, 0]) vertical; floors face up.
//   - the plug opening's ceiling, the collar hole's ceiling and the block's
//     underside: as plain faces (n = [0, -1, 0]) these face down at LEAN_DEG
//     = 30 deg from horizontal, which needs support (README noted the old
//     opening's 2mm ceiling as a supported overhang). So all three are
//     drafted: tilted USBC_DRAFT = FACET_PRINT_MIN - LEAN_DEG (15 deg) in the
//     local frame, rising going inward (n = [0, -cos d, sin d]: n_y =
//     -cos(d + LEAN)), so they sit at exactly 45 deg, on the limit, like the
//     bottom fill's chamfers. The opening's ceiling rises from the outer face
//     (the outer opening keeps its size), the collar's from the step plane
//     (the collar is tightest there, where it hides the cavity), the block's
//     underside from WALL below the opening's floor at the step plane. The
//     rounded corners' faces lean less than the flat ceiling (n_y peaks at
//     the top), so the flat ceiling is the worst case. Nothing here needs
//     support at LEAN 30; asserted below for any LEAN_DEG.
USBC_SHROUD_PLUG_GAP = 0.3;    // step plane behind the receptacle's mating face, mm
USBC_SHROUD_BZ0 = USBC_MATING_BZ + USBC_SHROUD_PLUG_GAP;   // 2.8: step plane
USBC_SHROUD_BZ1 = USBC_SHROUD_BZ0 + USBC_SHROUD_DEPTH;     // 4.3: collar's inner end
USBC_SHROUD_WALL = 1.2;        // block wall round the plug opening (3 perimeters at 0.4)
USBC_SHELL_CORNER_R = 0;       // J401 shell outline corner radius: ASSUMED square, see above
USBC_COLLAR_W = USBC_SHELL_W + 2 * USBC_SHROUD_CLEARANCE;  // 10.0
USBC_COLLAR_H = USBC_SHELL_H + 2 * USBC_SHROUD_CLEARANCE;  // 4.2
USBC_COLLAR_R = USBC_SHELL_CORNER_R + USBC_SHROUD_CLEARANCE; // 0.5: concentric with the shell's corners
USBC_DRAFT = max(0, FACET_PRINT_MIN - LEAN_DEG);           // 15 deg
USBC_DRAFT_T = tan(USBC_DRAFT);
USBC_OPEN_Q0 = USBC_QFACE - USBC_CUTOUT_H / 2;             // 11.05: plug opening floor
USBC_OPEN_Q1 = USBC_QFACE + USBC_CUTOUT_H / 2;             // 20.95: ...ceiling at the outer face
USBC_COLLAR_Q0 = USBC_QFACE - USBC_COLLAR_H / 2;           // 13.9
// Block: X and top flat, underside drafted (WALL below the opening's floor at the step plane).
USBC_BLOCK_X0 = USBC_PFACE - USBC_CUTOUT_W / 2 - USBC_SHROUD_WALL;
USBC_BLOCK_X1 = USBC_PFACE + USBC_CUTOUT_W / 2 + USBC_SHROUD_WALL;
USBC_BLOCK_Q1 = USBC_OPEN_Q1 + USBC_SHROUD_BZ0 * USBC_DRAFT_T + USBC_SHROUD_WALL;  // 22.90
function usbc_block_q0(bz) = USBC_OPEN_Q0 - USBC_SHROUD_WALL + (bz - USBC_SHROUD_BZ0) * USBC_DRAFT_T;
// World-up component of the face normals (n_y, see "Faceted rear face").
USBC_DRAFTED_NY = -cos(USBC_DRAFT) * cos(LEAN_DEG) + sin(USBC_DRAFT) * sin(LEAN_DEG);  // -0.71: ceilings, block underside
USBC_STEP_NY = -sin(LEAN_DEG);                                                         // -0.5: step face, opening walls
// Clearances, real geometry: collar to the shell's flat sides and, at the
// corners, between the concentric corner arcs.
USBC_COLLAR_CLR = min((USBC_COLLAR_W - USBC_SHELL_W) / 2, (USBC_COLLAR_H - USBC_SHELL_H) / 2,
                      USBC_COLLAR_R - USBC_SHELL_CORNER_R);
USBC_STEP_W = min((USBC_CUTOUT_W - USBC_COLLAR_W) / 2, (USBC_CUTOUT_H - USBC_COLLAR_H) / 2);  // 2.85: step round the collar
USBC_PLUG_CLR = min((USBC_CUTOUT_W - USBC_PLUG_OVERMOULD_W) / 2, (USBC_CUTOUT_H - USBC_PLUG_OVERMOULD_H) / 2);  // 1.675
USBC_COLLAR_TO_PCB = BACK_WALL_T + REAR_CLEARANCE - USBC_SHROUD_BZ1;    // 4.7
// Least plan distance from the block to a boss.
function rect_dist(p, x0, x1, q0, q1) = norm([max(x0 - p[0], 0, p[0] - x1), max(q0 - p[1], 0, p[1] - q1)]);
USBC_BLOCK_BOSS_MARGIN = min([ for (i = [0 : len(PCB_MOUNT_HOLES_FACE) - 1])
    rect_dist(PCB_MOUNT_HOLES_FACE[i], USBC_BLOCK_X0, USBC_BLOCK_X1, usbc_block_q0(BACK_WALL_T), USBC_BLOCK_Q1)
    - ((i == 3) ? BOSS_OD_H4 : BOSS_OD) / 2 ]);
// Area a straight-in view sees past the shell into the cavity.
function rr_area(w, h, r) = w * h - (4 - PI) * r * r;
USBC_VIEW_OPEN_W0 = rr_area(USBC_CUTOUT_W0, USBC_CUTOUT_H0, USBC_CUTOUT_R) - USBC_SHELL_W * USBC_SHELL_H;  // ~68 before pilink-ipr
USBC_VIEW_OPEN = (USBC_SHROUD ? rr_area(USBC_COLLAR_W, USBC_COLLAR_H, USBC_COLLAR_R)
                              : rr_area(USBC_CUTOUT_W, USBC_CUTOUT_H, USBC_CUTOUT_R)) - USBC_SHELL_W * USBC_SHELL_H;
assert(USBC_PLUG_CLR >= 0.4, str("USB-C opening leaves a max-spec plug overmould only ", USBC_PLUG_CLR, "mm per side"));
if (USBC_SHROUD) {
    assert(USBC_COLLAR_CLR >= 0.3, str("USB-C shroud collar only ", USBC_COLLAR_CLR, "mm from J401's shell"));
    assert(USBC_SHROUD_BZ0 - USBC_MATING_BZ >= 0.2, "USB-C shroud step not behind J401's mating face: it would stop the plug's overmould");
    assert(USBC_SHROUD_BZ0 >= BACK_WALL_T, "USB-C shroud step inside the back wall");
    assert(USBC_STEP_W >= 1.0, "USB-C collar barely smaller than the plug opening: it hides nothing");
    assert(USBC_COLLAR_TO_PCB >= 2.0, "USB-C collar reaches down J401 to within 2mm of the PCB (pads / peg tabs)");
    assert(USBC_BLOCK_X0 >= WALL_T + 1 && USBC_BLOCK_X1 <= FACE_W - WALL_T - 1 && usbc_block_q0(BACK_WALL_T) >= WALL_T + 1
           && USBC_BLOCK_Q1 <= FACE_H - WALL_T - 1, "USB-C shroud block runs into a side / bottom / top wall");
    assert(USBC_BLOCK_BOSS_MARGIN >= 1.0, str("USB-C shroud block within 1mm (", USBC_BLOCK_BOSS_MARGIN, ") of a boss"));
    assert(facet_down_tilt(USBC_DRAFTED_NY) >= FACET_PRINT_MIN - 1e-6,
           str("USB-C shroud ceilings / underside need support at LEAN_DEG ", LEAN_DEG));
    assert(facet_down_tilt(USBC_STEP_NY) >= FACET_PRINT_MIN - 1e-6, str("USB-C shroud step face needs support at LEAN_DEG ", LEAN_DEG));
}
echo(USBC_SHROUD
    ? str("[pilink-ipr] USB-C shroud: opening ", USBC_CUTOUT_W, " x ", USBC_CUTOUT_H, " (overmould clearance ", USBC_PLUG_CLR,
          "/side) to the step at bz ", USBC_SHROUD_BZ0, " (mating face ", USBC_MATING_BZ, "), collar ", USBC_COLLAR_W, " x ",
          USBC_COLLAR_H, " R", USBC_COLLAR_R, " to bz ", USBC_SHROUD_BZ1, " (shell clearance ", USBC_COLLAR_CLR, ", ",
          USBC_COLLAR_TO_PCB, " above the PCB), block X ", USBC_BLOCK_X0, "..", USBC_BLOCK_X1, " Q ", usbc_block_q0(BACK_WALL_T),
          "..", USBC_BLOCK_Q1, " (boss margin ", USBC_BLOCK_BOSS_MARGIN, "); straight-in view into the cavity ", USBC_VIEW_OPEN,
          " mm2 (was ", USBC_VIEW_OPEN_W0, "), blocked beyond ", atan(USBC_SHROUD_CLEARANCE / USBC_SHROUD_DEPTH),
          " deg off axis; print: draft ", USBC_DRAFT, " -> ceilings/underside ", facet_down_tilt(USBC_DRAFTED_NY),
          " deg, step ", facet_down_tilt(USBC_STEP_NY), " deg from horizontal")
    : str("[pilink-ipr] USB-C shroud OFF: opening ", USBC_CUTOUT_W, " x ", USBC_CUTOUT_H, " straight into the cavity; view into it ",
          USBC_VIEW_OPEN, " mm2"));

// A drafted prism, exact (no hull end slabs, so no undrafted sliver at an
// end): from depth bz_a to bz_b, cross-section a rounded rect w wide (left
// edge x0, corner radius r; r = 0 gives a plain rectangle) between q_lo(bz)
// and q_hi(bz), each linear in bz between the given end values. As a
// polyhedron of the two end rings joined face to face.
function rr_ring(w, h, r, n = 12) = r <= 0 ? [[0, 0], [w, 0], [w, h], [0, h]] :
    [ for (k = [0 : 3]) let(c = [[w - r, r], [w - r, h - r], [r, h - r], [r, r]][k])
        for (i = [0 : n]) let(a = -90 + 90 * k + 90 * i / n) c + r * [cos(a), sin(a)] ];
module drafted_prism(x0, w, r, bz_a, q_lo_a, q_hi_a, bz_b, q_lo_b, q_hi_b) {
    ra = rr_ring(w, q_hi_a - q_lo_a, r);
    rb = rr_ring(w, q_hi_b - q_lo_b, r);
    n = len(ra);
    pts = concat([ for (p = ra) [x0 + p[0], q_lo_a + p[1], bz_a] ],
                 [ for (p = rb) [x0 + p[0], q_lo_b + p[1], bz_b] ]);
    polyhedron(points = pts, faces = concat(
        [[ for (i = [0 : n - 1]) i ]],                     // bz_a end (normal -bz)
        [[ for (i = [n - 1 : -1 : 0]) n + i ]],            // bz_b end (normal +bz)
        [ for (i = [0 : n - 1]) [i, n + i, n + (i + 1) % n, (i + 1) % n] ]), convexity = 2);
}
// Plug opening or collar hole centred on J401 in X, floor at q0, h tall at
// bz_ref, its ceiling rising USBC_DRAFT_T per mm of bz.
module usbc_drafted_hole(w, h, r, q0, bz_ref, bz_a, bz_b) {
    drafted_prism(USBC_PFACE - w/2, w, r,
                  bz_a, q0, q0 + h + (bz_a - bz_ref) * USBC_DRAFT_T,
                  bz_b, q0, q0 + h + (bz_b - bz_ref) * USBC_DRAFT_T);
}

// The solid round the opening, on the back wall's inner face (buried 0.5
// into the wall) down to the collar's inner end.
module usbc_shroud_solid() {
    if (USBC_SHROUD)
        drafted_prism(USBC_BLOCK_X0, USBC_BLOCK_X1 - USBC_BLOCK_X0, 0,
                      BACK_WALL_T - 0.5, usbc_block_q0(BACK_WALL_T - 0.5), USBC_BLOCK_Q1,
                      USBC_SHROUD_BZ1, usbc_block_q0(USBC_SHROUD_BZ1), USBC_BLOCK_Q1);
}

// pilink-9i4: the J401 boss pad (and its cable-vs-table clamp) is gone; the
// 7.0mm cavity holds the connector entirely inside the shell.
// pilink-ipr: the plug opening (drafted ceiling, see "USB-C shroud") down to
// the step plane, then the collar hole on into the cavity; without the shroud
// the opening runs on into the cavity.
module usbc_cutout() {
    usbc_drafted_hole(USBC_CUTOUT_W, USBC_CUTOUT_H, USBC_CUTOUT_R, USBC_OPEN_Q0, 0,
                      -USBC_BOSS_RISE - 0.5, USBC_SHROUD ? USBC_SHROUD_BZ0 : BACK_WALL_T + 0.5);
    if (USBC_SHROUD)
        usbc_drafted_hole(USBC_COLLAR_W, USBC_COLLAR_H, USBC_COLLAR_R, USBC_COLLAR_Q0, USBC_SHROUD_BZ0,
                          USBC_SHROUD_BZ0 - 0.5, USBC_SHROUD_BZ1 + 0.5);
}

// pilink-6lz: relief in the top wall so the Ø1.13 pigtail can cross the PCB
// plane above the board's (now 1.0mm) top-edge gap; see common.scad. Face-frame
// Z maps to local bz = BODY_T - Z.
module pigtail_notch_cutout() {
    translate([PIGTAIL_NOTCH_X0, FACE_H - WALL_T - 0.01, BODY_T - PIGTAIL_NOTCH_Z1])
        cube([PIGTAIL_NOTCH_X1 - PIGTAIL_NOTCH_X0, PIGTAIL_NOTCH_DEPTH + 0.01,
              BACK_SHELL_DEPTH + 1 - (BODY_T - PIGTAIL_NOTCH_Z1)]);
}

// The open cavity, as its own module so the fins can be clipped against it
// (same box back_shell_shell() subtracts).
module back_shell_cavity() {
    translate([WALL_T, WALL_T, WALL_T])
        cube([FACE_W - 2*WALL_T, FACE_H - 2*WALL_T, BACK_SHELL_DEPTH]);
}

module back_shell_local() {
    difference() {
        union() {
            back_shell_shell();
            pcb_mount_boss_solids();
            bottom_fill();   // pilink-8hx.11, see "Bottom fill" below
            usbc_shroud_solid();   // pilink-ipr, see "USB-C shroud"
        }
        usbc_cutout();
        pigtail_notch_cutout();
        pcb_mount_screw_holes();
        seam_rabbet();
        if (FACETED_CORNER_ENABLED)
            rear_facet_cuts();   // pilink-4pk: rear-face bevel + top rear corner facets
        if (REAR_FLAT_ON)
            rear_edge_flat_cut();   // pilink-72x: bed-parallel flat on the bottom-rear edge
    }
}

// =====================================================================
// Rear fin stand (pilink-s98, world frame)
// =====================================================================
// Replaces the glued two-leg A-frame (pilink-8jy) and the base strip with
// its feet and ballast pocket. User design, 2026-11-17: two flat triangular
// fins behind the body at the old base-strip feet positions (FACE_W/2 +/-
// FIN_OFFSET_X), hidden behind the body in the straight-on front view, each
// with rubber-foot pads; fin bottoms FLOAT_GAP below the body's lowest edge.
//
// TWO pads per fin, front and rear (four feet; user decision 2026-11-17).
// The brief said "a foot pad per fin"; one pad per fin is two contact points
// in total, i.e. a line, and the body tips over it front-to-back
// (statically unstable at any lean). The minimum stable stance on two fins
// is a pad at each end of each fin's bottom edge, giving a FOOT_DIA-wide
// rectangle of contact under the four feet.
//
// Form (user review 2026-11-17: the pads must come out of the fins, not off
// the bottom plate, and read as the fins' own ends, not bolted on):
//   - Each fin is the convex hull of thin horizontal discs (Ø FIN_T) on its
//     side-view outline, so it is FIN_T thick with a FLAT bottom (it prints
//     on it) and half-round ends / rounded hypotenuse edge.
//   - Its bottom edge runs from the rear foot's centre forward to the front
//     foot's centre. Both ends are upright half-rounds of radius FIN_T/2
//     centred on the foot axes.
//   - The foot pads grow out of the fin's bottom edge as one form (user
//     review 2026-11-17: the disc-and-neck pads read as stuck-on knobs). The
//     section is an ogee -- short upright side, convex round, concave fillet
//     tangent into the fin face -- with no flat disc lip; FOOT_STYLE picks the
//     plan shape (round boss / flare along the fin / full-length runner), see
//     foot_form() below.
//   - Rear: the fin rises from the pad as a short upright heel (HEEL_H, the
//     pad height), then rolls over an arc of radius FIN_TIP_R into
//     the hypotenuse (no acute tip, no step at the pad's edge).
//   - Front (user decision 2026-11-17, LEAN 25; superseded by pilink-dfr,
//     2026-12-09, FRONT_FOOT_OFFSET 6, see below): the front pads sat wholly
//     behind the body's rear-bottom edge, under the fins, their discs' front
//     edges flush with that edge (FRONT_FOOT_OFFSET 0). At LEAN 25 the CoG was
//     ~2.7mm behind the edge, so the rubber feet's front edges (Z -1.4) were
//     ~1.4mm ahead of it (~3.3mm counting the fins' own mass); a printed
//     sample then tipped forward too easily (pilink-8hx.10). At LEAN 30 the
//     CoG is ~5.4mm behind the edge: front margin ~4.0mm (~5.7mm with the
//     fins), check_fit.sh 2026-12-02; pilink-8hx.11's bottom fill puts ~1.5 g
//     ahead of the edge and trims that to ~5.2mm / 3.8mm (5.5mm with the
//     fins). At LEAN <= ~22.5 the same pads tip
//     forward and the assert below stops the render; FRONT_FOOT_OFFSET > 0
//     then pushes them forward, the fin's toe running on under the bottom
//     wall (embedded in it) to the pad's front edge.
//   - pilink-dfr (user decision 2026-12-09): FRONT_FOOT_OFFSET 6, the pad's
//     front edge 6mm ahead of the rear-bottom edge, for ~3x the forward
//     tip-over margin. The toe used to stop at the front foot's centre, so
//     with the pad pushed forward the rail stuck out FOOT_PAD_D/2 - FIN_T/2
//     ahead of the fin's upright front end, leaving a notch between the
//     rail's top, that end and the bottom wall. The toe vertices now sit at
//     FIN_TOE_Z, their discs' front edges FOOT_HIDE behind the pad's front
//     edge: the fin's front is one upright face from the rail's front up
//     into the bottom wall. FOOT_HIDE (not 0) keeps that face from lying
//     tangent to the rail's upright front, which would leave coincident
//     surfaces for CGAL; the 0.05mm step it leaves at the rail's top is
//     below a print's resolution. For FRONT_FOOT_OFFSET <= 0 the toe
//     vertices are inside the hull of the others and change nothing: the
//     fin's bottom still reaches Z 0 (next point) and the front edge leans
//     forward from there into the walls' corner, not back to the pad, which
//     would overhang beyond 45 deg at -10.
//   - The fin's front edge runs SOLID from the front pad's neck up into the
//     body (user review 2026-11-17: no notch between the neck, the fin and
//     the back plate). Two extra hull vertices do it: one on the fin bottom
//     whose disc's front edge reaches the rear-bottom edge (Z 0), and one at
//     the embedded corner of the two walls, so the hull fills the wedge
//     between the vertical neck and the back plate leaning away above it.
//   - pilink-o9t (RAIL_OVERHANG, default 0 = all of the above unchanged): the
//     fins read as solidly bolted on, the user wanted a floating look. The
//     part a viewer sees planting into the case is the upright at the front
//     (the hypotenuse panel is behind the body), so that upright moves back
//     RAIL_OVERHANG while the runner and the front pad stay put: the rail
//     reaches forward under the body on its own, with daylight between it
//     and the body, and turns up into the fin behind a small concave fillet.
//     Past RAIL_OVERHANG ~6 (LEAN 30, FRONT_FOOT_OFFSET 6) the upright is
//     behind the rear-bottom edge and rises into the back wall instead, the
//     wedge fill up to the walls' corner goes, and the fin's joint to the
//     body shortens by 1 / sin(LEAN_DEG) per mm (FIN_JOINT_LEN, echoed).
//   - Fin edges against the walls are embedded FIN_EMBED, deep enough that
//     their rounding stays inside the wall (the part outside is full FIN_T);
//     whatever the hull puts inside the cavity is clipped away.

FIN_EMBED   = (FIN_T/2) / cos(LEAN_DEG) + 0.05;  // ~1.6: the disc rounding's reach along the wall normal, + 0.05
FOOT_RECESS_D = FOOT_DIA + FOOT_RECESS_CLEARANCE;          // centring recess diameter
FOOT_PAD_D  = FOOT_RECESS_D + 2*FOOT_PAD_RIM;              // pad disc diameter
FOOT_PAD_E  = (FOOT_PAD_D - FIN_T) / 2;                    // pad overhang beyond each fin face
FOOT_FILLET_R = FOOT_PAD_E - FOOT_PAD_ROUND;               // concave fillet radius, convex round -> fin face
HEEL_H      = FOOT_PAD_T + FOOT_PAD_E;                     // pad height where its fillet meets the fin
FOOT_HIDE   = 0.05;                                        // how far the pad's top ring / the fin's toe sit inside each other (see foot_section(), FIN_TOE_Z)
FRONT_FOOT_Z = FRONT_FOOT_OFFSET - FOOT_PAD_D/2;           // front foot centre, world Z (datum = rear-bottom edge; 0 offset = pad flush behind it)
FIN_TOE_Z   = FRONT_FOOT_OFFSET - FIN_T/2 - FOOT_HIDE;     // toe vertices: disc front edge FOOT_HIDE behind the pad's front edge (pilink-dfr)
REAR_FOOT_Z  = -FIN_REACH;                                 // rear foot centre, world Z
FIN_BOTTOM_Y = -FLOAT_GAP;                                 // fin bottom / pad underside, world Y
FIN_X = [FACE_W/2 - FIN_OFFSET_X, FACE_W/2 + FIN_OFFSET_X]; // fin mid-planes, world X

// local (Qface, bz) -> world (Y, Z): the rotate([-LEAN_DEG,0,0]) above.
function w_y(q, bz) = q*cos(LEAN_DEG) + bz*sin(LEAN_DEG);
function w_z(q, bz) = -q*sin(LEAN_DEG) + bz*cos(LEAN_DEG);

FIN_TOP_Y = w_y(FIN_TOP_Q, FIN_EMBED);   // top corner (hull vertex, inside the back wall)
FIN_TOP_Z = w_z(FIN_TOP_Q, FIN_EMBED);
BODY_TOP_Y = w_y(FACE_H, 0);             // back-top edge: lowest point of the top of the silhouette

// Toe top: where the vertical front end (at FIN_TOE_Z, flush with the pad's
// front edge) meets the embed line in the bottom wall -- or in the back wall,
// for a pad behind the corner (small/negative FRONT_FOOT_OFFSET).
// pilink-o9t: the upright is at FIN_POST_Z = FIN_TOE_Z - RAIL_OVERHANG (the
// same point at 0), so its top is found for any Z.
FIN_CORNER_Z = w_z(FIN_EMBED, FIN_EMBED);
FIN_CORNER_Y = w_y(FIN_EMBED, FIN_EMBED);
function fin_upright_top(z) = z >= FIN_CORNER_Z
    ? [z, w_y(FIN_EMBED, (z + FIN_EMBED*sin(LEAN_DEG)) / cos(LEAN_DEG))]
    : [z, w_y((FIN_EMBED*cos(LEAN_DEG) - z) / sin(LEAN_DEG), FIN_EMBED)];
FIN_POST_Z   = FIN_TOE_Z - RAIL_OVERHANG;      // the fin's front upright at the rail's top (hull vertex Z; its face is FIN_T/2 ahead)
FIN_CREST_Y = FIN_BOTTOM_Y + HEEL_H;           // the rail's top (the runner's top ring)

// pilink-o9t: raked root (ROOT_RAKE, ROOT_RAKE_STYLE). The upright's face
// leans forward above the rail's top, so it meets the walls lower down: a
// longer fin-to-body joint (FIN_JOINT_LEN). The rail's top at
// [FIN_POST_Z, FIN_CREST_Y] stays the pivot in both styles, so the rail's
// free length there, the slot's opening at rail level and the cantilever
// carrying the front pad stay what RAIL_OVERHANG makes them.
//   straight: the vertex line leans ROOT_RAKE from vertical through the
//     pivot. Below it the line runs on back-down to the fin bottom, inside
//     the runner (pad-wide there), so the plate's hull stays convex and
//     nothing below the rail's top changes in view.
//   curved: the plate keeps its vertical upright, and a web ahead of it
//     (root_web()) carries the face along a circular arc, vertical at the
//     pivot and leaning ROOT_RAKE where it meets the body (ROOT_ARC_*).
// Either way ROOT_RAKE is the face's steepest lean, i.e. its print overhang.
// fin_front_z(y): the plate's front vertex line at height y; exactly
// FIN_POST_Z unless straight-raked.
ROOT_STRAIGHT = ROOT_RAKE > 0 && ROOT_RAKE_STYLE == "straight";
ROOT_CURVED   = ROOT_RAKE > 0 && ROOT_RAKE_STYLE == "curved";
ROOT_RAKE_T = ROOT_STRAIGHT ? tan(ROOT_RAKE) : 0;
function fin_front_z(y) = ROOT_STRAIGHT ? FIN_POST_Z + (y - FIN_CREST_Y) * ROOT_RAKE_T : FIN_POST_Z;
// Where the line through [z0, y0] with dZ/dY = t meets the embed lines, as
// local [Qface, bz]: the back wall's (bz = FIN_EMBED) when it passes behind
// the walls' embedded corner, else the bottom wall's (Qface = FIN_EMBED).
// For the upright (t 0) this is the point fin_upright_top() gives.
function embed_hit_qb(z0, y0, t) = z0 + (FIN_CORNER_Y - y0) * t < FIN_CORNER_Z
    ? [(FIN_EMBED*cos(LEAN_DEG) - z0 + (y0 - FIN_EMBED*sin(LEAN_DEG)) * t)
         / (sin(LEAN_DEG) + cos(LEAN_DEG) * t), FIN_EMBED]
    : [FIN_EMBED, (z0 + FIN_EMBED*sin(LEAN_DEG) + (FIN_EMBED*cos(LEAN_DEG) - y0) * t)
         / (cos(LEAN_DEG) - sin(LEAN_DEG) * t)];
FIN_POST_TOP_QB = embed_hit_qb(FIN_POST_Z, FIN_CREST_Y, ROOT_RAKE_T);
FIN_POST_TOP = ROOT_STRAIGHT
    ? [w_z(FIN_POST_TOP_QB[0], FIN_POST_TOP_QB[1]), w_y(FIN_POST_TOP_QB[0], FIN_POST_TOP_QB[1])]
    : fin_upright_top(FIN_POST_Z);             // = the toe top at RAIL_OVERHANG 0
FIN_POST_BOTTOM_Z = fin_front_z(FIN_BOTTOM_Y); // = FIN_POST_Z unless straight-raked

// pilink-o9t: floating rail. With RAIL_OVERHANG > 0 nothing of the fin plate
// lies ahead of FIN_POST_Z: the two hull points that carried its front edge
// into the walls' corner and to Z 0 on the bottom are pulled back to the
// upright when they would be ahead of it (FIN_FRONT_* below; at 0 they are the
// pilink-s98 points, untouched, so the default renders the same CSG). The
// runner (foot_form) is not changed: it still runs the full length to the
// front pad, and ahead of the upright it carries the front pad on its own.
// Its top there is the runner's top ring, FIN_T - 2 FOOT_HIDE wide at
// FIN_CREST_Y (HEEL_H above the bottom). Where the rail meets the upright a
// concave fillet of radius RAIL_ROOT_R (rail_root_fillet()) rounds the
// inside corner: the root of the cantilever carries the front foot's whole
// reaction as a bending moment, and a sharp corner is where a crack would
// start. The fillet stays small enough to leave half the daylight between
// the rail and the body open at the upright (RAIL_ROOT_WINDOW).
// (ROOT_RAKE: the same, against the raked line at the corner's / the
// bottom's height.)
FIN_FRONT_CORNER_Z = RAIL_OVERHANG > 0 ? min(FIN_CORNER_Z, fin_front_z(FIN_CORNER_Y)) : FIN_CORNER_Z;
FIN_FRONT_BOTTOM_Z = RAIL_OVERHANG > 0 ? min(-FIN_T/2, FIN_POST_BOTTOM_Z) : -FIN_T/2;
// Lowest point of the body's outline at world Z (the sharp rear-bottom edge;
// REAR_EDGE_FLAT_W's flat only raises it): bottom wall ahead of Z 0, back wall behind.
function body_low_y(z) = z >= 0 ? z * tan(LEAN_DEG) : -z / tan(LEAN_DEG);
RAIL_ROOT_WINDOW = body_low_y(FIN_POST_Z + FIN_T/2) - FIN_CREST_Y;   // daylight above the rail at the upright's face
// ROOT_RAKE: where the face (FIN_T/2 ahead of the vertex line) meets the
// body's outline (the same sharp-edge outline as body_low_y).
ROOT_FACE_Z0 = FIN_POST_Z + FIN_T/2;           // the face at the rail's top
//   straight: on the back wall if that hit is above the rear-bottom edge.
ROOT_FACE_HIT_Y_BACK = (FIN_CREST_Y * ROOT_RAKE_T - ROOT_FACE_Z0) / (ROOT_RAKE_T + tan(LEAN_DEG));
//   curved: the face's arc, Z = ROOT_FACE_Z0 + R (1 - cos a), Y = FIN_CREST_Y
//   + R sin a, meets the outline at a = ROOT_RAKE; solve for R against the
//   back wall, else the bottom wall. ROOT_ARC_END: that point on the vertex
//   arc, from where its tangent runs on into the wall to the embed line.
ROOT_ARC_RB = ROOT_CURVED ? (-ROOT_FACE_Z0 - FIN_CREST_Y * tan(LEAN_DEG))
                            / (1 - cos(ROOT_RAKE) + tan(LEAN_DEG) * sin(ROOT_RAKE)) : 0;
ROOT_ARC_R = !ROOT_CURVED ? 0
    : FIN_CREST_Y + ROOT_ARC_RB * sin(ROOT_RAKE) >= 0 ? ROOT_ARC_RB
    : (FIN_CREST_Y / tan(LEAN_DEG) - ROOT_FACE_Z0) / (1 - cos(ROOT_RAKE) - sin(ROOT_RAKE) / tan(LEAN_DEG));
ROOT_ARC_N = 12;   // arc segments
function root_arc(a) = [FIN_POST_Z + ROOT_ARC_R * (1 - cos(a)), FIN_CREST_Y + ROOT_ARC_R * sin(a)];
ROOT_ARC_END = root_arc(ROOT_RAKE);
ROOT_ARC_TOP_QB = embed_hit_qb(ROOT_ARC_END[0], ROOT_ARC_END[1], tan(ROOT_RAKE));
ROOT_TOP_QB = ROOT_CURVED ? ROOT_ARC_TOP_QB : FIN_POST_TOP_QB;   // the joint's lower end
// The slot's height at the upright: from the rail's top up the face to the
// body. = RAIL_ROOT_WINDOW at ROOT_RAKE 0.
ROOT_FACE_WINDOW = ROOT_CURVED ? ROOT_ARC_R * sin(ROOT_RAKE)
    : (ROOT_STRAIGHT
       ? (ROOT_FACE_HIT_Y_BACK >= 0 ? ROOT_FACE_HIT_Y_BACK
          : (ROOT_FACE_Z0 - FIN_CREST_Y * ROOT_RAKE_T) * tan(LEAN_DEG) / (1 - ROOT_RAKE_T * tan(LEAN_DEG)))
       : body_low_y(ROOT_FACE_Z0)) - FIN_CREST_Y;
// ...and how far forward it gets there (world Z of the face's top).
ROOT_FACE_HIT_Z = ROOT_CURVED ? ROOT_FACE_Z0 + ROOT_ARC_R * (1 - cos(ROOT_RAKE))
                              : ROOT_FACE_Z0 + ROOT_FACE_WINDOW * ROOT_RAKE_T;
RAIL_ROOT_R_MAX = 2.0;     // style choice: about the pad's own ogee radii (FOOT_PAD_ROUND 1.6, fillet 1.55)
// Upright or curved, the fillet's corner is 90 deg (the arc starts
// vertical) and r is kept to half the rail's free run and half the slot's
// height (curved: also a third of the arc's radius, so it stays a small
// round inside the big one). Straight-raked, the corner is 90 - ROOT_RAKE
// deg; its tangent points sit r / tan(half that) from the corner and are
// kept to half the rail's free run and half the face's free length.
RAIL_ROOT_TAN = tan((90 - ROOT_RAKE) / 2);
RAIL_ROOT_R = ROOT_STRAIGHT
    ? min(RAIL_ROOT_R_MAX, RAIL_OVERHANG / 2 * RAIL_ROOT_TAN, ROOT_FACE_WINDOW / cos(ROOT_RAKE) / 2 * RAIL_ROOT_TAN)
    : ROOT_CURVED
    ? min(RAIL_ROOT_R_MAX, RAIL_OVERHANG / 2, ROOT_FACE_WINDOW / 2, ROOT_ARC_R / 3)
    : min(RAIL_ROOT_R_MAX, RAIL_OVERHANG / 2, RAIL_ROOT_WINDOW / 2);
// The fin's joint to the body in side view: the embedded edge from the top
// corner down the back wall, plus along the bottom wall when the upright
// meets that. Shrinks fast once the upright is behind the body's rear-bottom
// edge (it then meets the back wall 1 / sin(LEAN_DEG) mm higher per mm);
// ROOT_RAKE brings its lower end back down.
FIN_JOINT_LEN = (FIN_TOP_Q - ROOT_TOP_QB[0]) + (ROOT_TOP_QB[1] - FIN_EMBED);

// Rear tip: arc centre, then the tangent from the top corner onto the arc.
HEEL_C = [REAR_FOOT_Z + FIN_TIP_R, FIN_BOTTOM_Y + HEEL_H];   // [Z, Y]
HEEL_D = [FIN_TOP_Z, FIN_TOP_Y] - HEEL_C;
HEEL_TANGENT_A = atan2(HEEL_D[1], HEEL_D[0]) + acos(FIN_TIP_R / norm(HEEL_D));  // arc runs 180 -> this
HEEL_ARC_N = 12;

// thinnest pad over the recess: at the recess edge, on the convex round (or the upright side if the round is outside the recess)
FOOT_PAD_OVER_RECESS = FOOT_PAD_T + (FOOT_RECESS_D/2 > FOOT_PAD_D/2 - FOOT_PAD_ROUND
    ? sqrt(pow(FOOT_PAD_ROUND, 2) - pow(FOOT_RECESS_D/2 - (FOOT_PAD_D/2 - FOOT_PAD_ROUND), 2))
    : FOOT_PAD_ROUND) - FOOT_RECESS_DEPTH;
assert(FOOT_PAD_OVER_RECESS >= 0.8, "foot pad too thin over its centring recess");
assert(FOOT_FILLET_R > 0, "FOOT_PAD_ROUND leaves no room for the fillet into the fin");
assert(FOOT_STYLE != "flare" || REAR_FOOT_Z + 2*FOOT_FLARE_LEN < FRONT_FOOT_Z, "flares from the two feet overlap");
assert(FOOT_PAD_D > FIN_T, "foot pad narrower than the fin");
assert(FIN_TOP_Q <= FACE_H - WALL_T, "fin top corner above the top wall");
assert(FIN_TOP_Y < BODY_TOP_Y, "fin top would show above the body in the front view");
assert(FIN_OFFSET_X + FOOT_PAD_D/2 <= FACE_W/2 - CORNER_R, "fin/pad would show beside the body in the front view");
assert(norm(HEEL_D) > FIN_TIP_R && HEEL_TANGENT_A < 180 && HEEL_C[0] < FIN_TOP_Z,
       "fin reach too short for its height / FIN_TIP_R too large: no rounded triangle");
assert(REAR_FOOT_Z + FOOT_PAD_D/2 < FRONT_FOOT_Z - FOOT_PAD_D/2, "front and rear pads overlap");
// pilink-o9t
assert(RAIL_OVERHANG >= 0, "RAIL_OVERHANG must be >= 0");
assert(RAIL_OVERHANG == 0 || FOOT_STYLE == "runner",
       "RAIL_OVERHANG needs FOOT_STYLE runner: boss/flare front pads have no rail to carry them ahead of the fin");
assert(RAIL_OVERHANG == 0 || (FIN_POST_TOP[1] <= FIN_TOP_Y - FIN_T && FIN_POST_BOTTOM_Z > HEEL_C[0]),
       "RAIL_OVERHANG moves the fin's upright up to its top corner: no fin left");
assert(RAIL_OVERHANG == 0 || RAIL_ROOT_WINDOW > 0, "rail top above the body at the fin's upright");
assert(ROOT_RAKE >= 0, "ROOT_RAKE must be >= 0");
assert(ROOT_RAKE_STYLE == "straight" || ROOT_RAKE_STYLE == "curved", "ROOT_RAKE_STYLE: straight or curved");
assert(ROOT_RAKE == 0 || RAIL_OVERHANG > 0,
       "ROOT_RAKE needs RAIL_OVERHANG > 0: with the upright on the pad's front edge there is no slot to rake into");
assert(ROOT_RAKE <= PRINT_MAX_OVERHANG,
       "ROOT_RAKE: the raked face overhangs the slot above the rail beyond PRINT_MAX_OVERHANG");
assert(ROOT_RAKE < 90 - LEAN_DEG, "ROOT_RAKE: the raked face no longer meets the bottom wall");
assert(ROOT_RAKE == 0 || ROOT_FACE_WINDOW > 0, "ROOT_RAKE: the raked face meets the body below the rail's top");
// With a small RAIL_OVERHANG the raked face meets the bottom wall, which
// rises forward, so it can run on past the pad's front edge: no rail left
// reaching ahead of the fin, the point of RAIL_OVERHANG.
assert(ROOT_RAKE == 0 || ROOT_FACE_HIT_Z <= FRONT_FOOT_OFFSET,
       "ROOT_RAKE: the raked face reaches ahead of the front pad (lower ROOT_RAKE or raise RAIL_OVERHANG)");
echo(str("[pilink-o9t] RAIL_OVERHANG ", RAIL_OVERHANG, ", ROOT_RAKE ", ROOT_RAKE,
         ROOT_RAKE > 0 ? str(" ", ROOT_RAKE_STYLE) : "",
         ": fin upright face at world Z ", FIN_POST_Z + FIN_T/2, " at the rail top",
         " (pad front ", FRONT_FOOT_OFFSET, "), meets the ", ROOT_TOP_QB[1] > FIN_EMBED ? "bottom" : "back",
         " wall; rail top Y ", FIN_CREST_Y, ", daylight above it at the upright ", ROOT_FACE_WINDOW,
         ", root fillet R ", RAIL_OVERHANG > 0 ? RAIL_ROOT_R : 0, ROOT_CURVED ? str(", face arc R ", ROOT_ARC_R) : "",
         "; fin-to-body joint (side view) ", FIN_JOINT_LEN, " mm"));

// Side-view hull vertices as [Z, Y].
function fin_vertices() = concat(
    [[FIN_TOP_Z, FIN_TOP_Y],              // top corner, inside the back wall
     FIN_POST_TOP,                        // toe top, inside the bottom wall above the pad's front edge (pilink-o9t: above the upright)
     [FIN_FRONT_CORNER_Z, FIN_CORNER_Y],  // the walls' embedded corner: fills up to the back plate
     [FIN_POST_BOTTOM_Z, FIN_BOTTOM_Y],   // toe bottom, disc front edge at the pad's front edge (less FOOT_HIDE; pilink-o9t: less RAIL_OVERHANG, and on the raked line)
     [FIN_FRONT_BOTTOM_Z, FIN_BOTTOM_Y],  // bottom, disc front edge at the rear-bottom edge (Z 0)
     [REAR_FOOT_Z,  FIN_BOTTOM_Y]],       // heel bottom, on the rear foot's axis
    [ for (i = [0 : HEEL_ARC_N]) let(a = 180 - i * (180 - HEEL_TANGENT_A) / HEEL_ARC_N)
        HEEL_C + FIN_TIP_R * [cos(a), sin(a)] ]   // heel top, rolling over into the hypotenuse
);

// A thin horizontal disc (Ø FIN_T) at world (x, y, z). Discs on the fin
// bottom sit on it (y up); the rest are centred.
module fin_disc(x, z, y) {
    translate([x, y, z]) rotate([-90, 0, 0])
        cylinder(h = 0.01, d = FIN_T, center = (y > FIN_BOTTOM_Y + 0.001), $fn = 48);  // $fn = the pad neck's, so the facets line up
}

module fin_plate(x) {
    hull() for (p = fin_vertices()) fin_disc(x, p[0], p[1]);
}

// pilink-o9t: concave fillet between the rail's top and the fin's upright,
// in the same Ø FIN_T disc language as the plate (its outline is the arc
// below, pushed FIN_T/2 forward like the plate's own front face). The arc is
// tangent to lines FOOT_HIDE inside the upright and the rail top, so it
// never lies on either surface; the region under it is a fan of convex
// hulls from a point inside both.
// ROOT_RAKE straight: the corner is 90 - ROOT_RAKE deg, so the arc runs over
// 90 + ROOT_RAKE deg, from the raked line (angle -ROOT_RAKE, measured as
// below) round to the rail top (90); its centre is r above the rail line,
// r / RAIL_ROOT_TAN ahead of the corner where the two inset lines cross.
// ROOT_RAKE curved: the fillet is tangent to the inset rail line and, from
// inside, to the face's arc grown by FOOT_HIDE (same centre, ROOT_ARC_R +
// FOOT_HIDE), so it runs from the rail round onto the arc, starting just
// short of vertical.
RAIL_ROOT_N = 8;   // arc segments
module rail_root_fillet(x) {
    if (RAIL_OVERHANG > 0 && RAIL_ROOT_R > 0) {
        r = RAIL_ROOT_R;
        h = FOOT_HIDE;
        dz = ROOT_CURVED ? sqrt(pow(ROOT_ARC_R + h - r, 2) - pow(r - h, 2)) : 0;
        o = ROOT_STRAIGHT                                                // arc centre [Z, Y]
            ? [fin_front_z(FIN_CREST_Y - h) - h / cos(ROOT_RAKE) + r / RAIL_ROOT_TAN, FIN_CREST_Y - h + r]
            : ROOT_CURVED
            ? [FIN_POST_Z + ROOT_ARC_R - dz, FIN_CREST_Y - h + r]
            : [FIN_POST_Z - FOOT_HIDE + r, FIN_CREST_Y - FOOT_HIDE + r];
        a0 = ROOT_STRAIGHT ? -ROOT_RAKE : ROOT_CURVED ? atan2(h - r, dz) : 0;   // start angle, at the face
        c = [fin_front_z(FIN_CREST_Y - 1) - 1, FIN_CREST_Y - 1];          // fan apex, inside the upright and the rail
        for (i = [0 : RAIL_ROOT_N - 1]) hull() {
            fin_disc(x, c[0], c[1]);
            for (k = [i, i + 1]) let(a = ROOT_RAKE > 0 ? a0 + k * (90 - a0) / RAIL_ROOT_N
                                                       : k * 90 / RAIL_ROOT_N)
                fin_disc(x, o[0] - r * cos(a), o[1] - r * sin(a));
        }
    }
}

// pilink-o9t, ROOT_RAKE curved: the web between the plate's vertical upright
// and the face's arc. A fan of convex hulls from the upright's top (on the
// embed line, inside the wall) over the vertex arc from the pivot to
// ROOT_ARC_END and on along its tangent to the embed line, all in the
// plate's Ø FIN_T disc language, so the web's front is the arc FIN_T/2
// ahead, like the plate's own front face.
module root_web(x) {
    if (ROOT_CURVED) {
        top = [w_z(ROOT_ARC_TOP_QB[0], ROOT_ARC_TOP_QB[1]), w_y(ROOT_ARC_TOP_QB[0], ROOT_ARC_TOP_QB[1])];
        pts = concat([ for (k = [0 : ROOT_ARC_N]) root_arc(k * ROOT_RAKE / ROOT_ARC_N) ], [top]);
        for (i = [0 : len(pts) - 2]) hull() {
            fin_disc(x, FIN_POST_TOP[0], FIN_POST_TOP[1]);
            fin_disc(x, pts[i][0], pts[i][1]);
            fin_disc(x, pts[i + 1][0], pts[i + 1][1]);
        }
    }
}

// ---------------------------------------------------------------------
// Foot pads (pilink-s98 foot-form exploration)
// ---------------------------------------------------------------------
// One section language for every style: a short upright outer side
// (FOOT_PAD_T), a convex round (FOOT_PAD_ROUND) and a concave fillet that runs
// tangent into the fin's face -- an ogee, no flat disc lip. Each pad is one
// polyhedron of stacked horizontal rings; ring k is the convex outline (hull)
// of a few circles on the fin's line, grown by the section's overhang at that
// height, so the pad's plan shape sets the style:
//   boss   -- one circle on the foot axis: a round bun.
//   flare  -- the foot circle plus a FIN_T circle FOOT_FLARE_LEN along the fin,
//             that distance shrinking with the overhang: the fin's bottom edge
//             widens into the pad, its ridge on the fin face the same ogee
//             stretched lengthwise.
//   runner -- the two foot circles: a pad-wide rail along the whole bottom.
// Every ring is inside the one below (the overhang only shrinks going up), so
// it prints upright on the fin bottoms without support. The top ring sits
// FOOT_HIDE inside the fin faces and so is buried in the fin plate.
FOOT_RING_N = 48;   // = the fin discs' $fn
// Section samples [overhang beyond the fin face, height above the fin bottom].
function foot_section() = concat(
    [[FOOT_PAD_E, 0], [FOOT_PAD_E, FOOT_PAD_T]],
    [ for (i = [1 : 8]) let(t = i * 90 / 8)
        [FOOT_PAD_E - FOOT_PAD_ROUND * (1 - cos(t)), FOOT_PAD_T + FOOT_PAD_ROUND * sin(t)] ],
    [ for (i = [1 : 10]) let(t = i * 90 / 10)
        [FOOT_FILLET_R * (1 - sin(t)) - FOOT_HIDE * i / 10, HEEL_H - FOOT_FILLET_R * cos(t)] ]
);
// (the fillet's last few hundredths lean into the fin, so the pad's top ring
// never shares an edge with the fin's own Ø FIN_T end discs)

// Support point of hull(circles [[z, r], ...]) on the line x, direction a (in X-Z).
function hull_pt(x, circles, a) =
    let(s = [ for (c = circles) c[0] * sin(a) + c[1] ], m = max(s),
        c = circles[search(m, s)[0]])
    [x + c[1] * cos(a), c[0] + c[1] * sin(a)];

// Plan circles of one ring, for overhang e (beyond the fin face) at foot z.
// dir = which way along the fin is "inward" (+1 = forward, for the rear foot).
// The front pad's rings slide forward as they shrink, keeping its front edge
// upright at the pad's front (FRONT_FOOT_Z + FOOT_PAD_D/2): above the fin
// bottom that edge is inside the body's rear-bottom corner, so the pad runs
// up into the corner instead of ending in a rim and a neck in front of it.
function foot_c(z, e) = z == FRONT_FOOT_Z ? z + FOOT_PAD_E - max(e, 0) : z;
function foot_circles(z, dir, e) =
    let(r = FIN_T/2 + e)
    FOOT_STYLE == "runner" ? [[REAR_FOOT_Z, r], [foot_c(FRONT_FOOT_Z, e), r]]
  : FOOT_STYLE == "flare"  ? [[foot_c(z, e), r], [z + dir * FOOT_FLARE_LEN * max(e, 0) / FOOT_PAD_E, FIN_T/2 - FOOT_HIDE]]
  :                          [[foot_c(z, e), r]];

module foot_form(x, z, dir) {
    sec = foot_section();
    K = len(sec);
    N = FOOT_RING_N;
    pts = [ for (k = [0 : K - 1]) for (j = [0 : N - 1])
        let(p = hull_pt(x, foot_circles(z, dir, sec[k][0]), (j + 0.5) * 360 / N))  // half a step off the fin discs' vertices
        [p[0], FIN_BOTTOM_Y + sec[k][1], p[1]] ];
    faces = concat(
        [[ for (j = [N - 1 : -1 : 0]) j ]],                              // bottom
        [[ for (j = [0 : N - 1]) (K - 1) * N + j ]],                     // top
        // sides as triangles: the quads between rings are not planar
        [ for (k = [0 : K - 2]) for (j = [0 : N - 1]) for (t = [0, 1])
            t == 0 ? [k*N + j, k*N + (j + 1) % N, (k + 1)*N + (j + 1) % N]
                   : [k*N + j, (k + 1)*N + (j + 1) % N, (k + 1)*N + j] ]
    );
    polyhedron(points = pts, faces = faces, convexity = 4);
}

module foot_pads(x) {
    if (FOOT_STYLE == "runner") foot_form(x, FRONT_FOOT_Z, 1);
    else {
        foot_form(x, FRONT_FOOT_Z, -1);
        foot_form(x, REAR_FOOT_Z, 1);
    }
}

module foot_recess(x, z) {
    translate([x, FIN_BOTTOM_Y - 0.1, z])
        rotate([-90, 0, 0])
            cylinder(h = FOOT_RECESS_DEPTH + 0.1, d = FOOT_RECESS_D, $fn = 48);
}

module foot_recesses() {
    for (x = FIN_X, z = [FRONT_FOOT_Z, REAR_FOOT_Z]) foot_recess(x, z);
}

// The front shell's zone (local bz >= BACK_SHELL_DEPTH), grown by
// FRONT_SHELL_CLEARANCE down below its bottom face and back past the joint
// plane. A front pad pushed far forward (FRONT_FOOT_OFFSET >~ 11 at LEAN 15)
// puts its fillet under the front shell; this keeps a gap between the pad and
// the front shell instead of a near-touch or an edge contact at the joint.
// Since pilink-dfr the fin's toe runs to the pad's front edge, so at LEAN 30
// past FRONT_FOOT_OFFSET ~8.8 the toe's top also reaches under the front
// shell and is cut back here to 0.4mm below it.
// Only fin/pad material is removed: the shell itself is unioned separately.
FRONT_SHELL_CLEARANCE = 0.4;
module front_shell_zone() {
    translate([-1, -FRONT_SHELL_CLEARANCE, BACK_SHELL_DEPTH - FRONT_SHELL_CLEARANCE])
        cube([FACE_W + 2, FACE_H + FRONT_SHELL_CLEARANCE + 1, BODY_T]);
}

// Fins + pads, clipped so nothing reaches into the cavity, the USB-C
// opening, a screw hole / counterbore, the seam rabbet or the front shell,
// whatever the parameters (the hull fills between the embed lines inside the
// walls, and the front pad's neck rises into the bottom wall).
module fins() {
    difference() {
        union() {
            for (x = FIN_X) {
                fin_plate(x);
                foot_pads(x);
                rail_root_fillet(x);   // pilink-o9t: nothing at RAIL_OVERHANG 0
                root_web(x);           // pilink-o9t: nothing unless ROOT_RAKE_STYLE curved
            }
        }
        rotate([-LEAN_DEG, 0, 0]) {
            back_shell_cavity();
            usbc_cutout();
            pcb_mount_screw_holes();
            seam_rabbet();
            front_shell_zone();
        }
    }
}

// pilink-8hx.7: the screws go in from the back, so a hex key / driver needs a
// straight run back along each screw axis. A fin blocks that if it passes
// within (pad half-width + CBORE_D/2 + DRIVER_MARGIN) of the axis in X while
// reaching up to the hole: above the fin's top corner the axis is clear (the
// hypotenuse falls away faster than the axis does, which runs LEAN_DEG down).
// check_fit.py checks a CBORE_D corridor 60mm back against the fin mesh too.
DRIVER_MARGIN = 1.0;
for (i = [0 : len(PCB_MOUNT_HOLES_FACE) - 1]) {
    p = PCB_MOUNT_HOLES_FACE[i];
    clear_x = min([ for (x = FIN_X) abs(p[0] - x) ]) >= max(FIN_T, FOOT_PAD_D)/2 + CBORE_D/2 + DRIVER_MARGIN;
    clear_q = p[1] - CBORE_D/2 >= FIN_TOP_Q + FIN_T/2 + DRIVER_MARGIN;
    assert(clear_x || clear_q, str("a fin blocks screw access to mounting hole H", i + 1));
}
// Counterbore and clearance hole vs the boss (pilink-8hx.7).
assert(CBORE_DEPTH > BACK_WALL_T && CBORE_DEPTH < BACK_WALL_T + REAR_CLEARANCE - 3,
       "screw head must seat inside the boss, with >= 3mm of boss under it");
assert(CBORE_D > SCREW_HEAD_D + 0.2 && CBORE_D <= BOSS_OD - 2*1.2, "counterbore vs head / boss wall");
assert(SCREW_CLEARANCE_D > SCREW_D && SCREW_CLEARANCE_D < SCREW_HEAD_D - 0.6, "screw clearance hole vs shank / head bearing");
echo(str("[pilink-8hx.7] back: counterbore d", CBORE_D, " x ", CBORE_DEPTH, " (head seat Z ", SCREW_SEAT_Z,
         "), clearance d", SCREW_CLEARANCE_D, ", rim gap ", SEAM_GAP, ", rabbet rim ", RABBET_RIM_T,
         " from bz ", RABBET_BZ0));

// =====================================================================
// Bottom fill: print the bottom wall without support (pilink-8hx.11)
// =====================================================================
// OFF BY DEFAULT since pilink-72x (BOTTOM_FILL false, user decision
// 2026-12-08): at FLOAT_GAP 6 the fill is an 11.2mm-tall, 123.5mm-wide 45 deg
// ramp under the body, and the user chose slicer support plus the
// bed-parallel flat below ("Bottom-rear edge flat") over restyling it. The
// fill stays selectable; the description below is how it works when on.
//
// The part prints upright on the fin bottoms, as it stands. The bottom wall's
// underside (local Qface = 0) then rises off the bed from the rear-bottom edge
// at LEAN_DEG from horizontal (30 deg: a 60 deg overhang, past the ~45 deg FDM
// rule) to the rim's bottom edge, w_y(0, BACK_RIM_BZ) = 5.2mm up and
// w_z(0, BACK_RIM_BZ) = 9.0mm forward at LEAN 30. Slicer support under that
// 0..5.2mm wedge printed badly (user test print, 2026-12-02). No reshaping of
// the wall itself can fix it: the rim edge is 9.0mm forward of the bed contact
// but only 5.2mm up, so it is out of reach of any 45 deg face from the
// rear-bottom edge. Material has to come up from the bed.
//
// The fill is that material: a solid prism under the bottom wall, across the
// wall's flat width (X CORNER_R .. FACE_W - CORNER_R, where the corner rounds
// start), whose side-view section (world Z, Y) is
//   - flat on the bed (FIN_BOTTOM_Y) from FILL_REAR_Z to FILL_FRONT_Z;
//   - in front, a chamfer at FILL_ANGLE from horizontal up to the rim's bottom
//     edge, so the whole underside forward of the bed contact is supported and
//     nothing of the original 30 deg underside is left exposed;
//   - behind, a face at FILL_ANGLE from the bed up to the rear-bottom edge
//     (degenerate, zero height, at FLOAT_GAP 0: the edge is on the bed);
//   - on top, buried FILL_EMBED into the bottom wall (half the rabbet rim, so
//     it stays clear of the seam rabbet and the cavity).
// Both chamfers face down at exactly FILL_ANGLE = 90 - PRINT_MAX_OVERHANG,
// i.e. on the self-supporting limit; the bed contact is
// BACK_RIM_BZ * sin(FILL_ANGLE - LEAN_DEG) / sin(FILL_ANGLE) long (3.81mm at
// LEAN 30) whatever the FLOAT_GAP. At LEAN_DEG >= FILL_ANGLE the underside
// already prints unsupported and there is no fill.
//
// It is modelled in the local frame, inside back_shell_local(), so it is part
// of the shell everywhere the shell is used (check_fit.py's mass model and
// interference checks included). The fill sits under the body: a straight-on
// front view sees its chamfer where it used to see the sloped underside, over
// the same height (bed .. rim), so the front silhouette is unchanged; the side
// silhouette gains the chamfered corner. ~1.5 g at the defaults (solid).
//
// Not covered: the R CORNER_R rounds at the two bottom side edges. Their
// lowest strip still faces down past the 45 deg limit, out to
// FILL_CORNER_OVERHANG_W from the fill's side face (1.73mm at LEAN 30), each
// layer of it carried sideways by the fill beside it.
// pilink-4pk: with FACETED_CORNER_ENABLED those rounds are 45-degree clips,
// which print unsupported (52 deg from horizontal at LEAN 30, asserted in
// "Faceted rear face"), and the fill runs out to where they start,
// FILL_X0 = FACET_CLIP from each side, so nothing under the body is left
// unsupported.
FILL_X0 = FACETED_CORNER_ENABLED ? FACET_CLIP : CORNER_R;  // fill's side faces, from each side of the face
FILL_ANGLE = 90 - PRINT_MAX_OVERHANG;                     // chamfer faces, deg from horizontal
FILL_ON = BOTTOM_FILL && FILL_ANGLE > LEAN_DEG;           // nothing to fix at LEAN_DEG >= FILL_ANGLE
FILL_EMBED = RABBET_RIM_T / 2;                            // 0.5: buried into the bottom wall
FILL_RIM = [w_z(0, BACK_RIM_BZ), w_y(0, BACK_RIM_BZ)];    // [Z, Y] rim's bottom edge: (9.0, 5.2) at LEAN 30
FILL_REAR_Z  = FIN_BOTTOM_Y / tan(FILL_ANGLE);            // rear face meets the bed (0 at FLOAT_GAP 0)
FILL_FRONT_Z = FILL_RIM[0] - (FILL_RIM[1] - FIN_BOTTOM_Y) / tan(FILL_ANGLE);  // chamfer meets the bed: 3.81 at LEAN 30
FILL_HEIGHT = FILL_RIM[1] - FIN_BOTTOM_Y;                 // rim edge above the bed
// cos(phi) <= cos(FILL_ANGLE)/cos(LEAN_DEG) on a corner round prints unsupported
FILL_CORNER_OVERHANG_W = CORNER_R * sin(acos(min(1, cos(FILL_ANGLE) / cos(LEAN_DEG))));
assert(!FILL_ON || FILL_FRONT_Z - FILL_REAR_Z > 0.5, "bottom fill: no bed contact");

// Side-view section, world [Y, Z] for the rotate([90, 0, 90]) below (polygon
// x -> world Y, y -> world Z, extrusion -> world X). The two upper vertices
// carry both chamfers on well past the wall; the local clip cuts them back.
module bottom_fill_world() {
    up = BODY_T + FILL_HEIGHT;
    rotate([90, 0, 90])
        linear_extrude(height = FACE_W)
            polygon([
                [FIN_BOTTOM_Y, FILL_REAR_Z],
                [FIN_BOTTOM_Y, FILL_FRONT_Z],
                [FIN_BOTTOM_Y + up * sin(FILL_ANGLE), FILL_FRONT_Z + up * cos(FILL_ANGLE)],
                [FIN_BOTTOM_Y + up * sin(FILL_ANGLE), FILL_REAR_Z + up * cos(FILL_ANGLE)]
            ]);
}

// Local frame: the world prism clipped to the bottom wall's flat width, to at
// most FILL_EMBED into the wall and to the rim (the chamfer's extension above
// the rim edge would otherwise reach past it).
module bottom_fill() {
    if (FILL_ON) {
        big = 4 * (BODY_T + FILL_HEIGHT);
        intersection() {
            rotate([LEAN_DEG, 0, 0]) bottom_fill_world();
            translate([FILL_X0, -big, -big])
                cube([FACE_W - 2*FILL_X0, big + FILL_EMBED, big + BACK_RIM_BZ]);
        }
    }
}
echo(FILL_ON
    ? str("[pilink-8hx.11] bottom fill on: chamfers at ", FILL_ANGLE, " deg from horizontal (underside ",
          LEAN_DEG, " deg), rim edge (Z, Y) ", FILL_RIM, ", bed contact Z ", FILL_REAR_Z, " .. ",
          FILL_FRONT_Z, ", height ", FILL_HEIGHT,
          FACETED_CORNER_ENABLED ? str("; X from ", FILL_X0, " (bottom corners clipped, pilink-4pk)")
                                 : str("; corner-round strip past the limit ", FILL_CORNER_OVERHANG_W, " mm"))
    : str("[pilink-8hx.11] bottom fill off (BOTTOM_FILL ", BOTTOM_FILL, ", underside ", LEAN_DEG,
          " deg vs the ", FILL_ANGLE, " deg limit)"));

// =====================================================================
// Bottom-rear edge flat (pilink-72x) -- print-tested by the owner 2026-12-09
// =====================================================================
// With BOTTOM_FILL off (the default since pilink-72x) the bottom wall's
// underside is a 30 deg overhang (LEAN_DEG from horizontal, see "Bottom
// fill") and the slicer has to support it: from the bed, FLOAT_GAP below the
// rear-bottom edge, up to the rim's bottom edge FLOAT_GAP + 5.2mm up. That
// is the configuration that printed badly on 2026-12-02 (then at FLOAT_GAP 0,
// support under a 0..5.2mm wedge). The support then had to start at the
// rear-bottom edge, a knife edge where the underside and the back wall meet
// at 90 deg in the part's own frame, i.e. a line in print orientation.
//
// User idea (2026-12-08): replace that edge with a facet PARALLEL TO THE
// BED, so the support's top interface lands on a flat face instead of
// creeping up a slope from a line. The flat is the horizontal plane (world
// Y = REAR_FLAT_H) through the corner, cut off the shell only; it runs the
// full width and the fins fill it back in over their FIN_T where they meet
// the walls. Its width front to back is REAR_EDGE_FLAT_W:
//     REAR_FLAT_H = W * sin(LEAN) * cos(LEAN)     (1.08 at W 2.5, LEAN 30)
// from world Z -REAR_FLAT_H * tan(LEAN) (-0.63, on the back wall) to
// REAR_FLAT_H / tan(LEAN) (+1.88, on the underside).
// Why 2.5: slicer support is laid as lines ~2-2.5mm apart (common defaults)
// under a 0.1-0.2mm interface; a flat narrower than one support spacing may
// catch no support line at all, so the flat is a little over one spacing.
// It can't grow much: it eats into the corner of the two 2mm walls, and what
// is left between the flat and the cavity's inner corner, REAR_FLAT_WALL =
// WALL_T cos(LEAN) + BACK_WALL_T sin(LEAN) - REAR_FLAT_H, is 1.65mm at 2.5
// (assert >= 1.2, the same floor as the faceted corners' FACET_BACK_WALL).
//
// PRINT-TESTED (owner, reported 2026-12-09): a test print of this
// configuration (BOTTOM_FILL off, slicer support under the bottom wall)
// worked, and the owner chose to drop the fill for good. That is one print
// on one printer/slicer setup, not a measured comparison of the flat against
// the sharp edge. The flat itself is a 0 deg (horizontal) face, so it needs
// support by definition; the change is only in what the support grips. Also
// not changed: the 30 deg underside forward of the flat still needs support
// (overhang areas: enclosure/README.md, "Printing").
// pilink-4pk's comment that the bottom-rear edge is the print-bed datum held
// at FLOAT_GAP 0 only; at FLOAT_GAP > 0 the fin bottoms are the datum and the
// edge is FLOAT_GAP above the bed, free to be cut.
REAR_FLAT_ON = !FILL_ON && REAR_EDGE_FLAT_W > 0;
REAR_FLAT_H = REAR_EDGE_FLAT_W * sin(LEAN_DEG) * cos(LEAN_DEG);
REAR_FLAT_WALL = WALL_T * cos(LEAN_DEG) + BACK_WALL_T * sin(LEAN_DEG) - REAR_FLAT_H;
assert(!REAR_FLAT_ON || REAR_FLAT_WALL >= 1.2,
       str("bottom-rear flat leaves ", REAR_FLAT_WALL, " mm over the cavity's inner corner (< 1.2)"));
// Local frame: the world half-space Y < REAR_FLAT_H, rotated back.
module rear_edge_flat_cut() {
    big = 4 * (BODY_T + FACE_H);
    rotate([LEAN_DEG, 0, 0])
        translate([-1, -big, -big]) cube([FACE_W + 2, big + REAR_FLAT_H, 2 * big]);
}
echo(REAR_FLAT_ON
    ? str("[pilink-72x] bottom-rear flat: world Y ", REAR_FLAT_H, ", Z ",
          -REAR_FLAT_H * tan(LEAN_DEG), " .. ", REAR_FLAT_H / tan(LEAN_DEG), " (", REAR_EDGE_FLAT_W,
          " wide), ", REAR_FLAT_WALL, " mm left over the cavity corner")
    : "[pilink-72x] bottom-rear flat off");

// The printed part: shell + fins. The foot recesses are cut from the shell
// too: at the defaults (FLOAT_GAP 6) the front recess (Z -2.1..4.8, Y -6..-5.4)
// is 6mm below the body and misses it, but with FRONT_FOOT_OFFSET > ~1.2 at
// FLOAT_GAP 0 it runs under the body's corner and takes up to
// FOOT_RECESS_DEPTH (0.6mm) off the 2mm bottom wall, as the old feet pockets
// did (pilink-9i4).
module shell_world() {
    difference() {
        union() {
            rotate([-LEAN_DEG, 0, 0]) back_shell_local();
            fins();
        }
        foot_recesses();
    }
}

// Rubber feet, display only (FOOT_H is not used by any printed geometry).
module feet_display() {
    for (x = FIN_X, z = [FRONT_FOOT_Z, REAR_FOOT_Z])
        translate([x, FIN_BOTTOM_Y + FOOT_RECESS_DEPTH - FOOT_H, z])
            rotate([-90, 0, 0])
                cylinder(h = FOOT_H, d = FOOT_DIA, $fn = 32);
}

// =====================================================================
// Tip-over estimate (pilink-s98)
// =====================================================================
// Centre of gravity of the assembled body WITHOUT the fins, in the local
// frame, from check_fit.py's mass model (rendered shells, knob, plungers and
// antenna mount at 1.24 g/cm3 solid; PCB slab FR4 1.85; component envelope
// boxes 1.0; display stack box 0.9, ~7.4 g; M2 screws steel -- see check_fit.py
// "tip-over"). Body ~84 g (81 before pilink-8hx.7 added the standoffs, lip and brass inserts; 83 before pilink-8hx.11's bottom fill), fins ~9.0 g at the defaults (FIN_REACH 45, LEAN 30; 9.3 g at LEAN 25). Leaving the
// fins out moves the CoG forward, i.e. it is conservative for forward
// tipping (the critical side). Re-measure (check_fit.sh prints it) if the
// shells or the PCB stack change.
// Body-local. Measured 28.35 / 10.23 at pilink-s98; check_fit.sh WARNs if
// the mass model drifts > 0.5 mm from these and was OK at LEAN 30 after
// pilink-8hx.7's standoffs, lip and inserts (28.39 / 10.21, pilink-8hx.10).
// pilink-8hx.11's bottom fill (~1.5 g under the bottom wall, part of the
// shell) moved it to 27.88 / 10.11 at LEAN 30 (check_fit.sh 2026-12-02). The
// fill's shape follows LEAN_DEG, so these now move a little with the lean
// too; re-measure when changing LEAN_DEG by more than a few degrees.
// pilink-crd: the front cavity grew 0.75mm (BODY_T 18.85), which carries the
// front shell, knob, plungers and display 0.75 further forward: 27.88 / 10.65
// at LEAN 30 (check_fit.py 2026-12-05), body 85 g; front tip margin 3.32mm
// (was 3.78), 5.06mm with the fins.
// pilink-ipr: raising the stance grows the bottom fill (it reaches the bed,
// solid, much of it below and behind the rear-bottom edge) and the USB-C
// shroud adds 0.33 g at Q 16.5 / bz 3.3 (it moves the CoG 0.003mm). Measured
// (check_fit.sh 2026-12-08, LEAN 30), same model throughout:
//   FLOAT 0 (master): Q 27.73 / bz 10.67, front margin 3.22mm, 6.0 deg to
//     tip forward, button press tips it back at 7.45 N
//   FLOAT 8 (first cut): 26.10 / 9.88, 3.09mm, 4.8 deg, 3.39 N
//   FLOAT 6 (owner's pick): 26.50 / 10.12, body 87 g, fins 10.5 g, 3.08mm
//     (4.96 with the fins), CoG 35.4mm above the table, 5.0 deg, 3.90 N
//     (the press point is 6mm higher: arm about the rear feet 10.3mm, was 5.1)
// The scad echo said 3.33 at every FLOAT_GAP while these constants were the
// FLOAT 0 ones. The fill's size follows FLOAT_GAP: re-measure when changing it.
// pilink-72x: BOTTOM_FILL off by default. The fill (~5 g at FLOAT 6, solid,
// mostly below and behind the rear-bottom edge) is gone: body 82 g, CoG
// 28.28 / 10.79 (check_fit.sh 2026-12-08, LEAN 30, FLOAT 6), world Z -4.80,
// 37.3mm above the table. Front margin 3.40mm (5.35 with the fins), 5.2 deg
// to tip forward; back 41.50mm; a button press tips it back at 3.65 N (3.90
// with the fill). With BOTTOM_FILL switched back on, the pilink-ipr FLOAT 6
// figures above apply (26.50 / 10.12) and this echo is ~0.3mm optimistic.
// pilink-dfr: FRONT_FOOT_OFFSET 6 (was 0). Body CoG unchanged (the fins are
// left out); the front feet's front edge moves from Z -1.40 to 4.60: front
// margin 9.40mm (11.29 with the fins, which grow to 11.0 g), 14.1 deg to tip
// forward (was 3.40mm / 5.2 deg); back 41.56mm, 48.1 deg; button press 3.68 N
// (check_fit.sh 2026-12-09, LEAN 30, FLOAT 6, fill off).
COG_Q  = 28.28;   // mm up the face (pilink-72x, fill off, FLOAT_GAP 6; 26.5 with the fill)
COG_BZ = 10.79;   // mm forward of the back wall's outer face (pilink-72x, fill off; 10.12 with the fill)
COG_Y = w_y(COG_Q, COG_BZ);
COG_Z = w_z(COG_Q, COG_BZ);
TIP_MARGIN_FRONT = (FRONT_FOOT_Z + FOOT_DIA/2) - COG_Z;   // CoG to the front feet's front edge
TIP_MARGIN_BACK  = COG_Z - (REAR_FOOT_Z - FOOT_DIA/2);    // CoG to the rear feet's back edge
echo(str("Tip-over (feet contact, world Z): CoG Z ", COG_Z, ", front feet edge ", FRONT_FOOT_Z + FOOT_DIA/2,
         ", rear feet edge ", REAR_FOOT_Z - FOOT_DIA/2, " -> margin front ", TIP_MARGIN_FRONT,
         " mm, back ", TIP_MARGIN_BACK, " mm"));
assert(TIP_MARGIN_FRONT > 0, "CoG ahead of the front feet: tips forward (raise FRONT_FOOT_OFFSET or LEAN_DEG)");

// =====================================================================
// Clearances: USB-C cable and antenna pigtail notch vs. the fins
// =====================================================================
// J401's shell long axis is horizontal (board/face X) -- confirmed
// against the real footprint instance in hardware/pico-link-hw.kicad_pcb
// (rot 0, pad geometry), see the USBC_HEIGHT_ABOVE_PCB comment above.
// The fins run at a constant X, so the lateral gap between the cutout
// (which passes a max-spec 12.35mm-wide plug overmould) and each fin's /
// pad's inner face holds along the cable's whole run back and down.
fin_inner_left  = FIN_X[0] + max(FIN_T, FOOT_PAD_D)/2;
fin_inner_right = FIN_X[1] - max(FIN_T, FOOT_PAD_D)/2;
usbc_open_left  = USBC_PFACE - USBC_CUTOUT_W/2;
usbc_open_right = USBC_PFACE + USBC_CUTOUT_W/2;
echo(str("USB-C opening to fin/pad inner faces: left ", usbc_open_left - fin_inner_left,
         " mm, right ", fin_inner_right - usbc_open_right, " mm (fin plates alone: ",
         usbc_open_left - (FIN_X[0] + FIN_T/2), " mm)"));
assert(usbc_open_left - fin_inner_left >= 5 && fin_inner_right - usbc_open_right >= 5,
       "fins/pads crowd the USB-C opening / cable");
// Pigtail notch: an internal relief in the TOP wall (face X 107..114, Q 54..55).
echo(str("Pigtail notch to nearest fin: ", PIGTAIL_NOTCH_X0 - (FIN_X[1] + FOOT_PAD_D/2), " mm in X, ",
         FACE_H - WALL_T - FIN_TOP_Q, " mm in Q below the top wall's inner face"));
echo(str("BODY_T (sanity check vs. ADR ~14mm): ", BODY_T));
echo(str("Fins: X ", FIN_X, ", top corner Q ", FIN_TOP_Q, " (world Y ", FIN_TOP_Y, ", Z ", FIN_TOP_Z,
         "), bottom Y ", FIN_BOTTOM_Y, ", feet Z ", FRONT_FOOT_Z, " / ", REAR_FOOT_Z, ", pad d ", FOOT_PAD_D));
// pilink-3ym: USB-C cable-vs-table numbers at the raised J401 (Qface 16 on
// Rev A, 23.5 on Rev B since pilink-d3o; computed from USBC_QFACE),
// same method as enclosure/README.md's pilink-8ry section (boot = 2D offset
// of the mating axis by D/2, axis LEAN_DEG below horizontal heading -bz,
// mating face at bz = +2.5 after pilink-9i4: recessed 2.5mm behind the outer
// face). pilink-s98: the table is now FLOAT_GAP + FOOT_H - FOOT_RECESS_DEPTH
// below the datum; the echo uses FLOAT_GAP only (feet ignored), i.e. the
// worst case.
usbc_face_y = USBC_QFACE*cos(LEAN_DEG) + USBC_MATING_BZ*sin(LEAN_DEG);
usbc_face_z = -USBC_QFACE*sin(LEAN_DEG) + USBC_MATING_BZ*cos(LEAN_DEG);
// along-axis distance to table contact for a boot of diameter D:
function usbc_table_s(D) = (usbc_face_y + FLOAT_GAP - (D/2)*cos(LEAN_DEG)) / sin(LEAN_DEG);
echo(str("USB-C mating face world (Y,Z): (", usbc_face_y, ", ", usbc_face_z,
         "); 6.3mm boot reaches the table ", usbc_table_s(6.3), "mm along the axis (feet ignored)"));

// =====================================================================
// Top-level assembly / render selection
// =====================================================================
// PART (Customizer [Render] section): "assembly" (shell + fins, plus the
// rubber feet for display) or "back_shell" (the single printed part: shell
// with its fins, world frame; export_enclosure.py turns it upright onto the
// fin bottoms for printing). Any other value (check_fit.py uses "none")
// renders nothing, so the file can be included as a library.
if (PART == "assembly") {
    color("dimgray") shell_world();
    if (SHOW_FEET) color("black") feet_display();
} else if (PART == "back_shell") {
    shell_world();
}
