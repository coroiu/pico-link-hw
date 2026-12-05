// =================================================================
// Pico Link -- display panel mount: window, pocket, ribbon relief and the
// printed retainers that hold the panel in the front shell (pilink-crd)
//
// LIBRARY ONLY, no geometry of its own (check_fit.py skips it). Included by
// front_shell.scad and display_fit_test.scad, AFTER common.scad. The
// includer must define the fit tunables (POCKET_CLEARANCE, PANEL_BACK_GAP,
// RETAINER_LIP_OVERLAP, CLIP_PRELOAD, CLIP_BARB, CLIP_BEAM_T) as Customizer
// parameters at the top of its own file: OpenSCAD only offers the main
// file's parameters, and a second assignment here would override them.
// check_fit.py fails if the two files' committed defaults differ.
//
// Frame: the face frame (common.scad): X left -> right as seen from the
// front, Q up, Z = 0 at the outer face, increasing into the body. Left-handed;
// the printable parts mirror it in X (see front_shell.scad).
//
// How the panel is held (user brief 2026-12-05: held by the front shell, no
// tape or foam on the PCB). Assembly is face-down, the panel goes in from the
// open back, front face first:
//   - Front: the plate is thinned to RECESS_DEPTH over the panel's outline
//     (the pocket); its floor is the register the panel's front sits on.
//   - Button side (+X): a FIXED LIP over the panel's back edge, on a wall.
//     The panel is tilted, its button-side edge slipped under the lip, then
//     laid flat. RETAINER_LIP_OVERLAP is kept under the diagonal clearance
//     sqrt((T + gap)^2 - T^2), so the panel can swing down about that edge
//     at any angle without binding (asserted).
//   - Top and bottom (long) edges: one FLEX CLIP each, a horizontal beam
//     printed as a BRIDGE between two posts, with a barb at mid-span. The
//     beam bends IN the face plane (outward, away from the panel), so its
//     bending stress runs along the printed lines, not across layers; it is
//     18mm long, so the 0.4mm barb needs ~1.2% strain (worst ~1.8% with the
//     panel pushed to one side), against roughly 2-2.5% for PLA and more for
//     PETG. Hooks standing up off the face plate were considered and
//     rejected: with only ~2.5mm of height behind a 2.3mm panel they would
//     need ~10% strain, bent across their layer lines, and would snap.
//     The barb's underside is a 45-degree ramp set CLIP_PRELOAD below the
//     panel's back face, so the beam stays deflected and presses the panel
//     forward onto the register: no rattle across a thickness range of
//     -CLIP_PRELOAD .. +(CLIP_BARB - CLIP_PRELOAD) around PANEL_T. Its top
//     is a 45-degree lead-in that pushes the beam aside on the way in.
//   - Knob side (-X): open over the ribbon (relief below), with a short
//     corner stub at the bottom corner for lateral location; the top corner
//     is located by the H4 standoff (front_shell.scad notches that standoff
//     where it overlaps the panel and keeps its insert behind the panel).
// Print: face down, like the shell. Overhangs: the lip underside (1.0mm), the
// clip bridges (18mm) and the 45-degree barb ramps; no supports needed.
// =================================================================

/* ============================== Panel in Z ============================== */
// Glass registration depth below the outer face (bead pilink-8hx.2's target:
// "glass ~1.2mm below the face with the plate thinned over the panel"): the
// pocket floor. The plate in front of the panel bezel is this thick.
RECESS_DEPTH = 1.2;
PANEL_FRONT_Z = RECESS_DEPTH;
PANEL_BACK_Z = PANEL_FRONT_Z + PANEL_T;              // 3.5 with the measured 2.3
PANEL_CLEAR_Z1 = PANEL_BACK_Z + PANEL_BACK_GAP;      // nothing rigid in front of this over the pocket

/* ============================ Panel in X / Q ============================
   Face-frame edges of the panel (common.scad PANEL_BOARD_*). X0 is the
   knob-side (ribbon) edge, Q0 the bottom edge. */
