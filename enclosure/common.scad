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
