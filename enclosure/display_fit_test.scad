// =================================================================
// Pico Link -- display pocket / clip fit test print (pilink-crd)
//
// A small cut-out of the front shell: the face plate around the display with
// the same window, panel pocket, ribbon relief, button-side lip and the two
// flex clips as front_shell.scad (all from display_mount.scad), plus the
// panel's top-knob corner as on the shell: the H4 standoff, cut back to the
// pocket outline, with its insert hole, fused to a short piece of the top
// wall (front_standoffs.scad). So the panel fit, the clip grip, the way in
// past H4 and the insert's wall can all be tried without printing the whole
// shell. Not included: the rest of the shell's walls and everything else on
// the face.
//
// Print exactly like the front shell: outer face DOWN on the bed, no
// supports. The STL is mirrored like front_shell_printable() (pilink-8hx.9),
// so looked at from the front the ribbon relief is on the LEFT (knob side),
// as on the real shell; the lip is on the right.
//
// Try: first heat-set an M2x4x3.2 insert in the H4 standoff, as on the shell
// (check it goes in straight and the thin wall on the pocket side holds).
// Then put the panel in following the insertion sequence in
// display_mount.scad's header: tilted ~10 degrees (7..14 works), button end down onto the
// floor, slid under the lip against its wall, knob end pressed down until
// both clips snap over. The knob end must pass the H4 standoff without
// touching it. The panel should sit flat on the window ring with no rattle
// and the ribbon should fold into the relief. Then tune below and copy the
// values that work into front_shell.scad's groups of the same names
// (check_fit.py fails while the two files' defaults differ, so commit them
// together):
//   - loose in the pocket / too tight      -> POCKET_CLEARANCE
//   - rattles front-back / clips too hard  -> CLIP_PRELOAD (the grip)
//   - won't swing under the lip            -> PANEL_BACK_GAP or RETAINER_LIP_OVERLAP
//   - clips crack or barely hold           -> CLIP_BARB, CLIP_BEAM_T
//   - insert loose / cracks the standoff   -> INSERT_HOLE_D
//   - screen too deep / plate too thin     -> RECESS_DEPTH
//   - too much / too little black border   -> WINDOW_REVEAL (bevel land: WINDOW_LAND)
// The first print of this piece (2026-12-05, RECESS_DEPTH still 1.2) fit
// perfectly: keep the [Display panel fit] values.
// =================================================================

/* [Display window] */
// Plate thickness in front of the panel = depth of the glass below the outer face, mm. Was 1.2; 0.8 puts the screen closer to the face (the 0.4 goes behind the panel; FRONT_CAVITY unchanged).
RECESS_DEPTH = 0.8; // [0.6:0.1:1.4]
// Black border shown round the active area at the screen plane, mm per side.
WINDOW_REVEAL = 0.8; // [0:0.1:1.4]
// Straight land at the screen plane before the 45-degree bevel toward the outer face, mm.
WINDOW_LAND = 0.2; // [0.1:0.05:0.6]

/* [Display panel fit] */
// Pocket clearance around the panel frame, mm per side.
POCKET_CLEARANCE = 0.2; // [0.05:0.05:0.6]
// Gap between the panel's back face and the rigid button-side lip, mm.
PANEL_BACK_GAP = 0.2; // [0.05:0.05:0.5]
// How far the button-side lip reaches over the panel's back edge, mm.
RETAINER_LIP_OVERLAP = 0.8; // [0.4:0.1:1.0]
// Flex clips: how far below the panel's back face the barb ramp starts, mm. The grip: more = tighter.
CLIP_PRELOAD = 0.1; // [0:0.05:0.3]
// Flex clips: how far the barb reaches over the panel edge, mm.
CLIP_BARB = 0.4; // [0.2:0.05:0.6]
// Flex clips: beam thickness across the edge, mm.
CLIP_BEAM_T = 0.8; // [0.6:0.1:1.2]

/* [Fasteners] */
// Melt-in hole for the M2x4x3.2 heat-set insert, mm: 3.1 (3.25 was slightly loose on the user's printer; see front_shell.scad). Above 3.1 the H4 hole gets closer than 0.6 to the panel pocket and the render stops (front_standoffs.scad).
INSERT_HOLE_D = 3.1; // [2.6:0.05:3.4]
// Extra pocket depth below the insert, mm.
INSERT_POCKET_EXTRA = 1.0; // [0.3:0.1:1.5]
// Standoff wall around the insert's knurl OD, mm.
STANDOFF_WALL = 1.4; // [1.2:0.1:2.5]

/* [Test plate] */
// Plate margin around the outermost feature, mm.
TEST_MARGIN = 3.0; // [1:0.5:8]

/* [Hidden] */
$fn = 48;
include <common.scad>
include <display_mount.scad>

FACE_T = WALL;                    // same face plate as front_shell.scad
FRONT_SHELL_DEPTH = Z_PCB_FRONT;  // same standoff height
include <front_standoffs.scad>

// The standoffs the pocket cuts back (H4), with the top-wall stub each is
// fused to.
TEST_STANDOFFS = [ for (p = STANDOFF_POSITIONS) if (pocket_dist(p) < standoff_od(p) / 2) p ];
assert(len(TEST_STANDOFFS) == 1 && TEST_STANDOFFS[0][1] > PANEL_CY, "test print expects one cut-back standoff, at the top (H4)");
H4_P = TEST_STANDOFFS[0];
H4_R = standoff_od(H4_P) / 2;

// Plate outline (face frame): everything the mount cuts or adds, + margin;
// up to the top edge of the face so the H4 standoff keeps its wall.
TEST_X0 = min(PANEL_X0 - POCKET_CLEARANCE - RIBBON_RELIEF_W, H4_P[0] - H4_R) - TEST_MARGIN;
TEST_X1 = PANEL_X1 + POCKET_CLEARANCE + RETAINER_WALL + TEST_MARGIN;
TEST_Q0 = PANEL_Q0 - POCKET_CLEARANCE - CLIP_BEAM_T - CLIP_POST_OUT - TEST_MARGIN;
TEST_Q1 = FACE_H;
TEST_WALL_X1 = H4_P[0] + H4_R + TEST_MARGIN;   // top-wall stub, TEST_X0 .. this
echo(str("[pilink-crd] display fit test plate ", TEST_X1 - TEST_X0, " x ", TEST_Q1 - TEST_Q0, " x ", CLIP_Z1,
         " mm, H4 corner (standoff + wall stub) to Z ", FRONT_SHELL_DEPTH));

module display_fit_test() {
    difference() {
        union() {
            display_mount_on()
                translate([TEST_X0, TEST_Q0, 0])
                    cube([TEST_X1 - TEST_X0, TEST_Q1 - TEST_Q0, FACE_T]);
            standoff_solids(TEST_STANDOFFS);
            translate([TEST_X0, FACE_H - WALL, 0])
                cube([TEST_WALL_X1 - TEST_X0, WALL, FRONT_SHELL_DEPTH]);
        }
        insert_pockets(TEST_STANDOFFS);
    }
}

// Printable: mirrored in X like front_shell_printable(), and moved to the
// origin.
module display_fit_test_printable() {
    translate([TEST_X1 - TEST_X0, -TEST_Q0, 0])
        mirror([1, 0, 0])
            translate([-TEST_X0, 0, 0])
                display_fit_test();
}

display_fit_test_printable();