// (spelled out, not board_to_x()/board_to_q(), so check_fit.py's line-based
// reader can evaluate them)
PANEL_X0 = PANEL_BOARD_X0 + MARGIN_X;    // 31.88
PANEL_X1 = PANEL_BOARD_X1 + MARGIN_X;    // 90.88
PANEL_Q0 = QTOP - PANEL_BOARD_Y1;        // 7.0
PANEL_Q1 = QTOP - PANEL_BOARD_Y0;        // 49.0
PANEL_CX = (PANEL_X0 + PANEL_X1) / 2;    // 61.38
PANEL_CY = (PANEL_Q0 + PANEL_Q1) / 2;    // 28.0
POCKET_W = PANEL_W + 2 * POCKET_CLEARANCE;
POCKET_H = PANEL_H + 2 * POCKET_CLEARANCE;

// Window = the active area, offset from the panel by the datasheet insets
// (wide one on the knob side). Centred on the face by construction.
WINDOW_CX = PANEL_X0 + AA_INSET_RIBBON + AA_W / 2;   // 63.75 = FACE_W / 2
WINDOW_CY = PANEL_Q0 + AA_INSET_TB + AA_H / 2;        // 28.0  = FACE_H / 2

/* ============================ Ribbon relief ============================
   The ribbon leaves the knob-side edge at the COG ledge and folds back behind
   the panel into the FPC extension. Photo of the real panel (2026-12-05, read
   by eye, +/-0.5): a ~3mm flexible neck next to the frame, then a stiffened
   section ~3..13mm out from the frame spanning 3.5..39mm from the panel's
   BOTTOM edge, then the 20.5mm tail (3.5..24mm from the bottom). The fold has
   to happen in the neck (r ~1mm), so it bulges ~1.5mm past the frame edge;
   the relief widens the pocket on the knob side by RIBBON_RELIEF_W over the
   whole stiffened-section band (+ margin), in case the fold is not tight, and
   cuts it RIBBON_RELIEF_DEEPEN in front of the register so the bend can sit
   at the glass level it leaves from. */
RIBBON_BAND_Q0 = 3.5;           // from the panel's bottom edge (stiffened section, photo)
RIBBON_BAND_Q1 = 39.0;
RIBBON_MARGIN = 0.5;            // each end of the band
RIBBON_RELIEF_W = 2.0;          // past the pocket wall, toward the knob
RIBBON_RELIEF_DEEPEN = 0.4;     // in front of the pocket floor (plate left there: RECESS_DEPTH - this)
RIBBON_RELIEF_Q0 = PANEL_Q0 + RIBBON_BAND_Q0 - RIBBON_MARGIN;   // 10.0
RIBBON_RELIEF_Q1 = PANEL_Q0 + RIBBON_BAND_Q1 + RIBBON_MARGIN;   // 46.5

/* ======================== Button-side fixed lip ======================== */
RETAINER_WALL = 2.0;            // wall behind the lip, X
RETAINER_LIP_T = 0.8;           // lip thickness, Z (4 layers at 0.2)
RETAINER_LIP_Z0 = PANEL_CLEAR_Z1;
RETAINER_LIP_Z1 = RETAINER_LIP_Z0 + RETAINER_LIP_T;
assert(RETAINER_LIP_OVERLAP < sqrt(pow(PANEL_T + PANEL_BACK_GAP, 2) - pow(PANEL_T, 2)),
       "RETAINER_LIP_OVERLAP too long: the panel could not swing down under the lip");
assert(RETAINER_LIP_OVERLAP <= AA_INSET_FAR - 0.5, "lip reaches the active area");

/* ============================== Flex clips ==============================
   One per long edge, same X span on both so their preload balances. Measured
   along the edge: post, bridge beam (CLIP_LEN), post. Across the edge, n =
   outward distance from the panel's nominal edge: beam at n = c .. c +
   CLIP_BEAM_T (c = POCKET_CLEARANCE), barb from n = c in to n = -CLIP_BARB. */
