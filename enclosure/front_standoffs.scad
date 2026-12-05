// =================================================================
// Pico Link -- front-shell insert standoffs (pilink-8hx.7; split out of
// front_shell.scad for pilink-crd so the display fit test print can carry the
// real H4 corner)
//
// LIBRARY ONLY, no geometry of its own (check_fit.py skips it). Included by
// front_shell.scad and display_fit_test.scad AFTER common.scad and
// display_mount.scad. The includer defines FACE_T, FRONT_SHELL_DEPTH and the
// fastener tunables (INSERT_HOLE_D, INSERT_POCKET_EXTRA, STANDOFF_WALL) as
// Customizer parameters in its own file; check_fit.py fails if the two files'
// committed defaults differ.
//
// One standoff per PCB mounting hole H1..H4 (common.scad
// PCB_MOUNT_HOLES_BOARD), from the inner face (Z = FACE_T) to the PCB front
// (Z = FRONT_SHELL_DEPTH), with a blind melt-in pocket for a brass "M2x4x3.2"
// heat-set insert pressed flush into its top. The screw comes from the back
// (common.scad: M2x12, head in the back-shell counterbore).
//
// pilink-crd: every standoff stops at the display pocket's outline, over its
// FULL height (display_panel_column()): the panel goes in from the open back,
// so nothing rigid may hang over its outline anywhere between the PCB plane
// and the pocket floor. Only H4 (board (29, 2.5)) reaches the outline; its
// cut faces continue the pocket walls up to the PCB and locate the panel's
// top-knob corner. Its insert hole stays whole: the pocket outline is kept
// STANDOFF_PANEL_WALL_MIN outside it (asserted below; common.scad PANEL_DROP
// is what makes that true), so the brass never reaches the panel's path and
// the hole keeps a closed wall round it.
// =================================================================

STANDOFF_OD = INSERT_OD + 2 * STANDOFF_WALL; // 6.0
INSERT_POCKET_DEPTH = INSERT_LEN + INSERT_POCKET_EXTRA; // 5.0
INSERT_POCKET_FLOOR_Z = FRONT_SHELL_DEPTH - INSERT_POCKET_DEPTH; // 3.25 (pilink-crd; was 2.5)
// A standoff that would leave a slot narrower than STANDOFF_MIN_GAP against a
// cavity wall (unprintable, and a line contact if tangent) grows until it
// fuses STANDOFF_FUSE into that wall instead -- H4, 3.5mm below the top wall,
// gets 7.5 (the back shell's H4 boss is 7.5 for the same reason).
STANDOFF_MIN_GAP = 1.0;
STANDOFF_FUSE = 0.25;
// pilink-crd: least plastic between an insert hole and the panel pocket's
// outline where a standoff is cut back to it (1.5 lines at 0.45).
STANDOFF_PANEL_WALL_MIN = 0.6;
function wall_dist(p) = min(p[0] - WALL, FACE_W - WALL - p[0], p[1] - WALL, FACE_H - WALL - p[1]);
function standoff_od(p) = STANDOFF_OD / 2 > wall_dist(p) - STANDOFF_MIN_GAP
    ? max(STANDOFF_OD, 2 * (wall_dist(p) + STANDOFF_FUSE)) : STANDOFF_OD;
STANDOFF_POSITIONS = [ for (h = PCB_MOUNT_HOLES_BOARD) [board_to_x(h[0]), board_to_q(h[1])] ];

// Distance from point p to an axis-aligned w x h rectangle centred on c.
function rect_dist(p, c, w, h) = norm([max(abs(p[0] - c[0]) - w / 2, 0), max(abs(p[1] - c[1]) - h / 2, 0)]);
// ... and to a rectangle given by its X / Q ranges.
function range_dist(p, x0, x1, q0, q1) = rect_dist(p, [(x0 + x1) / 2, (q0 + q1) / 2], x1 - x0, q1 - q0);
// Distance from a standoff axis to the panel pocket outline.
function pocket_dist(p) = rect_dist(p, [PANEL_CX, PANEL_CY], POCKET_W, POCKET_H);

// Panel-related checks, here so the test print gets them too.
for (i = [0 : len(STANDOFF_POSITIONS) - 1]) {
    p = STANDOFF_POSITIONS[i];
    r = standoff_od(p) / 2;
    pd = pocket_dist(p);
    cut = pd < r;
    // Cut back to the pocket outline, or clear of it by a printable gap (no
    // sliver either way); a cut standoff keeps a closed wall round its insert.
    assert(cut ? r - pd >= 0.5 : pd - r >= 0.8, str("H", i + 1, " standoff leaves a sliver against the panel pocket"));
    assert(!cut || pd >= INSERT_HOLE_D / 2 + STANDOFF_PANEL_WALL_MIN,
           str("H", i + 1, " insert hole within STANDOFF_PANEL_WALL_MIN of the panel pocket (", pd - INSERT_HOLE_D / 2, ")"));
    // Retainers: >= 0.8mm between (posts / walls), not fused.
    for (e = [[PANEL_Q1, 1], [PANEL_Q0, -1]]) {
        qa = e[0] + e[1] * POCKET_CLEARANCE;
        qb = e[0] + e[1] * (POCKET_CLEARANCE + CLIP_BEAM_T + CLIP_POST_OUT);
        assert(range_dist(p, CLIP_X0, CLIP_X1, min(qa, qb), max(qa, qb)) >= r + 0.8, str("H", i + 1, " standoff vs a panel clip"));
    }
    assert(range_dist(p, PANEL_X1 + POCKET_CLEARANCE, PANEL_X1 + POCKET_CLEARANCE + RETAINER_WALL, PANEL_Q0, PANEL_Q1) >= r + 0.8,
           str("H", i + 1, " standoff vs the panel lip wall"));
    // (the relief is cut in the plate, below the standoff's foot: it must
    // only not undercut it)
    assert(range_dist(p, PANEL_X0 - POCKET_CLEARANCE - RIBBON_RELIEF_W, PANEL_X0, RIBBON_RELIEF_Q0, RIBBON_RELIEF_Q1) >= r + 0.2,
           str("H", i + 1, " standoff undercut by the ribbon relief"));
    echo(str("[pilink-8hx.7] H", i + 1, " standoff at (", p[0], ", ", p[1], ") d", 2 * r,
             cut ? str(", CUT BACK to the panel pocket over its full height (by ", r - pd, "), insert hole ",
                       pd - INSERT_HOLE_D / 2, " from the pocket outline")
                 : str(", ", pd - r, " clear of the panel pocket")));
}

// Standoffs, inner face -> PCB front. Start 0.01 inside the plate so they
// fuse with it; stop at the panel pocket's outline (see the header).
module standoff_solids(positions = STANDOFF_POSITIONS) {
    difference() {
        for (p = positions)
            translate([p[0], p[1], FACE_T - 0.01])
                cylinder(h = FRONT_SHELL_DEPTH - FACE_T + 0.01, d = standoff_od(p));
        display_panel_column(FRONT_SHELL_DEPTH + 1);
    }
}

module insert_pockets(positions = STANDOFF_POSITIONS) {
    for (p = positions)
        translate([p[0], p[1], INSERT_POCKET_FLOOR_Z])
            cylinder(h = INSERT_POCKET_DEPTH + 0.5, d = INSERT_HOLE_D, $fn = 32);
}
