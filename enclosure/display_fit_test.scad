// =================================================================
// Pico Link -- display pocket / clip fit test print (pilink-crd)
//
// A small cut-out of the front shell: the face plate around the display with
// the same window, panel pocket, ribbon relief, button-side lip and the two
// flex clips as front_shell.scad (all from display_mount.scad), so the panel
// fit and the clip grip can be tuned without printing the whole shell. Not
// included: the H4 standoff notch at the panel's top-knob corner, the
// shell's walls, and everything else on the face.
//
// Print exactly like the front shell: outer face DOWN on the bed, no
// supports. The STL is mirrored like front_shell_printable() (pilink-8hx.9),
// so looked at from the front the ribbon relief is on the LEFT (knob side),
// as on the real shell; the lip is on the right.
//
// Try: the panel (protective film peeled) tilted, button-side edge under the
// lip, then pressed down at the knob end until both clips snap over. It
// should sit flat on the window ring with no rattle and the ribbon should
// fold into the relief. Then tune below and copy the values that work into
// front_shell.scad's [Display panel fit] group (check_fit.py fails while the
// two files' defaults differ, so commit them together):
//   - loose in the pocket / too tight      -> POCKET_CLEARANCE
//   - rattles front-back / clips too hard  -> CLIP_PRELOAD (the grip)
//   - won't swing under the lip            -> PANEL_BACK_GAP or RETAINER_LIP_OVERLAP
//   - clips crack or barely hold           -> CLIP_BARB, CLIP_BEAM_T
// =================================================================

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

/* [Test plate] */
// Plate margin around the outermost feature, mm.
TEST_MARGIN = 3.0; // [1:0.5:8]

/* [Hidden] */
$fn = 48;
include <common.scad>
include <display_mount.scad>

FACE_T = WALL;   // same face plate as front_shell.scad

// Plate outline (face frame): everything the mount cuts or adds, + margin.
TEST_X0 = PANEL_X0 - POCKET_CLEARANCE - RIBBON_RELIEF_W - TEST_MARGIN;
TEST_X1 = PANEL_X1 + POCKET_CLEARANCE + RETAINER_WALL + TEST_MARGIN;
TEST_Q0 = PANEL_Q0 - POCKET_CLEARANCE - CLIP_BEAM_T - CLIP_POST_OUT - TEST_MARGIN;
TEST_Q1 = PANEL_Q1 + POCKET_CLEARANCE + CLIP_BEAM_T + CLIP_POST_OUT + TEST_MARGIN;
echo(str("[pilink-crd] display fit test plate ", TEST_X1 - TEST_X0, " x ", TEST_Q1 - TEST_Q0, " x ", CLIP_Z1, " mm"));

module display_fit_test() {
    display_mount_on()
        translate([TEST_X0, TEST_Q0, 0])
            cube([TEST_X1 - TEST_X0, TEST_Q1 - TEST_Q0, FACE_T]);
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