CLIP_X0 = PANEL_X0 + 4.5;       // first post's knob-side face (clear of the H4 standoff: asserted in front_shell.scad)
CLIP_POST_W = 1.5;
CLIP_LEN = 18.0;                // free beam between the posts
CLIP_X1 = CLIP_X0 + 2 * CLIP_POST_W + CLIP_LEN;      // 57.38 (antenna mount starts at face X 58.25)
CLIP_CX = (CLIP_X0 + CLIP_X1) / 2;
CLIP_BARB_LEN = 4.0;            // barb length along the edge, at mid-span
CLIP_TIP_FLAT = 0.2;            // flat between ramp and lead-in at the barb tip
CLIP_POST_OUT = 1.0;            // post reaches this far outside the beam
CLIP_ZC = PANEL_BACK_Z - CLIP_PRELOAD;                         // ramp height at the nominal panel edge
CLIP_Z0 = CLIP_ZC - POCKET_CLEARANCE;                          // beam underside (the bridge)
CLIP_Z1 = CLIP_ZC + 2 * CLIP_BARB + CLIP_TIP_FLAT + POCKET_CLEARANCE; // lead-in top = beam top
// Strain at the beam ends / mid-span for a centre-loaded fixed-fixed beam:
// 12 * deflection * thickness / length^2.
CLIP_STRAIN = 12 * CLIP_BARB * CLIP_BEAM_T / (CLIP_LEN * CLIP_LEN);
CLIP_STRAIN_WORST = 12 * (CLIP_BARB + POCKET_CLEARANCE) * CLIP_BEAM_T / (CLIP_LEN * CLIP_LEN);
assert(CLIP_Z0 >= FACE_T + 0.6, "clip bridge too close to the face plate (needs a gap to flex over)");
assert(CLIP_PRELOAD >= 0 && CLIP_PRELOAD < CLIP_BARB, "CLIP_PRELOAD must be 0 .. CLIP_BARB");
assert(CLIP_STRAIN_WORST <= 0.025, "clip beam strain over 2.5%: lengthen CLIP_LEN or thin CLIP_BEAM_T / CLIP_BARB");
assert(CLIP_BARB_LEN < CLIP_LEN / 2, "barb too long for the beam to flex");
echo(str("[pilink-crd] panel back Z ", PANEL_BACK_Z, ", clip ramp Z ", CLIP_ZC, " at the edge, beam Z ", CLIP_Z0, "..", CLIP_Z1,
         ", lip Z ", RETAINER_LIP_Z0, "..", RETAINER_LIP_Z1, "; clip strain ", CLIP_STRAIN * 100, "% (worst ",
         CLIP_STRAIN_WORST * 100, "%), take-up ", PANEL_T - CLIP_PRELOAD, "..", PANEL_T - CLIP_PRELOAD + CLIP_BARB, " mm thick"));

// Bottom-knob corner stub (lateral location where the ribbon leaves the knob
// side open).
STUB_W = 1.2;

/* ================================ Geometry ================================ */

module dm_box(x0, x1, q0, q1, z0, z1) {
    translate([x0, q0, z0]) cube([x1 - x0, q1 - q0, z1 - z0]);
}

// A prism along X from x0 to x1 whose cross-section is pts = [[n, z], ...]
// with n measured outward from the edge at Q = edge_q (dir +1: outward is +Q,
// the top edge; -1: the bottom edge).
module dm_edge_prism(x0, x1, edge_q, dir, pts) {
    translate([x0, edge_q, 0])
        rotate([90, 0, 90])
            linear_extrude(height = x1 - x0)
                polygon([for (p = pts) [dir * p[0], p[1]]]);
}

// Cut from the shell: window (full plate depth), pocket (inner face down to
// the register), ribbon relief.
module display_cutouts() {
    dm_box(WINDOW_CX - AA_W / 2, WINDOW_CX + AA_W / 2, WINDOW_CY - AA_H / 2, WINDOW_CY + AA_H / 2,
           -0.5, FACE_T + 0.5);
    dm_box(PANEL_CX - POCKET_W / 2, PANEL_CX + POCKET_W / 2, PANEL_CY - POCKET_H / 2, PANEL_CY + POCKET_H / 2,
           RECESS_DEPTH, FACE_T + 0.5);
    dm_box(PANEL_X0 - POCKET_CLEARANCE - RIBBON_RELIEF_W, PANEL_X0 - POCKET_CLEARANCE + 0.01,
           RIBBON_RELIEF_Q0, RIBBON_RELIEF_Q1, RECESS_DEPTH - RIBBON_RELIEF_DEEPEN, FACE_T + 0.5);
}

// The panel's volume plus its fit clearance, front to PANEL_CLEAR_Z1: cut
// from anything rigid that would otherwise reach into it (the H4 standoff).
module display_panel_clearance() {
    dm_box(PANEL_CX - POCKET_W / 2, PANEL_CX + POCKET_W / 2, PANEL_CY - POCKET_H / 2, PANEL_CY + POCKET_H / 2,
           RECESS_DEPTH - 0.01, PANEL_CLEAR_Z1);
}

// Rigid retainers, unioned with the shell before its cutouts: the
// button-side lip and its wall, the clip posts, the corner stub.
module display_fixed_retainers() {
    c = POCKET_CLEARANCE;
    // button-side wall + lip
    dm_box(PANEL_X1 + c, PANEL_X1 + c + RETAINER_WALL, PANEL_Q0 - c, PANEL_Q1 + c, FACE_T - 0.01, RETAINER_LIP_Z1);
    dm_box(PANEL_X1 - RETAINER_LIP_OVERLAP, PANEL_X1 + c + 0.01, PANEL_Q0 - c, PANEL_Q1 + c, RETAINER_LIP_Z0, RETAINER_LIP_Z1);
    // clip posts
    for (e = [[PANEL_Q1, 1], [PANEL_Q0, -1]])
        for (x = [CLIP_X0, CLIP_X1 - CLIP_POST_W])
            dm_edge_prism(x, x + CLIP_POST_W, e[0], e[1],
                          [[c, FACE_T - 0.01], [c + CLIP_BEAM_T + CLIP_POST_OUT, FACE_T - 0.01],
                           [c + CLIP_BEAM_T + CLIP_POST_OUT, CLIP_Z1], [c, CLIP_Z1]]);
    // bottom-knob corner stub (L), up to the panel's back face
    dm_box(PANEL_X0 - c - STUB_W, PANEL_X0 - c, PANEL_Q0 - c - STUB_W, RIBBON_RELIEF_Q0, FACE_T - 0.01, PANEL_BACK_Z);
    dm_box(PANEL_X0 - c - STUB_W, PANEL_X0 + 3.0, PANEL_Q0 - c - STUB_W, PANEL_Q0 - c, FACE_T - 0.01, PANEL_BACK_Z);
}

// Flex beams + barbs, added AFTER the shell's cutouts (the barb ramps reach
// CLIP_PRELOAD into the panel's volume by design).
module display_clip_beams() {
    c = POCKET_CLEARANCE;
    for (e = [[PANEL_Q1, 1], [PANEL_Q0, -1]]) {
        // beam (bridge), overlapping the posts slightly
        dm_edge_prism(CLIP_X0 + CLIP_POST_W - 0.01, CLIP_X1 - CLIP_POST_W + 0.01, e[0], e[1],
                      [[c, CLIP_Z0], [c + CLIP_BEAM_T, CLIP_Z0], [c + CLIP_BEAM_T, CLIP_Z1], [c, CLIP_Z1]]);
        // barb: 45-degree catch ramp underneath, flat tip, 45-degree lead-in on top
        dm_edge_prism(CLIP_CX - CLIP_BARB_LEN / 2, CLIP_CX + CLIP_BARB_LEN / 2, e[0], e[1],
                      [[c + 0.01, CLIP_Z0], [-CLIP_BARB, CLIP_ZC + CLIP_BARB],
                       [-CLIP_BARB, CLIP_ZC + CLIP_BARB + CLIP_TIP_FLAT], [c + 0.01, CLIP_Z1]]);
    }
}

// Everything the mount adds and removes, applied to its children (a plate).
module display_mount_on() {
    union() {
        difference() {
            union() { children(); display_fixed_retainers(); }
            display_cutouts();
        }
        display_clip_beams();
    }
}
