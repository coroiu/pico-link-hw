#!/usr/bin/env python3
"""CAD-level fit check for the enclosure (pilink-7tm).

NOT the printed fit check (pilink-8hx.5). This renders every enclosure/*.scad
headlessly, builds a PCB envelope (board slab + per-component boxes) from
hardware/pico-link-hw.kicad_pcb, places everything in one "face frame" and
reports interference volumes / approximate minimum distances.

Run it through enclosure/scripts/check_fit.sh (docker, needs the preview image
for openscad + pcbnew + trimesh). Needs: openscad, pcbnew (KiCad python),
trimesh, numpy, manifold3d, scipy, rtree.

Face frame (the single mapping in enclosure/common.scad, read from there):
  X = board_x + MARGIN_X (2.5; left -> right)
  Q = QTOP - board_y     (QTOP 53; bottom of face = 0, top = FACE_H 56)
  Z = 0 at the outer face, increasing into the body (front shell 0..8.25,
      PCB 8.25..9.85, back shell outer face at Z = BODY_T = 18.85; pilink-crd)
This frame is left-handed (seen from the front, X right and Q up, Z points
away from the viewer), i.e. the mirror image of the real product; that is
harmless for interference/distance checks as long as every part is placed in
it. The PRINTED front shell is not: front_shell.scad renders
front_shell_printable() (front_shell() mirrored in X, pilink-8hx.9), so the
face-frame checks here use front_shell() through a wrapper, and
printed_front_handedness_checks() checks the printed render against the board.
The antenna mount is the other way round (pilink-atv): the printed
antenna_mount_printable() is used and placed by a rotation, which in this
left-handed frame is a det -1 matrix, and printed_antenna_handedness_check()
checks its cable channel ends up at the right end, in the front cavity.
"""
import argparse
import glob
import json
import math
import os
import re
import shutil
import subprocess
import sys

try:
    import numpy as np
    import trimesh
except ImportError:  # --orientation-only needs only pcbnew
    np = trimesh = None

# ---------------------------------------------------------------- scad utils


def scad_vars(path, env=None):
    """Evaluate top-level `NAME = expr;` numeric/list assignments (best effort),
    following `include <file.scad>` lines (relative to the including file) so
    constants from enclosure/common.scad are visible."""
    if env is None:
        env = {"true": True, "false": False,
               "max": max, "min": min, "tan": lambda d: math.tan(math.radians(d)),
               "cos": lambda d: math.cos(math.radians(d)),
               "sin": lambda d: math.sin(math.radians(d))}
    for line in open(path):
        inc = re.match(r"^include\s*<([^>]+)>", line)
        if inc:
            scad_vars(os.path.join(os.path.dirname(path), inc.group(1)), env)
            continue
        m = re.match(r"^([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.+?);\s*(//.*)?$", line)
        if not m:
            continue
        name, expr = m.group(1), m.group(2)
        try:
            env[name] = eval(expr, {"__builtins__": {}}, env)
        except Exception:
            pass
    return env


# -D definitions passed to EVERY openscad call (main() adds BOARD_REV from
# --board-rev, pilink-u01).
GLOBAL_DEFS = []


def run_openscad(scad, out, defs=(), cwd=None):
    cmd = ["openscad", "-o", out]
    for d in list(GLOBAL_DEFS) + list(defs):
        cmd += ["-D", d]
    cmd.append(scad)
    p = subprocess.run(cmd, capture_output=True, text=True, cwd=cwd)
    log = p.stdout + p.stderr
    issues = [l for l in log.splitlines()
              if re.search(r"WARNING|ERROR|assert|Assertion|deprecated", l, re.I)]
    return p.returncode, issues, log


def strip_calls(src, dst, names):
    """Copy a .scad file without its top-level `name();` render calls so the
    module library can be included from a wrapper."""
    pat = re.compile(r"^(%s)\(\);\s*$" % "|".join(names))
    with open(src) as f, open(dst, "w") as g:
        for line in f:
            if not pat.match(line):
                g.write(line)


def load_stl(path):
    m = trimesh.load(path, force="mesh")
    m.merge_vertices()
    return m


# ------------------------------------------------------------------ geometry


def box(x0, x1, q0, q1, z0, z1):
    b = trimesh.creation.box(extents=[x1 - x0, q1 - q0, z1 - z0])
    b.apply_translation([(x0 + x1) / 2, (q0 + q1) / 2, (z0 + z1) / 2])
    return b


def cyl(x, q, z0, z1, d, sections=32):
    c = trimesh.creation.cylinder(radius=d / 2, height=z1 - z0, sections=sections)
    c.apply_translation([x, q, (z0 + z1) / 2])
    return c


def union(meshes):
    meshes = [m for m in meshes if m is not None]
    if not meshes:
        return None
    if len(meshes) == 1:
        return meshes[0]
    return trimesh.boolean.union(meshes, engine="manifold")


def mesh_volume(m):
    """|signed volume| from the divergence theorem, without trimesh's
    mass_properties: that also divides by the volume for center_mass, which
    raises a numpy divide-by-zero RuntimeWarning on a zero-volume mesh (e.g. an
    intersection that is only coincident faces on two perpendicular planes, so
    its bounding box is not flat)."""
    t = m.triangles
    return abs(float(np.einsum("ij,ij->i", t[:, 0], np.cross(t[:, 1], t[:, 2])).sum()) / 6.0)


def solid_bounds(m, min_vol=1e-3):
    """Bounds of the pieces of m that enclose real volume (boolean results can
    carry zero-volume coplanar-face sheets), or None if there are none."""
    if m is None or len(m.faces) == 0:
        return None
    pieces = [c for c in m.split(only_watertight=False) if mesh_volume(c) >= min_vol]
    if not pieces:
        return None
    return (np.min([c.bounds[0] for c in pieces], axis=0), np.max([c.bounds[1] for c in pieces], axis=0))


last_thickness = [0.0]
SLIVER_DEPTH_TOL = 0.02  # mm


def inter(a, b):
    """Return (volume, bbox-centre-or-None) of a intersect b."""
    if a is None or b is None:
        return 0.0, None
    lo = np.maximum(a.bounds[0], b.bounds[0])
    hi = np.minimum(a.bounds[1], b.bounds[1])
    if np.any(hi - lo <= 1e-6):
        return 0.0, None
    r = trimesh.boolean.intersection([a, b], engine="manifold")
    if r is None or len(r.faces) == 0:
        return 0.0, None
    # slivers thinner than 20 um are coincident-face / STL rounding contact, not overlap
    if np.min(r.bounds[1] - r.bounds[0]) < TOUCH_TOL:
        return 0.0, None
    v = mesh_volume(r)
    if v < 1e-6:
        return 0.0, None
    # penetration depth = smallest extent of the overlap's oriented bounding
    # box: ~the slab thickness for a flat sliver, ~the max depth for a wedge or
    # crescent (a mean thickness hides those; the 0.29mm PCB-corner overlap
    # had a 0.052mm mean)
    try:
        last_thickness[0] = float(r.bounding_box_oriented.primitive.extents.min())
    except Exception:
        last_thickness[0] = float(np.min(r.bounds[1] - r.bounds[0]))
    return v, ((r.bounds[0] + r.bounds[1]) / 2).round(1).tolist() + ["extent"] + (r.bounds[1] - r.bounds[0]).round(2).tolist()


def min_dist(a, b, n=20000):
    """Approximate minimum distance between two meshes (sampling-based, so it
    can overestimate by roughly the sample spacing; 0 => touching/overlap)."""
    from trimesh.proximity import closest_point

    def nearest(mesh, pts, chunk=2000):
        # In chunks: trimesh's closest_point gathers candidate triangles per
        # point, and for points far from the mesh (e.g. the USB-C corridor vs
        # the fins, ~19mm apart) that ran past 8 GB in one call and got the
        # whole check OOM-killed. Same result, bounded memory.
        return min(closest_point(mesh, pts[i:i + chunk])[1].min() for i in range(0, len(pts), chunk))

    pa = np.vstack([a.vertices, a.sample(n)])
    d1 = nearest(b, pa)
    lo, hi = a.bounds[0] - 6, a.bounds[1] + 6
    pb = np.vstack([b.vertices, b.sample(n * 10)])
    pb = pb[np.all((pb >= lo) & (pb <= hi), axis=1)]
    d2 = nearest(a, pb) if len(pb) else d1
    return float(min(d1, d2))


# --------------------------------------------------------------- PCB envelope

# Heights above the PCB surface, mm. Sources are noted; "assumed" = typical
# datasheet class value, not read from this project's own research.
HEIGHTS = [
    (r"C_0402|R_0402", 0.55),                 # 0402 cap/res typical max
    (r"0603", 0.95),                          # 0603 max
    (r"0805", 1.4),                           # 0805 cap/fuse, conservative
    (r"SOT-23-6", 1.45),
    (r"SOD-123", 1.35),
    (r"SOT-223", 1.8),
    (r"SOIC-8", 1.75),
    (r"USON-8", 0.6),
    (r"Crystal_SMD_3225", 0.9),
    (r"RP2350-QFN-80", 0.9),
    (r"LPS4018|CKCS4018", 1.8),               # 4x4x1.8 power inductors (assumed for Cenker)
    (r"SKRTL", 2.0),                          # Alps side-actuated SMD tact, assumed
    (r"FC-05B40P21H20", 2.0),                 # FPC connector, "H20" + proposal 6c "J501 ~2mm"
]
DEFAULT_H = 1.0
# EC11E18244AU terminal length measured from the mounting face to the tip:
# 3.5mm, the "3.5" dimension at the terminal end of the side view in Alps'
# EC11E Series catalogue, Drawing No.2 (tech.alpsalpine.com
# product_catalog_ec_01_ec11e_en_611f078659.pdf, update 2510). It starts at
# the housing's PCB-mounting face, so the protrusion past the board's back
# surface is 3.5 - board thickness (1.9 at 1.6mm).
ENCODER_LEAD_LEN = 3.5
# 2.54mm pin-header pin tail below the PCB: standard 3.0mm (assumed
# catalogue-class value, pilink-1x5; no J101 part drawing in this repo).
HEADER_TAIL_LEN = 3.0
TOUCH_TOL = 0.02  # mm

# pilink-s98: (LEAN_DEG, FLOAT_GAP, FRONT_FOOT_OFFSET) combinations the fin
# stand is re-rendered at; None = the file's default offset (6 since
# pilink-dfr, pads 6mm under the body; 0 = flush behind the rear-bottom edge
# before). Offset-0 pads would tip forward below LEAN ~23, so the lower leans
# give an explicit offset; every entry exercises the fin toe running on under
# the bottom wall. pilink-o9t: an optional 4th element is RAIL_OVERHANG (the
# fin's upright set back behind the front pad, the rail running on ahead of
# it); 0 when left out. Optional 5th / 6th: ROOT_RAKE (the upright's face
# raked forward, degrees; 0 when left out) and ROOT_RAKE_STYLE ("straight"
# when left out).
FIN_SWEEP = [(15, 0, 6), (15, 5, 6), (20, 0, 3), (25, 0, None), (25, 5, None),
             (30, 0, None), (30, 5, None), (40, 0, None),
             (30, 6, None, 6), (30, 6, None, 15), (15, 0, 6, 10),
             (30, 6, None, 10, 45), (30, 6, None, 10, 45, "curved"), (30, 6, None, 3, 20),
             (15, 0, 6, 10, 30, "curved")]


def sweep_entries():
    return [tuple(e) + (None, None, None, 0, 0, "straight")[len(e):] for e in FIN_SWEEP]


def sweep_key(lean, gap, off, ro=0, rk=0, st="straight"):
    return "bs_L%g_G%g" % (lean, gap) + ("" if off is None else "_F%g" % off) + ("" if not ro else "_R%g" % ro) + \
        ("" if not rk else "_K%g%s" % (rk, "c" if st == "curved" else ""))


def sweep_label(lean, gap, off, ro=0, rk=0, st="straight"):
    return "LEAN %g FLOAT %g" % (lean, gap) + ("" if off is None else " FRONT_FOOT_OFFSET %g" % off) + \
        ("" if not ro else " RAIL_OVERHANG %g" % ro) + ("" if not rk else " ROOT_RAKE %g %s" % (rk, st))

# Mass model for the tip-over estimate (pilink-s98). Printed parts are taken
# as solid (2mm walls are mostly perimeters); envelope boxes over-fill their
# components, hence the lower effective densities. g/cm3 == 1e-3 g/mm3.
DENSITY_PRINT = 1.24      # PLA (PETG 1.27)
DENSITY_FR4 = 1.85        # PCB slab
DENSITY_COMPONENT = 1.0   # courtyard x height boxes (mostly air around small parts)
DENSITY_DISPLAY = 1.35    # panel slab 59 x 42 x 2.2 (pilink-crd: as seated, less clip preload) -> ~7.4 g, a 2.4" TFT module class figure (assumed)
DENSITY_SCREW = 7.8       # M2 steel
DENSITY_BRASS = 8.5       # heat-set inserts (pilink-8hx.7)
# EC11E18244AU detent torque, N.mm: 10 +/- 7 mN.m (Alps datasheet, pilink-g8a;
# .research/findings/2026-11-15-encoder-ec11e18244au-specs.md) -> nominal, worst.
KNOB_DETENT_TORQUE_NMM = (10.0, 17.0)


def rot_x(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    m = np.eye(4)
    m[1, 1], m[1, 2], m[2, 1], m[2, 2] = c, -s, s, c
    return m


def face_to_world(lean, body_t):
    """Face frame (Z into the body from the outer face) -> back_shell.scad's
    world frame: mirror Z into the back-shell local frame (bz = BODY_T - Z),
    then rotate([-LEAN_DEG, 0, 0])."""
    mz = np.eye(4)
    mz[2, 2], mz[2, 3] = -1.0, body_t
    return rot_x(-lean) @ mz


def bottom_fill_section(bv, lean, gap):
    """back_shell.scad's bottom fill (pilink-8hx.11) as its exposed side-view
    section, world [(Z, Y), ...]: bed contact, chamfer up to the rim's bottom
    edge, the body's underside back to the rear-bottom edge, rear face down to
    the bed. None when the fill is off or not needed at this lean. Mirrors the
    FILL_* formulas in back_shell.scad."""
    ang = 90 - bv.get("PRINT_MAX_OVERHANG", 90)
    if not bv.get("BOTTOM_FILL", False) or ang <= lean:
        return None
    a, ta = math.radians(lean), math.tan(math.radians(ang))
    rim_z, rim_y = bv["BACK_RIM_BZ"] * math.cos(a), bv["BACK_RIM_BZ"] * math.sin(a)
    yb = -gap
    return [(yb / ta, yb), (rim_z - (rim_y - yb) / ta, yb), (rim_z, rim_y), (0.0, 0.0)]


def body_shadow(bv, lean, gap=0.0):
    """Everything a straight-on (horizontal, along -Z) front view cannot see
    because the body is in front of it: the body box (local [0,FACE_W] x
    [0,FACE_H] x [0,BODY_T], rounded corners ignored), leaned, swept 300mm
    back, plus the same sweep of the bottom fill under the bottom wall
    (pilink-8hx.11), which is part of the shell. Fin/pad material outside it
    is visible from the front."""
    # Grown by TOUCH_TOL so the shell's own outer faces sit strictly inside
    # it: coplanar faces otherwise leave zero-volume slivers in the difference
    # that spoil its bounds.
    t = TOUCH_TOL
    corners = np.array([[x, q, bz] for x in (-t, bv["FACE_W"] + t) for q in (-t, bv["FACE_H"] + t)
                        for bz in (-t, bv["BODY_T"] + t)])
    a = math.radians(lean)
    w = np.column_stack([corners[:, 0],
                         corners[:, 1] * math.cos(a) + corners[:, 2] * math.sin(a),
                         -corners[:, 1] * math.sin(a) + corners[:, 2] * math.cos(a)])
    shadow = trimesh.convex.convex_hull(np.vstack([w, w - [0, 0, 300]]))
    sec = bottom_fill_section(bv, lean, gap)
    if sec is None:
        return shadow
    # the fill's side faces: back_shell.scad FILL_X0 (FACET_CLIP with the
    # faceted corners of pilink-4pk, CORNER_R without)
    fx0 = bv["FACET_CLIP"] if bv.get("FACETED_CORNER_ENABLED") else bv["CORNER_R"]
    x0, x1 = fx0 - t, bv["FACE_W"] - fx0 + t
    f = np.array([[x, y - (t if y <= -gap + 1e-9 else 0.0), z + t] for x in (x0, x1) for z, y in sec])
    fill = trimesh.convex.convex_hull(np.vstack([f, f - [0, 0, 300]]))
    return trimesh.boolean.union([shadow, fill], engine="manifold")


def height_for(fpid):
    for pat, h in HEIGHTS:
        if re.search(pat, fpid):
            return h, True
    return DEFAULT_H, False


def build_envelope(pcb_path, ev):
    """Return dict name -> (mesh, side, note) in the face frame + metadata."""
    import pcbnew
    b = pcbnew.LoadBoard(pcb_path)
    pts = []
    for d in b.GetDrawings():
        if d.GetLayer() == pcbnew.Edge_Cuts:
            pts += [(d.GetStart().x / 1e6, d.GetStart().y / 1e6), (d.GetEnd().x / 1e6, d.GetEnd().y / 1e6)]
    ox, oy = min(p[0] for p in pts), min(p[1] for p in pts)
    bw = max(p[0] for p in pts) - ox
    bh = max(p[1] for p in pts) - oy
    thick = b.GetDesignSettings().GetBoardThickness() / 1e6
    meta = {"board_w": bw, "board_h": bh, "board_t": thick, "origin": [ox, oy]}

    X0 = ev["MARGIN_X"]
    QTOP = ev["QTOP"]              # Q of board y=0 (53)
    ZF = ev["Z_PCB_FRONT"]         # 8.25 (pilink-crd)
    ZB = ZF + thick                # PCB back surface (9.85)

    def fx(bx):
        return bx + X0

    def fq(by):
        return QTOP - by

    parts = {}
    parts["PCB"] = (box(fx(0), fx(bw), fq(bh), fq(0), ZF, ZB), "PCB", "board slab")

    def add_box(name, bx0, bx1, by0, by1, h, side, note):
        if side == "F":
            m = box(fx(bx0), fx(bx1), fq(by1), fq(by0), ZF - h, ZF)
        else:
            m = box(fx(bx0), fx(bx1), fq(by1), fq(by0), ZB, ZB + h)
        parts[name] = (m, side, note)

    unknown = []
    for f in b.GetFootprints():
        ref = f.GetReference()
        fpid = f.GetFPIDAsString().split(":")[-1]
        side = "B" if f.IsFlipped() else "F"
        cy = f.GetCourtyard(f.GetLayer())
        if cy.OutlineCount():
            bb = cy.BBox()
            bx0, bx1 = bb.GetX() / 1e6 - ox, (bb.GetX() + bb.GetWidth()) / 1e6 - ox
            by0, by1 = bb.GetY() / 1e6 - oy, (bb.GetY() + bb.GetHeight()) / 1e6 - oy
        else:
            bx0 = bx1 = by0 = by1 = None
        cx, cy_ = f.GetX() / 1e6 - ox, f.GetY() / 1e6 - oy
        if ref == "SW303":
            cx, cy_ = ev["ENCODER_BOARD"]  # footprint origin is not the shaft axis; use front_shell.scad's shaft centre

        if ref.startswith("H"):
            continue  # mounting holes: screws modelled separately
        if ref.startswith("SW30") and "PTS645" in fpid:
            # Body 6.2x6.2 up to (5.0 - 1.5) = 3.5 (PR #56 review's off-axis
            # relief, assumed) + actuator d3.5 to 5.0 (SWITCH_HEIGHT_ABOVE_PCB).
            add_box(ref + ".body", cx - 3.1, cx + 3.1, cy_ - 3.1, cy_ + 3.1, 3.5, side, "PTS645 body (assumed 6.2x6.2x3.5)")
            parts[ref + ".actuator"] = (cyl(fx(cx), fq(cy_), ZF - 5.0, ZF, 3.5), side, "PTS645 actuator d3.5 to 5.0")
            # pad/courtyard area (flat, 0.3 high) so neighbouring checks see the SMD footprint
            add_box(ref + ".pads", bx0, bx1, by0, by1, 0.3, side, "PTS645 courtyard, flat")
            continue
        if ref == "SW303":
            # Alps EC11E18244AU: body 12.0x11.6, housing 4.5, bushing d7 to 11.5,
            # shaft d6 to 24.5 (front_shell.scad constants / encoder finding).
            add_box(ref + ".housing", cx - 6.0, cx + 6.0, cy_ - 5.8, cy_ + 5.8, 4.5, side, "EC11 housing 12.0x11.6x4.5")
            parts[ref + ".bushing"] = (cyl(fx(cx), fq(cy_), ZF - 11.5, ZF, 7.0), side, "EC11 bushing d7 to 11.5 (d7 UNCONFIRMED)")
            shaft = cyl(fx(cx), fq(cy_), ZF - 24.5, ZF, 6.0, 64)
            # D-flat on +X, 4.5 across, over the last 10mm from the tip (knob.scad / encoder finding)
            flat = box(fx(cx) + 1.5, fx(cx) + 4, fq(cy_) - 4, fq(cy_) + 4, ZF - 24.5 - 1, ZF - 24.5 + 10)
            shaft = trimesh.boolean.difference([shaft, flat], engine="manifold")
            parts[ref + ".shaft"] = (shaft, side, "EC11 D-shaft d6, flat 4.5 across x 10mm from tip, to 24.5")
            # THT leads on the back: pad bbox, protrusion = ENCODER_LEAD_LEN - board thickness
            pb = [p.GetBoundingBox() for p in f.Pads() if p.GetDrillSize().x > 0]
            if pb:
                x0 = min(p.GetX() for p in pb) / 1e6 - ox
                x1 = max(p.GetX() + p.GetWidth() for p in pb) / 1e6 - ox
                y0 = min(p.GetY() for p in pb) / 1e6 - oy
                y1 = max(p.GetY() + p.GetHeight() for p in pb) / 1e6 - oy
                lead_out = ENCODER_LEAD_LEN - thick
                parts[ref + ".leads"] = (box(fx(x0), fx(x1), fq(y1), fq(y0), ZB, ZB + lead_out), "B",
                                         "EC11 THT leads, %.1f protrusion (Alps drawing 3.5 terminal length - %.1f board)" % (lead_out, thick))
            continue
        if ref in ("J101", "J102") and f.IsDNP():
            # pilink-cto: J101 is DNP (pads only; the 8.5mm-tall header would
            # pierce the 2mm face plate). Nothing is populated, so nothing to
            # check; the header is hand-fitted for bring-up with the shell open.
            # pilink-ogk: the J102 GPIO expansion header, same treatment.
            continue
        if ref == "J101":
            add_box(ref + ".plastic", bx0, bx1, by0, by1, 2.5, side, "2.54 header plastic 2.5")
            for k, pad in enumerate(sorted(f.Pads(), key=lambda p: p.GetNumber())):
                px, py = pad.GetPosition().x / 1e6 - ox, pad.GetPosition().y / 1e6 - oy
                parts["%s.pin%d" % (ref, k + 1)] = (
                    box(fx(px - 0.32), fx(px + 0.32), fq(py + 0.32), fq(py - 0.32), ZF - 8.5, ZF),
                    side, "header pin, ASSUMED 6.0 above plastic (8.5 total) -- UNVERIFIED")
                parts["%s.tail%d" % (ref, k + 1)] = (
                    box(fx(px - 0.32), fx(px + 0.32), fq(py + 0.32), fq(py - 0.32), ZB, ZB + HEADER_TAIL_LEN),
                    "B", "header pin tail, assumed %.1f" % HEADER_TAIL_LEN)
            continue
        if ref == "U201":
            bx, by = ev["U201_BODY_X"], ev["U201_BODY_Y"]
            add_box(ref + ".module", bx[0], bx[1], by[0], by[1], ev["U201_MODULE_H"], side, "ESP32 module body 18x19.2x3.2 (F.Fab, not courtyard)")
            ux, uy = ev["U201_UFL"]
            add_box(ref + ".ufl_plug", ux - 1.3, ux + 1.3, uy - 1.3, uy + 1.3, ev["UFL_PLUG_TOP_H"], side, "mated U.FL plug 2.6x2.6 to 3.3 above host PCB")
            continue
        if ref == "J401":
            # Shell 9.0 x 3.2 centred on the anchor (what the back shell's cutout
            # is sized for), 6.5 tall. The 9.1x5.4 courtyard is wider than the body.
            add_box(ref, cx - 4.5, cx + 4.5, cy_ - 1.6, cy_ + 1.6, 6.5, side, "USB-C shell 9.0x3.2x6.5 (courtyard 9.1x5.4 not used)")
            continue
        if bx0 is None:
            unknown.append(ref + " (no courtyard)")
            continue
        h, known = height_for(fpid)
        if not known:
            unknown.append("%s %s -> default %.1f" % (ref, fpid, DEFAULT_H))
        add_box(ref, bx0, bx1, by0, by1, h, side, "courtyard x %.2fmm%s" % (h, "" if known else " (DEFAULT height)"))

    # Mounting holes as drilled (pilink-8hx.7 compares them with the shells).
    meta["holes"] = {}
    for f in b.GetFootprints():
        if f.GetReference().startswith("H"):
            drilled = [p for p in f.Pads() if p.GetDrillSize().x > 0]
            if drilled:
                meta["holes"][f.GetReference()] = (drilled[0].GetPosition().x / 1e6 - ox,
                                                   drilled[0].GetPosition().y / 1e6 - oy,
                                                   drilled[0].GetDrillSize().x / 1e6)

    # Shell screws (pilink-8hx.7, common.scad): M2 socket head cap screw driven
    # from the back. Head (ISO 4762 max 3.8 x 2.0) in the back-shell counterbore,
    # bearing face at SCREW_SEAT_Z; shank d2 forward through the boss and the
    # PCB to the tip at SCREW_TIP_Z inside the front-shell insert. The brass
    # insert itself (knurl OD x length, flush with the standoff top = PCB front).
    for i, (hx, hy) in enumerate(ev["PCB_MOUNT_HOLES_BOARD"]):
        sz, tz = ev["SCREW_SEAT_Z"], ev["SCREW_TIP_Z"]
        parts["screw_H%d.head" % (i + 1)] = (cyl(fx(hx), fq(hy), sz, sz + ev["SCREW_HEAD_H"], ev["SCREW_HEAD_D"]), "S",
                                             "M2 socket head d%.1fx%.1f (ISO 4762 max)" % (ev["SCREW_HEAD_D"], ev["SCREW_HEAD_H"]))
        parts["screw_H%d.shank" % (i + 1)] = (cyl(fx(hx), fq(hy), tz, sz, ev["SCREW_D"]), "S",
                                              "M2x%g shank, tip at Z %.2f" % (ev["SCREW_LEN"], tz))
        parts["insert_H%d" % (i + 1)] = (cyl(fx(hx), fq(hy), ZF - ev["INSERT_LEN"], ZF, ev["INSERT_OD"]), "S",
                                         "M2 heat-set insert d%.1f x %.1f" % (ev["INSERT_OD"], ev["INSERT_LEN"]))

    # Display panel where it really sits (pilink-crd): in the front shell's
    # pocket, front face on the register at PANEL_FRONT_Z, PANEL_T (measured
    # 2.3) deep, board x PANEL_BOARD_X0..X1 (flipped: 29.38..88.38). This body
    # is PANEL_T - CLIP_PRELOAD thick (the flex clips' barbs reach
    # CLIP_PRELOAD into the full-thickness panel by design; that overlap is
    # checked on its own in main()), and starts 0.01 behind the register.
    px0, px1, py0, py1 = ev["PANEL_BOX"]
    z0, zt, pre = ev["PANEL_FRONT_Z"], ev["PANEL_T"], ev["CLIP_PRELOAD"]
    parts["DISPLAY"] = (box(fx(px0), fx(px1), fq(py1), fq(py0), z0 + 0.01, z0 + zt - pre - 0.02), "F",
                        "panel x%.2f-%.2f y%.0f-%.0f, Z %.2f..%.2f (PANEL_T %.2f less CLIP_PRELOAD %.2f)" % (
                            px0, px1, py0, py1, z0, z0 + zt - pre, zt, pre))
    # Its ribbon (pilink-crd; photo of the real panel, read by eye +/-0.5):
    # folded back round the knob-side edge in the relief (~1.5mm past the
    # frame) and lying behind the panel ~13mm in, over the stiffened
    # section's band (RIBBON_BAND_Q0..Q1 from the panel's bottom edge), an
    # assumed 0.6mm thick (0.3 flex + stiffener).
    rq0, rq1 = fq(py1) + ev["RIBBON_BAND"][0], fq(py1) + ev["RIBBON_BAND"][1]
    pb = z0 + zt
    fold = box(fx(px0) - 1.5, fx(px0), rq0, rq1, z0 + 0.3, pb + 0.6)
    behind = box(fx(px0) - 1.5, fx(px0) + 13.0, rq0, rq1, pb + 0.01, pb + 0.6)
    parts["RIBBON"] = (trimesh.boolean.union([fold, behind], engine="manifold"), "F",
                       "display ribbon folded behind the panel (photo estimate, 0.6 thick, band Q %.1f..%.1f)" % (rq0, rq1))
    # pilink-u01: on Rev B (pilink-jro) J501 sits under the panel in the tail
    # band, its entry face ~24mm in from the ribbon edge, and the tail runs
    # straight to it with no FPC extension. Envelope of that run: the 20.5mm
    # tail (PANEL_TAIL_FROM_EDGE from the panel's bottom edge) flat on the
    # panel's back from the fold to J501's knob-side courtyard edge, then an
    # S-bend down to J501's slot, ASSUMED to take the last RIBBON_DROP_RUN mm
    # and to reach down to 0.5mm off the PCB. An envelope, not a solid: it is
    # checked against the front shell and the other F-side parts, and left out
    # of the mass model. Rev A's J501 is reached through the bench FPC
    # extension (unmodelled), so only the fold estimate above applies there.
    if ev.get("BOARD_REV") == "B" and "J501" in parts:
        jx0 = parts["J501"][0].bounds[0][0]
        tq0, tq1 = fq(py1) + PANEL_TAIL_FROM_EDGE[0], fq(py1) + PANEL_TAIL_FROM_EDGE[1]
        flat = box(fx(px0) - 0.01, jx0, tq0, tq1, pb + 0.01, pb + 0.6)
        drop = box(jx0 - RIBBON_DROP_RUN, jx0, tq0, tq1, pb + 0.01, ZF - 0.5)
        parts["RIBBON_TAIL"] = (trimesh.boolean.union([flat, drop], engine="manifold"), "F",
                                "Rev B display tail run, fold -> J501 at face X %.2f (Q %.1f..%.1f, %.1fmm S-bend down to Z %.2f; "
                                "envelope, ASSUMED)" % (jx0, tq0, tq1, RIBBON_DROP_RUN, ZF - 0.5))
    return parts, meta, unknown


# ------------------------------------------- orientation / access direction
# pilink-ebd: SW101/SW102 shipped with their actuators facing into the board
# (pilink-95d) and J501 was laid out for a panel orientation it does not mate
# with (pilink-xaq, pilink-jro). Nothing checked which WAY a part faces. These
# checks read the direction each direction-sensitive part really faces off its
# pads on the board, not off rotation numbers, so a footprint swap, flip or
# rotation is followed. They compare it with what the enclosure expects.
# A check named in ORIENT_KNOWN that fails is reported KNOWN, tracked by that
# bead and not counted as a FAIL. A listed check that passes is a WARN, so the
# entry gets removed with the fix. Diode/LED/inductor polarity (pad 1 = K, the
# L101 dot) is a PCB-only rule: hardware/scripts/netlist_check.py.
ORIENT_KNOWN = {
    "SW101 actuator faces its top-wall pinhole": "pilink-95d",
    "SW102 actuator faces its top-wall pinhole": "pilink-95d",
}
# pilink-u01: known on the fabricated Rev A board only (git tag rev-a), which
# will not change; pilink-jro fixed them for Rev B. Merged into ORIENT_KNOWN
# when checking with --board-rev A.
ORIENT_KNOWN_REV = {
    "A": {
        "J501 pad row inside the panel tail band": "pilink-jro (Rev A board; fixed in Rev B)",
        "J501 entry face within the ribbon's J-fold reach": "pilink-jro (Rev A board, needs the bench FPC extension; fixed in Rev B)",
        "board panel outline matches the enclosure panel": "pilink-jro (Rev A board's stale place.py PANEL outline; fixed in Rev B)",
    },
    "B": {},
}
# CFAF240320A0 tail as mounted (display_mount.scad ribbon-relief comment; photo
# of the real panel, 2026-12-05, +/-0.5): 20.5mm wide, 3.5..24mm from the
# panel's bottom edge with the ribbon on the knob side. Turned 180 degrees
# (ribbon on the button side), that is 3.5..24mm from the top edge.
PANEL_TAIL_FROM_EDGE = (3.5, 24.0)
PANEL_TAIL_TOL = 0.5      # photo reading
# pilink-u01: run the Rev B tail takes to bend from the panel's back down to
# J501's slot (ASSUMED, not measured; see build_envelope's RIBBON_TAIL).
RIBBON_DROP_RUN = 4.0
# The envelope's last mm cross the 0402s next to J501's entry face (C111, C112,
# C118) and U101's courtyard edge: whether the real tail clears them hangs on
# J501's slot height (unknown) and the bend. Only THESE refs report KNOWN, and
# only while their overlap stays within what the bead recorded (in total
# 1.74 mm3, 0.40mm deep, + rounding); any other ref in the tail's path, or a
# bigger overlap, FAILs. A listed ref that no longer overlaps WARNs, so the
# fix removes it.
TAIL_KNOWN = {"refs": {"C111", "C112", "C118", "U101"}, "bead": "pilink-1gi",
              "max_vol": 1.75, "max_depth": 0.41}
# J-fold reach (product-layout proposal 6c, pilink-0o2): 33.05mm of free FPC
# from the frame edge to the tail end, ~5.5mm of it in the fold, so J501's
# insertion face sits ~24mm in from the panel's ribbon edge, +/-2mm of slack
# in the fold. Further in needs the FPC extension the bench used (pilink-jro).
J501_INSET, J501_INSET_TOL = 24.0, 2.0
# Panel pin 1 position (CFAF240320A0 datasheet p.5, as checked in pilink-xaq):
# the numbered view is the REAR view, tail down, pin 40 left and pin 1 right.
# From the front with the tail leaving the left (knob) edge, pin 1 is at the
# top; leaving the right edge, it is at the bottom. A J-fold behind the panel
# folds about a vertical line, so the top-to-bottom order is the same at J501.
# ESP32-WROOM-32E/32UE datasheet v2.1, Fig. 11 (pilink-bl2, antenna_mount.scad):
# U.FL centre 3.27mm in from the module's long edge on the pin 25-38 side and
# 3.07mm in from the antenna-end edge.
UFL_FROM_PIN38_EDGE, UFL_FROM_ANTENNA_EDGE = 3.27, 3.07
UFL_TOL = 0.3


def orientation_checks(rec, failed, pcb_path, fv, bv, board_rev):
    """Expected vs actual facing direction of every direction-sensitive part
    (pilink-ebd). Board-local frame: x right, y DOWN the face, seen from the
    front (F.Cu). board_rev ("A"/"B", pilink-u01) picks the rev-specific
    known failures and which J401 position the back shell was rendered for."""
    known_map = dict(ORIENT_KNOWN, **ORIENT_KNOWN_REV[board_rev])
    import pcbnew
    b = pcbnew.LoadBoard(pcb_path)
    pts = []
    for d in b.GetDrawings():
        if d.GetLayer() == pcbnew.Edge_Cuts:
            pts += [(d.GetStart().x / 1e6, d.GetStart().y / 1e6), (d.GetEnd().x / 1e6, d.GetEnd().y / 1e6)]
    ox, oy = min(p[0] for p in pts), min(p[1] for p in pts)

    def loc(v):
        return v.x / 1e6 - ox, v.y / 1e6 - oy

    def centroid(f, pred):
        c = [loc(p.GetPosition()) for p in f.Pads() if pred(p.GetNumber())]
        return (sum(x for x, _ in c) / len(c), sum(y for _, y in c) / len(c)) if c else None

    def fab_box(f):
        """Fab-layer outline of the body (shapes only, stroke width removed)."""
        lid = pcbnew.B_Fab if f.IsFlipped() else pcbnew.F_Fab
        x0 = y0 = 1e9
        x1 = y1 = -1e9
        for g in f.GraphicalItems():
            if g.GetLayer() != lid or not isinstance(g, pcbnew.PCB_SHAPE):
                continue
            r, w = g.GetBoundingBox(), g.GetWidth() / 2e6
            x0, x1 = min(x0, r.GetX() / 1e6 - ox + w), max(x1, r.GetRight() / 1e6 - ox - w)
            y0, y1 = min(y0, r.GetY() / 1e6 - oy + w), max(y1, r.GetBottom() / 1e6 - oy - w)
        return x0, x1, y0, y1

    def unit(a, c):
        dx, dy = c[0] - a[0], c[1] - a[1]
        n = math.hypot(dx, dy)
        return dx / n, dy / n

    def word(d):
        names = {(0, -1): "-y (up, toward the top edge)", (0, 1): "+y (down, toward the bottom edge)",
                 (-1, 0): "-x (left, toward the knob)", (1, 0): "+x (right, toward the buttons)"}
        k = min(names, key=lambda a: (a[0] - d[0]) ** 2 + (a[1] - d[1]) ** 2)
        return "%s [%+.2f, %+.2f]" % (names[k], d[0], d[1])

    def verdict(name, ok, detail):
        known = known_map.get(name)
        if ok:
            rec(name, "WARN" if known else "OK", detail + (
                "; passes but is still listed as known (%s): remove it from ORIENT_KNOWN(_REV)" % known if known else ""))
        elif known:
            rec(name, "KNOWN", detail + " -- tracked by " + known)
        else:
            rec(name, "FAIL", detail)
            failed.append(name)

    fps = {f.GetReference(): f for f in b.GetFootprints()}

    # --- the panel rectangle place.py draws on User.Comments (its PANEL
    # constant, used for the panel-shadow rule) must be the panel as the
    # enclosure mounts it (common.scad PANEL_BOARD_*); it was stale after
    # the pilink-crd flip until pilink-jro.
    rects = [d for d in b.GetDrawings() if d.GetLayer() == pcbnew.Cmts_User
             and isinstance(d, pcbnew.PCB_SHAPE) and d.GetShape() == pcbnew.SHAPE_T_RECT]
    want = (fv["PANEL_BOARD_X0"], fv["PANEL_BOARD_X1"], fv["PANEL_BOARD_Y0"], fv["PANEL_BOARD_Y1"])
    if len(rects) != 1:
        verdict("board panel outline matches the enclosure panel", False,
                "%d rectangles on User.Comments, expected place.py's one panel outline" % len(rects))
    else:
        (ax, ay), (bx, by) = loc(rects[0].GetStart()), loc(rects[0].GetEnd())
        got = (min(ax, bx), max(ax, bx), min(ay, by), max(ay, by))
        verdict("board panel outline matches the enclosure panel", max(abs(g - w) for g, w in zip(got, want)) <= 0.05,
                "User.Comments x %.2f..%.2f y %.2f..%.2f (place.py PANEL); common.scad PANEL_BOARD_* "
                "x %.2f..%.2f y %.2f..%.2f" % (got + want))

    def get(ref, fp_pat, what):
        f = fps.get(ref)
        if f is None or not re.search(fp_pat, f.GetFPIDAsString()):
            verdict("%s footprint has a direction rule" % ref, False,
                    "%s is %s, not %s: add its %s rule to orientation_checks()" % (
                        ref, f.GetFPIDAsString() if f else "missing", fp_pat, what))
            return None
        return f

    # --- side-actuated SW101/SW102: the stem must point at the top-wall
    # pinhole (front_shell.scad pinhole_cutouts(), at board x SW10x_BOARD[0]).
    # Alps SKRTLAE010 footprint: signal pads "1" on the terminal side, "MP"
    # tabs on the stem side; the Fab outline must reach further on the tab
    # side (the stem), which is checked too. The real boards agree (pilink-95d).
    for ref, key in (("SW101", "SW101_BOARD"), ("SW102", "SW102_BOARD")):
        f = get(ref, "SKRTLAE010", "actuator-direction")
        if f is None:
            continue
        term, tabs = centroid(f, lambda n: n == "1"), centroid(f, lambda n: n == "MP")
        d = unit(term, tabs)
        x0, x1, y0, y1 = fab_box(f)
        corners = [(x, y) for x in (x0, x1) for y in (y0, y1)]
        mid = ((term[0] + tabs[0]) / 2, (term[1] + tabs[1]) / 2)
        reach = [((x - mid[0]) * d[0] + (y - mid[1]) * d[1]) for x, y in corners]
        if max(reach) <= -min(reach):
            verdict("%s footprint has a direction rule" % ref, False,
                    "Fab outline does not reach further on the MP-tab side: the stem-side rule no longer fits this footprint")
            continue
        tip_y = mid[1] + max(reach) * d[1] if abs(d[1]) > 0.9 else None
        stem_x, hole_x = (x0 + x1) / 2, fv[key][0]
        ok = d[1] < -0.9 and abs(stem_x - hole_x) <= 0.5
        verdict("%s actuator faces its top-wall pinhole" % ref, ok,
                "stem points %s%s; pinhole x %.2f vs stem x %.2f" % (
                    word(d), "" if tip_y is None else ", tip at board y %.2f" % tip_y, hole_x, stem_x))

    # --- parts that act or mate along the board normal: which side they are on
    # decides whether they face the face plate or the back shell.
    normal = [("SW303", "EC11E.*Vertical", "F", "encoder shaft through the face bore"),
              ("J401", "TYPE-C-31-D", "B", "vertical receptacle opens through the back shell"),
              ("U201", "ESP32-WROOM-32UE", "B", "module top (U.FL) faces the back shell relief pocket")]
    normal += [(r, "PTS645", "F", "top-actuated plunger under its face button") for r in ("SW305", "SW306", "SW307", "SW308")]
    for ref, pat, side, why in normal:
        f = get(ref, pat, "mating/actuation side")
        if f is None:
            continue
        got = "B" if f.IsFlipped() else "F"
        verdict("%s on %s.Cu" % (ref, side), got == side, "on %s.Cu: %s" % (got, why))

    # --- J401 where back_shell.scad puts the USB-C opening for this
    # BOARD_REV (pilink-u01): catches checking a Rev A shell against the Rev B
    # board or the other way round, and a J401 move the shell has not followed.
    f = get("J401", "TYPE-C-31-D", "position")
    if f is not None:
        jx, jy = loc(f.GetPosition())
        want = {r: bv.get("J401_BOARD_REV_" + r) for r in ("A", "B")}
        ax, ay = want[board_rev]
        other = [r for r, w in want.items() if r != board_rev and w and math.hypot(jx - w[0], jy - w[1]) <= 0.05]
        verdict("J401 where the back shell's USB-C opening is (BOARD_REV %s)" % board_rev,
                math.hypot(jx - ax, jy - ay) <= 0.05,
                "board J401 at (%.2f, %.2f); back_shell J401_BOARD_REV_%s (%.2f, %.2f)%s" % (
                    jx, jy, board_rev, ax, ay,
                    "; this board matches Rev %s: run with --board-rev %s" % (other[0], other[0]) if other else ""))

    # --- U201: antenna end toward the top wall (antenna mount, pigtail notch),
    # and the U.FL where back_shell.scad / antenna_mount.scad assume it.
    f = get("U201", "ESP32-WROOM-32UE", "antenna-end")
    if f is not None:
        far = centroid(f, lambda n: n.isdigit() and 15 <= int(n) <= 24)
        d = unit(far, centroid(f, lambda n: n in ("1", "38")))
        verdict("U201 antenna end toward the top wall", d[1] < -0.9, "antenna end points %s" % word(d))
        x0, x1, y0, y1 = fab_box(f)
        p38 = centroid(f, lambda n: n == "38")
        if abs(d[1]) >= abs(d[0]):
            uy = y0 + UFL_FROM_ANTENNA_EDGE if d[1] < 0 else y1 - UFL_FROM_ANTENNA_EDGE
            ux = x0 + UFL_FROM_PIN38_EDGE if p38[0] < (x0 + x1) / 2 else x1 - UFL_FROM_PIN38_EDGE
        else:
            ux = x0 + UFL_FROM_ANTENNA_EDGE if d[0] < 0 else x1 - UFL_FROM_ANTENNA_EDGE
            uy = y0 + UFL_FROM_PIN38_EDGE if p38[1] < (y0 + y1) / 2 else y1 - UFL_FROM_PIN38_EDGE
        ax, ay = bv["U201_UFL_BOARD_ASSUMED"]
        verdict("U201 U.FL where the shells assume it", math.hypot(ux - ax, uy - ay) <= UFL_TOL,
                "from the pads + datasheet Fig. 11: (%.2f, %.2f); back_shell U201_UFL_BOARD_ASSUMED (%.2f, %.2f)" % (
                    ux, uy, ax, ay))

    # --- J501 vs the panel's ribbon. Which edge the ribbon leaves from is read
    # off the enclosure: the panel sits off the window centre toward its wide
    # ribbon border (common.scad AA_INSET_RIBBON).
    f = get("J501", "FC-05B40P21H20", "cable-entry")
    if f is not None:
        px0, px1, py0, py1 = fv["PANEL_BOARD_X0"], fv["PANEL_BOARD_X1"], fv["PANEL_BOARD_Y0"], fv["PANEL_BOARD_Y1"]
        win_cx = fv["FACE_W"] / 2 - fv["MARGIN_X"]
        rs = -1 if (px0 + px1) / 2 < win_cx else 1
        side = "knob (-x)" if rs < 0 else "button (+x)"
        # FC-05B40P21H20 is a back-flip part: the cable enters on the side
        # opposite its contact leads (BXCONN drawing BX-CN-001-A, pilink-xaq).
        contacts = [(loc(p.GetPosition()), p) for p in f.Pads() if p.GetNumber().isdigit()]
        sig = centroid(f, lambda n: n.isdigit())
        x0, x1, y0, y1 = fab_box(f)
        entry = unit(sig, ((x0 + x1) / 2, (y0 + y1) / 2))
        verdict("J501 cable entry faces the panel ribbon edge", entry[0] * rs > 0.9,
                "ribbon on the %s side (panel centre x %.2f, window %.2f); cable enters from %s" % (
                    side, (px0 + px1) / 2, win_cx, word(entry)))
        # Panel pin 1 is LED_A, the backlight anode rail = D501's cathode net.
        knet = [p.GetNetname() for p in fps["D501"].Pads() if p.GetNumber() == "1"][0]
        p1 = [xy for xy, p in contacts if p.GetNetname() == knet]
        ys = [xy[1] for xy, _ in contacts]
        xs = [xy[0] for xy, _ in contacts]
        row0, row1 = min(ys), max(ys)
        want_top = rs < 0
        if max(xs) - min(xs) > row1 - row0:
            verdict("J501 panel pin 1 (LED_A) at the panel pin-1 end", False,
                    "the contact row runs along x (%.2f..%.2f), not along the ribbon edge (y)" % (min(xs), max(xs)))
        elif len(p1) != 1:
            verdict("J501 panel pin 1 (LED_A) at the panel pin-1 end", False,
                    "%d J501 contacts on %s (D501 cathode), expected 1" % (len(p1), knet))
        else:
            at_top = p1[0][1] < (row0 + row1) / 2
            verdict("J501 panel pin 1 (LED_A) at the panel pin-1 end", at_top == want_top,
                    "LED_A (%s) contact at board y %.2f, the %s end of the row y %.2f..%.2f; "
                    "panel pin 1 comes in at the %s" % (
                        knet, p1[0][1], "top" if at_top else "bottom", row0, row1, "top" if want_top else "bottom"))
        a, c = PANEL_TAIL_FROM_EDGE
        band = (py1 - c, py1 - a) if rs < 0 else (py0 + a, py0 + c)
        pw = 0.15   # half the 0.3mm contact pad
        inside = band[0] - PANEL_TAIL_TOL <= row0 - pw and row1 + pw <= band[1] + PANEL_TAIL_TOL
        verdict("J501 pad row inside the panel tail band", inside,
                "tail board y %.2f..%.2f (centre %.2f), pad row y %.2f..%.2f (centre %.2f): %.1f mm off" % (
                    band[0], band[1], sum(band) / 2, row0 - pw, row1 + pw, (row0 + row1) / 2,
                    (row0 + row1) / 2 - sum(band) / 2))
        face = x0 if entry[0] < 0 else x1
        edge = px0 if rs < 0 else px1
        verdict("J501 entry face within the ribbon's J-fold reach", abs(abs(face - edge) - J501_INSET) <= J501_INSET_TOL,
                "%.1f mm in from the ribbon edge (entry face x %.2f, ribbon edge x %.2f), want %.0f +/- %.0f "
                "(datasheet FPC length less the fold); not yet checked against a real panel's tail" % (
                    abs(face - edge), face, edge, J501_INSET, J501_INSET_TOL))

    f = fps.get("J101")
    if f is not None and f.IsDNP():
        rec("J101 SWD header", "INFO", "DNP (pilink-cto): pads only, hand-fitted with the shell open; nothing to check")
    f = fps.get("J102")
    if f is not None and f.IsDNP():
        rec("J102 GPIO header", "INFO", "DNP (pilink-ogk): pads only, hand-fitted with the shell open; nothing to check")


# ------------------------------------------------- shell fasteners (8hx.7)


def hole_by_rays(mesh, xy, z, r, tol_r=0.15):
    """Centre and radius of the round hole in mesh around xy at the plane Z = z,
    from horizontal rays cast both ways along 4 directions from xy (each
    opposite pair gives the centre's offset along that direction; least
    squares over the 4). None if a ray misses or the radius is not r +/- tol_r
    (i.e. xy is not inside a hole of that size). (A section + loop traversal
    would need networkx, which the preview image lacks.)"""
    xy = np.asarray(xy, float)
    U, offs, rads = [], [], []
    for k in range(4):
        a = math.radians(k * 45.0 + 11.25 / 2)   # between the $fn=32 vertices
        u = np.array([math.cos(a), math.sin(a)])
        d1 = ray_hit(mesh, [xy[0], xy[1], z], [u[0], u[1], 0])
        d2 = ray_hit(mesh, [xy[0], xy[1], z], [-u[0], -u[1], 0])
        if d1 is None or d2 is None:
            return None
        U.append(u)
        offs.append((d1 - d2) / 2)
        rads.append((d1 + d2) / 2)
    c = np.linalg.lstsq(np.array(U), np.array(offs), rcond=None)[0]
    rr = float(np.mean(rads))
    if abs(rr - r) > tol_r:
        return None
    return xy + c, rr


def ray_hit(mesh, origin, direction):
    """Distance along a ray to its first hit on mesh, or None."""
    origin, direction = np.asarray(origin, float), np.asarray(direction, float)
    locs, _, _ = mesh.ray.intersects_location([origin], [direction], multiple_hits=True)
    if len(locs) == 0:
        return None
    d = (locs - origin) @ direction
    d = d[d > 1e-6]
    return float(d.min()) if len(d) else None


def ray_far(mesh, origin, direction):
    """(distance, point) of a ray's LAST hit on mesh (the outer skin, for a
    ray cast from inside a shell's cavity outward), or (None, None)."""
    origin, direction = np.asarray(origin, float), np.asarray(direction, float)
    locs, _, _ = mesh.ray.intersects_location([origin], [direction], multiple_hits=True)
    if len(locs) == 0:
        return None, None
    d = (locs - origin) @ direction
    keep = d > 1e-6
    if not keep.any():
        return None, None
    k = int(np.argmax(np.where(keep, d, -np.inf)))
    return float(d[k]), locs[k]


def seam_outline_step_check(rec, failed, fv, bv, front, back):
    """pilink-4pk: the outer silhouettes of the two shells either side of the
    seam must match at every corner (with the faceted corners, a clip on one
    shell and a round on the other steps by ~0.17mm).
    Horizontal rays from each corner's arc centre (inside both cavities) sweep
    the corner; the last hit is the outer skin. Front sampled 0.3mm in front of
    its rim, back 0.3mm behind its own rim (Z = BODY_T - BACK_RIM_BZ).
    Rays whose back hit lies below the bottom face (Q < 0) land on the bottom
    fill (pilink-8hx.11), which by design hangs under the bottom wall right up
    to the rim; they are skipped and counted."""
    r = bv["CORNER_R"]
    W, H = bv["FACE_W"], bv["FACE_H"]
    zf = fv["FRONT_SHELL_DEPTH"] - 0.3
    zb = bv["BODY_T"] - bv["BACK_RIM_BZ"] + 0.3
    corners = (("top-left", (r, H - r), 90), ("top-right", (W - r, H - r), 0),
               ("bottom-left", (r, r), 180), ("bottom-right", (W - r, r), 270))
    worst = 0.0
    parts_ = []
    skipped = 0
    for name, (cx, cq), a0 in corners:
        steps = []
        for k in range(45):                      # 1, 3, .. 89 deg into the corner's 90
            a = math.radians(a0 + 1.0 + k * 2.0)
            d = [math.cos(a), math.sin(a), 0.0]
            f, _ = ray_far(front, [cx, cq, zf], d)
            b, pb = ray_far(back, [cx, cq, zb], d)
            if f is None or b is None:
                rec("seam outline step (front vs back silhouette)", "FAIL", "a ray missed at the %s corner" % name)
                failed.append("seam outline step")
                return
            if pb[1] < -1e-3:
                skipped += 1
                continue
            steps.append(f - b)
        m = max(steps, key=abs)
        worst = max(worst, abs(m))
        parts_.append("%s %+.3f" % (name, m))
    ok = worst <= 0.02
    rec("seam outline step (front vs back silhouette, all 4 corners)", "OK" if ok else "WARN",
        "max |front - back| per corner, mm (+ = front proud): %s (%d of 180 rays on the bottom fill, skipped); toggles front %s / back %s" % (
            ", ".join(parts_), skipped, fv.get("FACETED_CORNER_ENABLED"), bv.get("FACETED_CORNER_ENABLED")))


def printed_front_handedness_checks(rec, failed, fv, printed, pcb_path, ev):
    """pilink-8hx.9: the printed front shell (front_shell.scad rendered as-is,
    i.e. front_shell_printable()) must not be the mirror image of the board.

    Viewed from the front (from -Z, Q up) a right-handed model's X runs right
    -> left, so a part at board x must sit at model X = FACE_W - (x + MARGIN_X)
    in the STL. Positions come straight from the .kicad_pcb (F.Cu, every part
    checked here is front-side): courtyard centres of SW303 and SW305..SW308
    (the knob bore and the A/B/X/Y bores, through the face plate) and the
    H1..H4 hole centres (insert standoffs). Each is probed at the expected
    printed position, and at the un-mirrored one for the report."""
    import pcbnew
    b = pcbnew.LoadBoard(pcb_path)
    pts = []
    for d in b.GetDrawings():
        if d.GetLayer() == pcbnew.Edge_Cuts:
            pts += [(d.GetStart().x / 1e6, d.GetStart().y / 1e6), (d.GetEnd().x / 1e6, d.GetEnd().y / 1e6)]
    ox, oy = min(p[0] for p in pts), min(p[1] for p in pts)
    W, FT, ZF = fv["FACE_W"], fv["FACE_T"], fv["FRONT_SHELL_DEPTH"]
    r_ann = (fv["INSERT_HOLE_D"] / 2 + fv["STANDOFF_OD"] / 2) / 2   # on the standoff top, off the pocket

    def bore_open(x, q):
        # A ray from in front of the face along +Z: a bore lets it through the plate.
        h = ray_hit(printed, [x, q, -1.0], [0, 0, 1])
        return h is None or h - 1.0 >= FT - 0.05

    def standoff_top(x, q):
        h = ray_hit(printed, [x + r_ann, q, ZF + 3.0], [0, 0, -1])
        return None if h is None else ZF + 3.0 - h

    fps = {f.GetReference(): f for f in b.GetFootprints()}
    for ref in ("SW303", "SW305", "SW306", "SW307", "SW308", "H1", "H2", "H3", "H4"):
        f = fps.get(ref)
        if f is None:
            rec("printed front shell handedness: " + ref, "FAIL", "not on the board")
            failed.append("handedness " + ref)
            continue
        if f.IsFlipped():
            rec("printed front shell handedness: " + ref, "FAIL", "on B.Cu, expected F.Cu")
            failed.append("handedness " + ref)
            continue
        if ref.startswith("H"):
            bx, by = f.GetX() / 1e6 - ox, f.GetY() / 1e6 - oy
        else:
            bb = f.GetCourtyard(f.GetLayer()).BBox()
            bx = (bb.GetX() + bb.GetWidth() / 2) / 1e6 - ox
            by = (bb.GetY() + bb.GetHeight() / 2) / 1e6 - oy
        fx, q = bx + ev["MARGIN_X"], ev["QTOP"] - by
        px = W - fx   # where the front view's face X lands in the right-handed STL
        if ref.startswith("H"):
            zt, zw = standoff_top(px, q), standoff_top(fx, q)
            ok = zt is not None and abs(zt - ZF) < 0.05
            detail = "board (%.2f, %.2f) -> face X %.2f -> STL X %.2f: standoff top Z %s (want %.2f); un-mirrored X %.2f: Z %s" % (
                bx, by, fx, px, "none" if zt is None else "%.2f" % zt, ZF, fx, "none" if zw is None else "%.2f" % zw)
        else:
            ok = bore_open(px, q) and not bore_open(fx, q)
            detail = "board (%.2f, %.2f) -> face X %.2f -> STL X %.2f: bore %s; un-mirrored X %.2f: %s" % (
                bx, by, fx, px, "open" if bore_open(px, q) else "SOLID", fx, "open" if bore_open(fx, q) else "solid plate")
        rec("printed front shell handedness: " + ref, "OK" if ok else "FAIL", detail)
        if not ok:
            failed.append("handedness " + ref)


def printed_antenna_handedness_check(rec, failed, av, placed, ev, parts):
    """pilink-atv: the printed antenna mount (antenna_mount_printable(), placed
    by a rotation) must put its cable channel + strain-relief clip where the
    pigtail route needs them: in the FRONT cavity (Z < PCB front), where the
    cable arrives through the top-wall notch, and at the land's right end
    (exit CABLE_CHANNEL_EXIT_X_INSET in from MOUNT_X_MAX), toward U201's U.FL
    and the notch. Only the channel boss and clip reach below the board's top
    edge (Q < QTOP), so those vertices locate them. The U.FL X comes from the
    PCB envelope (U201 courtyard on the .kicad_pcb)."""
    v = placed.vertices[placed.vertices[:, 1] < ev["QTOP"] - 1e-6]
    if not len(v):
        rec("printed antenna mount handedness", "FAIL", "no channel/clip geometry below the board top edge")
        failed.append("antenna handedness")
        return
    cx = (v[:, 0].min() + v[:, 0].max()) / 2
    want_x = av["MOUNT_X_MAX"] - av["CABLE_CHANNEL_EXIT_X_INSET"]
    zmax = v[:, 2].max()
    ub = parts["U201.ufl_plug"][0].bounds
    ufl_x = (ub[0][0] + ub[1][0]) / 2
    front_ok = zmax < ev["Z_PCB_FRONT"]
    x_ok = abs(cx - want_x) < 0.05 and cx > (av["MOUNT_X_MIN"] + av["MOUNT_X_MAX"]) / 2
    rec("printed antenna mount handedness (channel+clip side and end)", "OK" if front_ok and x_ok else "FAIL",
        "channel+clip at face X %.2f..%.2f (centre %.2f, want %.2f = right end; U.FL plug X %.2f from the PCB, notch X %.0f..%.0f), "
        "Z %.2f..%.2f (%s cavity, PCB front Z %.2f)" % (
            v[:, 0].min(), v[:, 0].max(), cx, want_x, ufl_x, av["PIGTAIL_NOTCH_X0"], av["PIGTAIL_NOTCH_X1"],
            v[:, 2].min(), zmax, "front" if front_ok else "BACK", ev["Z_PCB_FRONT"]))
    if not (front_ok and x_ok):
        failed.append("antenna handedness")


def display_retention_checks(rec, failed, check, fv, ev, front, part):
    """pilink-crd: the panel is held by the front shell (display_mount.scad).
    The full-thickness panel may overlap the shell ONLY at the two clip
    barbs, and by no more than CLIP_PRELOAD (their designed preload); the
    folded ribbon must clear the shell; the panel must not be able to fall
    out backwards (a ray from behind each edge region hits a retainer)."""
    MX, QT = ev["MARGIN_X"], ev["QTOP"]
    px0, px1, py0, py1 = ev["PANEL_BOX"]
    X0, X1, Q0, Q1 = px0 + MX, px1 + MX, QT - py1, QT - py0
    z0, zt = fv["PANEL_FRONT_Z"], fv["PANEL_T"]
    full = box(X0, X1, Q0, Q1, z0 + 0.01, z0 + zt)
    r = trimesh.boolean.intersection([full, front], engine="manifold")
    pieces = [] if r is None or len(r.faces) == 0 else [c for c in r.split(only_watertight=False) if mesh_volume(c) > 1e-4]
    bx0, bx1 = fv["CLIP_CX"] - fv["CLIP_BARB_LEN"] / 2, fv["CLIP_CX"] + fv["CLIP_BARB_LEN"] / 2
    bad = []
    for c in pieces:
        lo, hi = c.bounds
        at_barb = lo[0] >= bx0 - 0.02 and hi[0] <= bx1 + 0.02 and (hi[1] <= Q0 + 0.6 or lo[1] >= Q1 - 0.6)
        if not at_barb or zt + z0 - lo[2] > fv["CLIP_PRELOAD"] + 0.02:
            bad.append("(%.2f..%.2f, %.2f..%.2f, Z %.2f..%.2f)" % (lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
    vol = sum(mesh_volume(c) for c in pieces)
    rec("display panel (full %.2f thick) vs front shell: only the clip barbs, <= CLIP_PRELOAD" % zt, "FAIL" if bad else "OK",
        "%d overlap piece(s), %.3f mm3 in all%s" % (len(pieces), vol, ("; OUTSIDE the barbs: " + ", ".join(bad)) if bad else
                                                     " (barb ramps, the clips' designed preload of %.2f)" % fv["CLIP_PRELOAD"]))
    if bad:
        failed.append("display panel vs front shell (outside the clip barbs)")
    if len(pieces) != 2 and fv["CLIP_PRELOAD"] > 0.02:
        rec("display clips engage both long edges", "FAIL", "%d barb overlap pieces, want 2" % len(pieces))
        failed.append("display clips engage")
    check("display ribbon fold (photo estimate) vs front shell", part("RIBBON"), front, dist=True,
          note="(relief on the knob-side edge)")
    # Retention from behind: a ray cast backward (+Z) from inside the panel's
    # outline over each retainer must meet the shell within PANEL_BACK_GAP
    # (lip) or CLIP_PRELOAD (barbs) of the panel's back face.
    zb = z0 + zt - 0.05
    probes = {
        "button-side lip": (X1 - fv["RETAINER_LIP_OVERLAP"] / 2, (Q0 + Q1) / 2),
        "top clip barb": (fv["CLIP_CX"], Q1 - fv["CLIP_BARB"] / 2),
        "bottom clip barb": (fv["CLIP_CX"], Q0 + fv["CLIP_BARB"] / 2),
    }
    for nm, (x, q) in probes.items():
        d = ray_hit(front, [x, q, zb - 1.0], [0, 0, 1])
        hit_z = None if d is None else zb - 1.0 + d
        ok = hit_z is not None and hit_z <= z0 + zt + fv["PANEL_BACK_GAP"] + 0.05
        rec("panel held from behind: %s" % nm, "OK" if ok else "FAIL",
            "first shell surface behind the panel at (%.2f, %.2f): Z %s (panel back Z %.2f)" % (
                x, q, "none" if hit_z is None else "%.2f" % hit_z, z0 + zt))
        if not ok:
            failed.append("panel retention " + nm)


def pcb_retention_checks(rec, failed, fv, front, pcb):
    """pilink-1c1: two snap clips in the side walls' seam lip hold the PCB
    down on the standoffs before the back shell goes on (front_shell.scad,
    "PCB retention clips"). The seated nominal board must not touch them (the
    "PCB slab vs front shell" check), and lifted just past PCB_CLIP_PLAY it
    must run into BOTH barbs, one at each side edge, and nothing else."""
    if not fv.get("PCB_CLIP_ENABLED", False):
        rec("PCB retention clips", "INFO", "PCB_CLIP_ENABLED = false: board held only laterally by the lip")
        return
    play = fv["PCB_CLIP_PLAY"]
    qc, bl = fv["PCB_CLIP_QC"], fv["PCB_CLIP_BARB_LEN"]
    mid = fv["FACE_W"] / 2
    for lift, want in ((max(play - 0.03, 0.0), 0), (play + 0.1, 2)):
        if want == 0 and play < 0.04:
            continue
        lifted = pcb.copy()
        lifted.apply_translation([0, 0, lift])
        r = trimesh.boolean.intersection([lifted, front], engine="manifold")
        pieces = [] if r is None or len(r.faces) == 0 else [c for c in r.split(only_watertight=False) if mesh_volume(c) > 1e-4]
        sides, bad = set(), []
        for c in pieces:
            lo, hi = c.bounds
            if lo[1] >= qc - bl / 2 - 0.02 and hi[1] <= qc + bl / 2 + 0.02 and (hi[0] < mid or lo[0] > mid):
                sides.add("left" if hi[0] < mid else "right")
            else:
                bad.append("(%.2f..%.2f, %.2f..%.2f, Z %.2f..%.2f)" % (lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
        ok = not bad and len(sides) == want and len(pieces) == want
        what = ("PCB lifted %.2f (inside PCB_CLIP_PLAY %.2f) clears the clips" % (lift, play) if want == 0 else
                "PCB lifted %.2f (PCB_CLIP_PLAY %.2f + 0.1) is caught by both side clips" % (lift, play))
        rec(what, "OK" if ok else "FAIL",
            "%d overlap piece(s) (%s)%s" % (len(pieces), ", ".join(sorted(sides)) or "none",
                                            ("; OUTSIDE the barbs: " + ", ".join(bad)) if bad else ""))
        if not ok:
            failed.append(what)
    # Barb reach over the board, measured: a ray up from just under the PCB
    # back, PCB_CLIP_BARB - 0.05 in from each nominal side edge, must meet the
    # barb's catch ramp, within the ramp's rise above the board there.
    MX, bw = fv["MARGIN_X"], fv["BOARD_W"]
    zb = fv["Z_PCB_BACK"]
    reach_in = fv["PCB_CLIP_BARB"] - 0.05
    for side, x in (("left", MX + reach_in), ("right", MX + bw - reach_in)):
        d = ray_hit(front, [x, qc, zb - 0.5], [0, 0, 1])
        hit_z = None if d is None else zb - 0.5 + d
        lim = zb + play + reach_in + 0.02
        ok = hit_z is not None and zb < hit_z <= lim
        rec("PCB clip barb over the board, %s edge" % side, "OK" if ok else "FAIL",
            "first shell surface behind the PCB %.2f in from the edge: Z %s (PCB back %.2f, ramp limit %.2f)" % (
                reach_in, "none" if hit_z is None else "%.2f" % hit_z, zb, lim))
        if not ok:
            failed.append("PCB clip barb " + side)


def display_insertion_checks(rec, failed, fv, ev, rigid, beams, inserts):
    """pilink-crd (review of PR #118): the panel has to GET into the seated
    pose, from the open back, past everything already in the shell (H4's
    insert included: inserts are heat-set first). Sweeps the full-thickness
    panel along the insertion sequence in display_mount.scad's header:
      A. tilted (knob end up), lowered straight down until its
         button end's front edge is on the pocket floor, its back corner just
         short of the lip tip;
      B. slid toward the buttons until its back corner meets the lip wall;
      C. swung down to flat, kept against the wall;
      D. slid back to the nominal seated position.
    Each step is the convex hull of two poses (exact for A, B, D; for C the
    arc between 0.25-degree steps sags < 0.001mm). The rigid shell
    (front_shell(beams = false)) and the inserts must not be touched at all;
    the flex clip beams only at their barbs, by no more than CLIP_BARB (the
    deflection the beam's strain budget allows). Run at both ends of the
    usable tilt window (display_mount.scad INSERT_TILT_MIN..MAX, 0.25 deg
    in) and at INSERT_TILT_DEG; 0.5 deg below the window it must be blocked."""
    MX, QT = ev["MARGIN_X"], ev["QTOP"]
    px0, px1, py0, py1 = ev["PANEL_BOX"]
    X0, X1, Q0, Q1 = px0 + MX, px1 + MX, QT - py1, QT - py0
    W, T = X1 - X0, fv["PANEL_T"]
    c, ol = fv["POCKET_CLEARANCE"], fv["RETAINER_LIP_OVERLAP"]
    zfl, m = fv["PANEL_FRONT_Z"], 0.02         # pocket floor; running gap kept off every surface
    xw, xl = X1 + c, X1 - ol                     # lip wall, lip tip
    th0 = fv["INSERT_TILT_DEG"]
    # display_mount.scad INSERT_TILT_MIN / INSERT_TILT_MAX, recomputed (list
    # comprehensions there), with the same running gap m
    def rad(d):
        return math.radians(d)
    angles = [i / 10.0 for i in range(451)]
    tilt_max = max(t for t in angles if m + T * math.cos(rad(t)) + (c + ol - m) * math.tan(rad(t)) <= T + fv["PANEL_BACK_GAP"])
    tilt_min = min(t for t in angles if xl - T * math.sin(rad(t)) - m - W * math.cos(rad(t)) >= X0 - c + m
                   or zfl + W * math.sin(rad(t)) >= fv["FRONT_SHELL_DEPTH"])

    def pose(xb, zf, th):
        # Corners of the panel tilted th degrees (knob end up), front face's
        # button edge at X xb, Z zf.
        a = math.radians(th)
        pts = []
        for u in (-W, 0.0):
            for v in (0.0, T):
                for q in (Q0, Q1):
                    pts.append([xb + u * math.cos(a) + v * math.sin(a), q, zf - u * math.sin(a) + v * math.cos(a)])
        return np.array(pts)

    def hull(p0, p1):
        return trimesh.convex.convex_hull(np.vstack([p0, p1]))

    def sequence(t):
        s0 = math.sin(math.radians(t))
        xa = xl - T * s0 - m
        steps = [("A lower, tilted %g deg" % t, pose(xa, fv["FRONT_SHELL_DEPTH"] + 0.5, t), pose(xa, zfl + m, t)),
                 ("B slide under the lip", pose(xa, zfl + m, t), pose(xw - m - T * s0, zfl + m, t))]
        n = int(math.ceil(t / 0.25))
        for i in range(n):
            t0, t1 = t * (n - i) / n, t * (n - i - 1) / n
            steps.append(("C swing down %.2f -> %.2f deg" % (t0, t1),
                          pose(xw - m - T * math.sin(math.radians(t0)), zfl + m, t0),
                          pose(xw - m - T * math.sin(math.radians(t1)), zfl + m, t1)))
        steps.append(("D settle to the seated position", pose(xw - m, zfl + m, 0.0), pose(X1, zfl + m, 0.0)))
        return steps

    hard = union([rigid, inserts])
    bx0, bx1 = fv["CLIP_CX"] - fv["CLIP_BARB_LEN"] / 2, fv["CLIP_CX"] + fv["CLIP_BARB_LEN"] / 2

    def sweep(t, beams_too=True):
        steps = sequence(t)
        bad, defl, beam_bad = [], 0.0, []
        for label, p0, p1 in steps:
            h = hull(p0, p1)
            v, loc = inter(h, hard)
            if v > 1e-3:
                bad.append("%s: %.3f mm3 at %s" % (label, v, loc))
            if not beams_too:
                continue
            r = trimesh.boolean.intersection([h, beams], engine="manifold")
            for piece in ([] if r is None or len(r.faces) == 0 else r.split(only_watertight=False)):
                if mesh_volume(piece) < 1e-4:
                    continue
                lo, hi = piece.bounds
                d = (hi[1] - Q0) if lo[1] < (Q0 + Q1) / 2 else (Q1 - lo[1])   # reach past the panel's nominal edge
                defl = max(defl, d)
                if lo[0] < bx0 - 0.02 or hi[0] > bx1 + 0.02 or d > fv["CLIP_BARB"] + 0.02:
                    beam_bad.append("%s: X %.2f..%.2f, deflection %.2f" % (label, lo[0], hi[0], d))
        return len(steps), bad, defl, beam_bad

    # Inside the usable window (both ends, 0.25 deg in, and INSERT_TILT_DEG):
    # no contact with anything rigid, the beams only at the barbs.
    for t in (round(tilt_min + 0.25, 2), th0, round(tilt_max - 0.25, 2)):
        nst, bad, defl, beam_bad = sweep(t)
        rec("display panel insertion at %g deg vs rigid front shell + inserts" % t, "FAIL" if bad else "OK",
            ("; ".join(bad[:4]) + (" (+%d more)" % (len(bad) - 4) if len(bad) > 4 else "")) if bad else
            "%d swept steps (lower, slide under the lip, swing down, settle): no contact; usable tilt %.1f..%.1f deg" % (
                nst, tilt_min, tilt_max))
        if bad:
            failed.append("display panel insertion path at %g deg" % t)
        rec("display panel insertion at %g deg vs clip beams: only the barbs, <= CLIP_BARB" % t, "FAIL" if beam_bad else "OK",
            "; ".join(beam_bad[:4]) if beam_bad else "largest beam deflection on the way in %.2f mm (CLIP_BARB %.2f, strain-checked)" % (
                defl, fv["CLIP_BARB"]))
        if beam_bad:
            failed.append("display panel insertion vs clip beams at %g deg" % t)
    # Just below it the sweep must hit the H4 standoff: shows the stated lower
    # bound is the real one. (Above the upper bound the lip only bites by a
    # few hundredths at first, under inter()'s sliver tolerance: not tested.)
    for t, what in ((round(tilt_min - 0.5, 2), "H4 standoff"),):
        nst, bad, _, _ = sweep(t, beams_too=False)
        rec("display panel insertion at %g deg (outside the window) is blocked" % t, "INFO" if bad else "FAIL",
            ("expected (%s): %s" % (what, bad[0])) if bad else "no contact: the computed tilt window is too narrow")
        if not bad:
            failed.append("display insertion window bound at %g deg" % t)
    # The same path without step A's clearance: panel lowered FLAT from
    # behind must be blocked by the lip (otherwise the lip holds nothing).
    flat = hull(pose(X1, fv["FRONT_SHELL_DEPTH"] + 0.5, 0.0), pose(X1, zfl + m, 0.0))
    v, _ = inter(flat, rigid)
    rec("display panel lowered flat is stopped by the lip (sanity)", "OK" if v > 1e-3 else "FAIL",
        "overlap with the rigid shell %.3f mm3" % v)
    if v <= 1e-3:
        failed.append("display insertion sanity")


def shell_fastener_checks(rec, failed, check, fv, bv, ev, meta, front, back, fins, pcb, parts):
    """pilink-8hx.7: screws from the back through counterbored back-shell
    bosses and the PCB into heat-set inserts in front-shell standoffs, plus
    the seam lip that locates the PCB. Everything measured on the rendered
    meshes, not taken from the .scad constants, where it can be."""
    MX, QT = ev["MARGIN_X"], ev["QTOP"]
    ZF = fv["FRONT_SHELL_DEPTH"]
    ZB = ZF + bv["PCB_T"]
    BODY_T = bv["BODY_T"]
    zf = (fv["FACE_T"] + ZF) / 2                                  # mid standoff: insert pocket
    zb = BODY_T - (bv["BACK_WALL_T"] + bv["REAR_CLEARANCE"] / 2)  # mid boss: clearance hole
    zc = BODY_T - bv["CBORE_DEPTH"] / 2                           # counterbore
    r_ann = (fv["INSERT_HOLE_D"] / 2 + fv["STANDOFF_OD"] / 2) / 2   # on the standoff / boss end, off the hole
    r_cb = (bv["SCREW_CLEARANCE_D"] / 2 + bv["CBORE_D"] / 2) / 2    # on the counterbore floor
    for i, (hx, hy) in enumerate(ev["PCB_MOUNT_HOLES_BOARD"]):
        name = "H%d" % (i + 1)
        nom = np.array([hx + MX, QT - hy])
        pts = {}
        if name in meta["holes"]:
            px, py, drill = meta["holes"][name]
            pts["PCB hole d%.1f" % drill] = np.array([px + MX, QT - py])
        for label, mesh, z, r in (("front insert pocket", front, zf, fv["INSERT_HOLE_D"] / 2),
                                  ("back clearance hole", back, zb, bv["SCREW_CLEARANCE_D"] / 2),
                                  ("back counterbore", back, zc, bv["CBORE_D"] / 2)):
            hit = hole_by_rays(mesh, nom, z, r)
            if hit is not None:
                pts[label] = hit[0]
        missing = [l for l in ("front insert pocket", "back clearance hole", "back counterbore") if l not in pts]
        if not any(k.startswith("PCB hole") for k in pts):
            missing.append("PCB hole " + name)
        vals = list(pts.values())
        spread = max(float(np.linalg.norm(a - b)) for a in vals for b in vals) if len(vals) > 1 else float("nan")
        ok = not missing and spread <= 0.02
        rec("screw axis %s coaxial: PCB hole / counterbore / clearance hole / insert pocket" % name, "OK" if ok else "FAIL",
            "spread %.3f mm at (X,Q) (%.2f, %.2f)%s" % (spread, nom[0], nom[1],
                                                      "; NOT FOUND: " + ", ".join(missing) if missing else ""))
        if not ok:
            failed.append("screw axis " + name)
        # The clamp stack, measured along this axis on the meshes.
        x, q = nom
        seat = ray_hit(back, [x + r_cb, q, BODY_T + 1], [0, 0, -1])
        boss_top = ray_hit(back, [x + r_ann, q, ZB - 0.3], [0, 0, 1])
        stand_top = ray_hit(front, [x + r_ann, q, ZF + 0.3], [0, 0, -1])
        floor = ray_hit(front, [x, q, ZF - 0.05], [0, 0, -1])
        if None in (seat, boss_top, stand_top, floor):
            rec("screw stack %s measured on the meshes" % name, "FAIL", "a ray missed (seat %s, boss %s, standoff %s, floor %s)" % (
                seat, boss_top, stand_top, floor))
            failed.append("screw stack " + name)
            continue
        seat_z, boss_z, stand_z, floor_z = BODY_T + 1 - seat, ZB - 0.3 + boss_top, ZF + 0.3 - stand_top, ZF - 0.05 - floor
        tip_z = seat_z - bv["SCREW_LEN"]
        eng = stand_z - tip_z           # insert pressed flush with the standoff top
        clamp = boss_z - stand_z - bv["PCB_T"]
        ok = (eng >= bv["SCREW_MIN_ENGAGEMENT"] and eng <= bv["INSERT_LEN"] + 1e-6 and tip_z - floor_z >= 0.5
              and abs(clamp) < 0.01 and floor_z >= fv["FACE_T"] - 1e-6)
        rec("screw stack %s: M2x%g engagement / clamp, measured" % (name, bv["SCREW_LEN"]), "OK" if ok else "FAIL",
            "head seat Z %.2f, boss top %.2f, standoff top %.2f, tip %.2f, pocket floor %.2f -> engagement %.2f mm "
            "(min %.1f, insert %.1f), tip %.2f above the floor, boss-standoff gap - PCB %.2f" % (
                seat_z, boss_z, stand_z, tip_z, floor_z, eng, bv["SCREW_MIN_ENGAGEMENT"], bv["INSERT_LEN"],
                tip_z - floor_z, clamp))
        if not ok:
            failed.append("screw stack " + name)
        # Hex key / driver run straight back along the axis, clear of the fins.
        if fins is not None:
            corridor = cyl(x, q, BODY_T + 0.01, BODY_T + 60, bv["CBORE_D"])
            check("screw %s driver corridor d%.1f x 60mm back vs fins/feet" % (name, bv["CBORE_D"]), corridor, fins, dist=True)
        # Counterbore vs the USB-C opening (both through the back wall).
        # (opening centred on J401, as in the fin checks: USBC_PFACE comes from a
        # scad function scad_vars cannot evaluate)
        jb = parts["J401"][0].bounds
        ux, uq = (jb[0][0] + jb[1][0]) / 2, (jb[0][1] + jb[1][1]) / 2
        uw, uh = bv["USBC_CUTOUT_W"], bv["USBC_CUTOUT_H"]
        dd = math.hypot(max(abs(x - ux) - uw / 2, 0), max(abs(q - uq) - uh / 2, 0)) - bv["CBORE_D"] / 2
        rec("counterbore %s vs USB-C opening" % name, "OK" if dd >= 2.0 else "FAIL", "%.1f mm of back wall between" % dd)
        if dd < 2.0:
            failed.append("counterbore %s vs USB-C" % name)
    # Inserts in their melt-in holes: the knurl has to cut into the PRINTED
    # hole. pilink-8hx.9 modelled the hole at 3.25, a little over the knurl
    # OD (3.2); since pilink-crd (2026-12-06, 3.25 measured slightly loose)
    # it is 3.1, so a little modelled interference is expected; INFO only.
    ins = union([m for n, (m, s, _) in parts.items() if n.startswith("insert_")])
    v, _ = inter(ins, front)
    rec("heat-set inserts vs front-shell melt-in holes", "INFO",
        "%.2f mm3 of knurl interference in total as modelled (OD %.1f in d%.2f holes; the printed hole comes out smaller)" % (
            v, bv["INSERT_OD"], fv["INSERT_HOLE_D"]))
    check("heat-set inserts vs back shell + PCB envelope", ins,
          union([back] + [m for n, (m, s, _) in parts.items() if not n.startswith(("screw_", "insert_")) and n != "PCB"]))
    # Seam: rim gap measured on the meshes, at the bottom wall's outer half.
    xs, qs = bv["FACE_W"] / 2, bv["RABBET_RIM_T"] / 2
    fr = ray_hit(front, [xs, qs, ZF + 1.0], [0, 0, -1])
    br = ray_hit(back, [xs, qs, ZF - 1.0], [0, 0, 1])
    if fr is None or br is None:
        rec("seam rim gap measured", "FAIL", "a ray missed")
        failed.append("seam rim gap")
    else:
        gap = (ZF - 1.0 + br) - (ZF + 1.0 - fr)
        ok = abs(gap - bv["SEAM_GAP"]) < 0.01
        rec("seam rim gap measured (PCB clamp is the stop)", "OK" if ok else "FAIL",
            "front rim Z %.2f, back rim Z %.2f -> %.2f mm (SEAM_GAP %.2f)" % (ZF + 1.0 - fr, ZF - 1.0 + br, gap, bv["SEAM_GAP"]))
        if not ok:
            failed.append("seam rim gap")
    # Lateral location: the front shell's lip must stand beside every PCB edge
    # over the board's whole thickness (assembly is face-down, before the back
    # shell goes on). Horizontal rays from 1mm inside each edge, at the PCB's
    # mid-plane and just in front of its back surface, every 5mm along the
    # edge (3mm clear of the corners; the top edge skips the pigtail notch,
    # where the lip is cut away by design).
    bw, bh = meta["board_w"], meta["board_h"]
    nx0, nx1 = fv["PIGTAIL_NOTCH_X0"], fv["PIGTAIL_NOTCH_X1"]
    sides = {
        "left":   ([(MX + 1.0, q) for q in np.arange(QT - bh + 3, QT - 3 + 1e-6, 5.0)], [-1, 0], bv["BOARD_CLEARANCE_X"]),
        "right":  ([(MX + bw - 1.0, q) for q in np.arange(QT - bh + 3, QT - 3 + 1e-6, 5.0)], [1, 0], bv["BOARD_CLEARANCE_X"]),
        "bottom": ([(x, QT - bh + 1.0) for x in np.arange(MX + 3, MX + bw - 3 + 1e-6, 5.0)], [0, -1], bv["BOARD_CLEARANCE_Y"]),
        "top":    ([(x, QT - 1.0) for x in np.arange(MX + 3, MX + bw - 3 + 1e-6, 5.0)
                    if not (nx0 - 1 <= x <= nx1 + 1)], [0, 1], bv["BOARD_CLEARANCE_Y"]),
    }
    for side, (origins, d2, clear) in sides.items():
        gaps, miss = [], 0
        for z in (ZF + bv["PCB_T"] / 2, ZB - 0.05):
            for (x, q) in origins:
                h = ray_hit(front, [x, q, z], [d2[0], d2[1], 0])
                if h is None:
                    miss += 1
                else:
                    gaps.append(h - 1.0)
        ok = miss == 0 and gaps and max(gaps) <= clear + 0.05
        rec("front-shell lip beside the PCB edge, " + side, "OK" if ok else "FAIL",
            "%d rays at Z %.2f / %.2f: edge-to-lip %.2f..%.2f mm (clearance %.2f)%s; lip to Z %.2f (PCB back %.2f)" % (
                len(origins) * 2, ZF + bv["PCB_T"] / 2, ZB - 0.05, min(gaps) if gaps else float("nan"),
                max(gaps) if gaps else float("nan"), clear, ", %d MISSED" % miss if miss else "",
                fv["LIP_TOP_Z"], ZB))
        if not ok:
            failed.append("lip " + side)


# ----------------------------------------------------------------------- main


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--enclosure", default="enclosure")
    ap.add_argument("--pcb", default="hardware/pico-link-hw.kicad_pcb")
    ap.add_argument("--work", default=None)
    ap.add_argument("--json", help="write results to this JSON file")
    ap.add_argument("--reuse", action="store_true", help="reuse STLs already in --work (dev speed-up)")
    ap.add_argument("--keep-stl", action="store_true", help="(informational) STLs stay in --work")
    ap.add_argument("--board-rev", choices=("A", "B"), default="A",
                    help="PCB revision (pilink-u01): renders every .scad with BOARD_REV set to it and picks the "
                         "rev-specific known failures. Pass the matching --pcb (check_fit.sh does: the rev-a tag's "
                         "board for A, the working tree's for B)")
    ap.add_argument("--orientation-only", action="store_true",
                    help="only the part orientation / access direction checks (pilink-ebd); needs pcbnew, no OpenSCAD")
    args = ap.parse_args()
    GLOBAL_DEFS[:] = ['BOARD_REV="%s"' % args.board_rev]
    enc = os.path.abspath(args.enclosure)
    results = []   # (pair, status, detail)
    failed = []

    def rec(pair, status, detail=""):
        results.append((pair, status, detail))
        print("%-5s %-58s %s" % (status, pair, detail), flush=True)

    print("Board revision %s (BOARD_REV=\"%s\" on every render), PCB %s" % (args.board_rev, args.board_rev, args.pcb))

    def finish(render_fail=False):
        print("\n=== Summary ===")
        n = {k: sum(1 for r in results if r[1] == k) for k in ("OK", "FAIL", "WARN", "INFO", "KNOWN")}
        print("%d OK, %d FAIL, %d WARN, %d INFO, %d KNOWN (open bead, not a FAIL)" % (
            n["OK"], n["FAIL"], n["WARN"], n["INFO"], n["KNOWN"]))
        for f in failed:
            print("  FAIL:", f)
        if args.json:
            json.dump([{"pair": p, "status": s, "detail": d} for p, s, d in results], open(args.json, "w"), indent=1)
        print("\nCAD-level check only: not the printed fit check (pilink-8hx.5).")
        return 1 if (failed or render_fail) else 0

    if args.orientation_only:
        print("\n=== Orientation / access direction (pilink-ebd) ===")
        orientation_checks(rec, failed, os.path.abspath(args.pcb),
                           scad_vars(os.path.join(enc, "front_shell.scad")), scad_vars(os.path.join(enc, "back_shell.scad")),
                           args.board_rev)
        return finish()
    if trimesh is None:
        sys.exit("check_fit.py needs numpy and trimesh (or run with --orientation-only)")
    import tempfile
    work = os.path.abspath(args.work or tempfile.mkdtemp(prefix="fitcheck"))
    os.makedirs(work, exist_ok=True)

    # ---------------------------------------------------- 1. render all scad
    print("\n=== 1. OpenSCAD render of every enclosure/*.scad ===")
    renders = {}
    jobs = []
    for scad in sorted(glob.glob(os.path.join(enc, "*.scad"))):
        n = os.path.basename(scad)[:-5]
        if n in ("common", "display_mount", "front_standoffs"):   # shared constants/modules only, no geometry
            continue
        if n == "back_shell":
            jobs += [("back_shell[assembly]", scad, [], "bs_asm"),
                     ("back_shell[PART=back_shell]", scad, ['PART="back_shell"'], "bs_back")]
            # pilink-s98: the fin stand must regenerate from LEAN_DEG / FLOAT_GAP
            for lean, gap, off, ro, rk, st in sweep_entries():
                defs = ['PART="back_shell"', "LEAN_DEG=%g" % lean, "FLOAT_GAP=%g" % gap]
                if off is not None:
                    defs.append("FRONT_FOOT_OFFSET=%g" % off)
                if ro:
                    defs.append("RAIL_OVERHANG=%g" % ro)
                if rk:
                    defs += ["ROOT_RAKE=%g" % rk, 'ROOT_RAKE_STYLE="%s"' % st]
                jobs.append(("back_shell[PART=back_shell %s]" % sweep_label(lean, gap, off, ro, rk, st), scad, defs,
                             sweep_key(lean, gap, off, ro, rk, st)))
        else:
            jobs.append((n, scad, [], n))
    render_fail = False
    for label, scad, defs, key in jobs:
        out = os.path.join(work, key + ".stl")
        rc, issues, log = (0, [], "") if (args.reuse and os.path.exists(out)) else run_openscad(scad, out, defs)
        ok = rc == 0 and os.path.exists(out)
        info = ""
        if ok:
            m = load_stl(out)
            info = "watertight=%s vol=%.1f mm3 bbox=%s" % (m.is_watertight, m.volume, (m.bounds[1] - m.bounds[0]).round(1).tolist())
            renders[key] = m
        rec("render " + label, "OK" if ok and not issues else ("FAIL" if not ok else "WARN"), info)
        for l in issues:
            print("      !", l[:200])
            render_fail = True
        if not ok:
            render_fail = True
            failed.append("render " + label)

    # ------------------------------------- 2. component-frame renders (wrappers)
    print("\n=== 2. Per-part renders in the face frame ===")
    fv = scad_vars(os.path.join(enc, "front_shell.scad"))
    bv = scad_vars(os.path.join(enc, "back_shell.scad"))
    kv = scad_vars(os.path.join(enc, "knob.scad"))
    pv = scad_vars(os.path.join(enc, "button_plunger.scad"))
    av = scad_vars(os.path.join(enc, "antenna_mount.scad"))
    BODY_T = bv["BODY_T"]

    def wrapper(name, src, calls, body, defs=()):
        lib = os.path.join(work, "lib_" + name + ".scad")
        strip_calls(os.path.join(enc, src), lib, calls)
        for libf in ("common.scad", "display_mount.scad", "front_standoffs.scad"):   # pilink-crd: front_shell's libraries
            shutil.copy(os.path.join(enc, libf), os.path.join(work, libf))
        w = os.path.join(work, "w_" + name + ".scad")
        open(w, "w").write("include <%s>\n%s\n" % (lib, body))
        out = os.path.join(work, "w_" + name + ".stl")
        rc, issues, log = (0, [], "") if (args.reuse and os.path.exists(out)) else run_openscad(w, out, defs)
        if rc != 0 or not os.path.exists(out):
            print("      wrapper render failed:", name, log[-400:])
            failed.append("wrapper " + name)
            return None
        for l in issues:
            print("      !", name, l[:200])
        return load_stl(out)

    # pilink-8hx.9: front_shell.scad renders front_shell_printable() (the
    # face-frame solid mirrored in X so the STL is not the shell's mirror
    # image); every check below works in the face frame, so use front_shell().
    printed_front = renders.get("front_shell")
    front = wrapper("front", "front_shell.scad", ["front_shell_printable"], "front_shell();")
    # pilink-crd: the shell without its two flex clip beams, and the beams alone
    # (the insertion path test lets only the beams deflect)
    front_rigid = wrapper("front_rigid", "front_shell.scad", ["front_shell_printable"], "front_shell(beams = false);")
    clip_beams = wrapper("clip_beams", "front_shell.scad", ["front_shell_printable"], "display_clip_beams();")
    back = wrapper("back", "back_shell.scad", [], "translate([0,0,BODY_T]) mirror([0,0,1]) back_shell_local();", ['PART="none"'])
    # pilink-s98: the fins (+ pads) alone, world frame -> face frame
    fins = wrapper("fins", "back_shell.scad", [], "translate([0,0,BODY_T]) mirror([0,0,1]) rotate([LEAN_DEG,0,0]) fins();", ['PART="none"'])
    if fins is not None and fins.volume < 0:
        fins.invert()
    plunger = wrapper("plunger", "button_plunger.scad", ["button_plungers_x4"], "button_plunger();")
    plunger_pr = wrapper("plunger_pressed", "button_plunger.scad", ["button_plungers_x4"], "button_plunger();", ["PREVIEW_PRESSED=true"])
    knob = wrapper("knob", "knob.scad", ["knob"], "knob();")
    # pilink-atv: the printed mount (antenna_mount_printable(), antenna_mount()
    # mirrored in Y), placed below by a rotation, not antenna_mount() itself.
    ant = wrapper("antenna", "antenna_mount.scad", ["demo_assembly", "antenna_mount_printable"],
                  "antenna_mount_printable();")
    for nm, m in (("front (face frame)", front), ("back (face frame, mirrored in Z)", back), ("fins (face frame)", fins),
                  ("plunger", plunger), ("knob", knob), ("antenna mount", ant)):
        if m is not None:
            print("  %-34s vol=%8.1f bbox lo=%s hi=%s" % (nm, m.volume, m.bounds[0].round(2).tolist(), m.bounds[1].round(2).tolist()))
    if back is not None and back.volume < 0:
        back.invert()

    # ------------------------------------------------------------ 3. envelope
    print("\n=== 3. PCB envelope ===")
    ev = {
        "MARGIN_X": bv["MARGIN_X"],
        "QTOP": bv["QTOP"],
        "PANEL_BOX": (fv["PANEL_BOARD_X0"], fv["PANEL_BOARD_X1"], fv["PANEL_BOARD_Y0"], fv["PANEL_BOARD_Y1"]),
        "PANEL_FRONT_Z": fv["PANEL_FRONT_Z"], "PANEL_T": fv["PANEL_T"], "CLIP_PRELOAD": fv["CLIP_PRELOAD"],
        "RIBBON_BAND": (fv["RIBBON_BAND_Q0"], fv["RIBBON_BAND_Q1"]),
        "Z_PCB_FRONT": fv["FRONT_SHELL_DEPTH"],
        "U201_BODY_X": bv["U201_BODY_X"], "U201_BODY_Y": bv["U201_BODY_Y"],
        "U201_MODULE_H": bv["U201_MODULE_H"], "UFL_PLUG_TOP_H": bv["UFL_PLUG_TOP_H"],
        "U201_UFL": bv["U201_UFL_BOARD_ASSUMED"],
        "ENCODER_BOARD": (fv["ENCODER_BOARD_CX"], fv["ENCODER_BOARD_CY"]),
        "PCB_MOUNT_HOLES_BOARD": bv["PCB_MOUNT_HOLES_BOARD"],
        "BOARD_REV": args.board_rev,
    }
    for k in ("INSERT_LEN", "INSERT_OD", "SCREW_SEAT_Z", "SCREW_TIP_Z", "SCREW_HEAD_D", "SCREW_HEAD_H", "SCREW_D", "SCREW_LEN"):
        ev[k] = bv[k]   # common.scad, pilink-8hx.7
    parts, meta, unknown = build_envelope(os.path.abspath(args.pcb), ev)
    print("  board outline %.2f x %.2f x %.2f mm (from Edge.Cuts)" % (meta["board_w"], meta["board_h"], meta["board_t"]))
    print("  %d envelope bodies; PCB at Z %.1f..%.1f; frame: X=bx+%.1f, Q=%.1f-by" % (
        len(parts), ev["Z_PCB_FRONT"], ev["Z_PCB_FRONT"] + meta["board_t"], ev["MARGIN_X"], ev["QTOP"]))
    for u in unknown:
        print("  note: default/missing height ->", u)
    if abs(meta["board_w"] - bv["BOARD_W"]) > 0.01 or abs(meta["board_h"] - bv["BOARD_H"]) > 0.01:
        rec("board outline vs scad BOARD_W/H", "FAIL", "pcb %.2fx%.2f vs scad %.2fx%.2f" % (meta["board_w"], meta["board_h"], bv["BOARD_W"], bv["BOARD_H"]))
    else:
        rec("board outline vs scad BOARD_W/H", "OK", "%.0f x %.0f" % (meta["board_w"], meta["board_h"]))

    def group(pred):
        return union([m for n, (m, s, _) in parts.items() if pred(n, s)])

    # structured sub-groups
    pcb = parts["PCB"][0]
    enc_parts = [n for n in parts if n.startswith("SW303")]
    non_screw = lambda n: not n.startswith(("screw_", "insert_")) and n != "PCB"
    env_all = group(lambda n, s: non_screw(n))
    env_front_side = group(lambda n, s: non_screw(n) and s == "F")
    env_back_side = group(lambda n, s: non_screw(n) and s == "B")

    def check(pair, a, b, mode="vol", note="", expect_zero=True, dist=False, contact_ok=False):
        v, loc = inter(a, b)
        # Mating-face contact is only excused when the overlap is a real sliver:
        # < 0.25 mm3 AND a penetration depth (min oriented-bbox extent) of at
        # most 0.02mm (STL/coincident-face noise class; real mating slivers
        # measure ~0.005mm). Anything deeper, however small in volume, is a
        # real interference and FAILs.
        thk = last_thickness[0]
        if v > 1e-3 and contact_ok and v < 0.25 and thk <= SLIVER_DEPTH_TOL:
            rec(pair, "INFO", "contact only (%.3f mm3 sliver, depth %.3fmm, mating faces by design) %s" % (v, thk, note))
            return 0.0
        if v > 1e-3:
            rec(pair, "FAIL" if expect_zero else "INFO", "overlap %.3f mm3 (depth %.3fmm) at (X,Q,Z)~%s %s" % (v, last_thickness[0], loc, note))
            if expect_zero:
                failed.append(pair)
            return v
        d = ""
        if dist:
            try:
                d = "min dist ~%.2f mm" % min_dist(a, b)
            except Exception as e:  # pragma: no cover
                d = "(dist n/a: %s)" % e
        rec(pair, "OK", ("no overlap; " + d + " " + note).strip())
        return 0.0

    print("\n=== 3b. Orientation / access direction (pilink-ebd) ===")
    orientation_checks(rec, failed, os.path.abspath(args.pcb), fv, bv, args.board_rev)

    print("\n=== 4. Interference checks (face frame) ===")
    # --- envelope vs shells
    if front is not None and back is not None:
        check("PCB slab vs front shell", pcb, front, dist=True)
        check("PCB slab vs back shell", pcb, back, dist=True,
              note="(board %.1f wide vs back cavity %.1f)" % (meta["board_w"], bv["FACE_W"] - 2 * bv["WALL_T"]))
        check("front shell vs back shell", front, back, dist=True,
              note="(seam at Z %.1f, rim gap %.2f; front lip in the back rabbet, %.2f radial clearance)" % (
                  fv["FRONT_SHELL_DEPTH"], bv["SEAM_GAP"], bv["LIP_CLEARANCE"]))
        # per-component, only report overlaps
        bad = 0
        for n, (m, s, note) in parts.items():
            if n == "PCB" or n.startswith("insert_"):   # inserts melt into their holes by design: checked below
                continue
            for sh_name, sh in (("front", front), ("back", back)):
                v, loc = inter(m, sh)
                if v > 1e-3:
                    bad += 1
                    rec("%s vs %s shell" % (n, sh_name), "FAIL", "overlap %.3f mm3 at ~%s  [%s]" % (v, loc, note))
                    failed.append("%s vs %s shell" % (n, sh_name))
        if not bad:
            rec("all %d envelope bodies vs front+back shell" % (len(parts) - 1), "OK", "no overlaps")
        # minimum clearances worth knowing
        for label, grp, sh in (("B-side components", env_back_side, back),):
            try:
                rec("min clearance: " + label + " to own shell", "INFO", "~%.2f mm" % min_dist(grp, sh, 8000))
            except Exception as e:
                rec("min clearance: " + label, "INFO", "n/a %s" % e)
        # specific named items
        def part(n):
            return parts[n][0]
        encs = union([parts[n][0] for n in enc_parts])
        check("encoder (housing+bushing+shaft) vs front shell", encs, front, dist=True, note="(through the 8.5 hole)")
        screws = {i: union([part("screw_H%d.head" % i), part("screw_H%d.shank" % i)]) for i in (1, 2, 3, 4)}
        for i in (1, 2, 3, 4):
            check("screw H%d vs front shell" % i, screws[i], front, dist=True)
            check("screw H%d vs back shell (counterbore/clearance hole)" % i, screws[i], back, dist=True)
            check("screw H%d vs envelope components" % i, screws[i], env_all)
        shell_fastener_checks(rec, failed, check, fv, bv, ev, meta, front, back, fins, pcb, parts)
        check("display panel (seated, less clip preload) vs front shell", part("DISPLAY"), front, dist=True)
        display_retention_checks(rec, failed, check, fv, ev, front, part)
        pcb_retention_checks(rec, failed, fv, front, pcb)
        if "RIBBON_TAIL" in parts:   # pilink-u01, Rev B only
            check("Rev B display tail run (fold -> J501) vs front shell", part("RIBBON_TAIL"), front, dist=True,
                  note="(envelope, S-bend ASSUMED)")
            # The tail over the board's own F-side parts, one ref at a time: a
            # PCB-layout question on an assumed S-bend. Refs in TAIL_KNOWN
            # report KNOWN within the recorded overlap; anything else FAILs.
            tail = part("RIBBON_TAIL")
            hits = {}   # ref -> [volume, depth]
            for n, (m, sd, _) in parts.items():
                ref = n.split(".")[0]
                if sd != "F" or not non_screw(n) or ref in ("RIBBON", "RIBBON_TAIL", "DISPLAY", "J501"):
                    continue
                v, _ = inter(tail, m)
                if v > 1e-3:
                    h = hits.setdefault(ref, [0.0, 0.0])
                    h[0] += v
                    h[1] = max(h[1], last_thickness[0])
            known, kb = TAIL_KNOWN["refs"], TAIL_KNOWN["bead"]

            def fmt(refs):
                return ", ".join("%s %.3f mm3 / %.2fmm" % (r, hits[r][0], hits[r][1]) for r in sorted(refs)) or "none"
            other = [r for r in hits if r not in known]
            listed = [r for r in hits if r in known]
            nm = "Rev B display tail run (fold -> J501) vs other F-side parts"
            if other:
                rec(nm, "FAIL", "overlaps %s (not in TAIL_KNOWN); known (%s): %s; S-bend ASSUMED" % (fmt(other), kb, fmt(listed)))
                failed.append(nm)
            else:
                rec(nm, "OK", "no overlap with any part outside TAIL_KNOWN %s (J501 itself excluded)" % sorted(known))
            vol, depth = sum(hits[r][0] for r in listed), max([hits[r][1] for r in listed] or [0.0])
            nm_k = "Rev B display tail run vs TAIL_KNOWN parts (%s)" % kb
            if listed and (vol > TAIL_KNOWN["max_vol"] or depth > TAIL_KNOWN["max_depth"]):
                rec(nm_k, "FAIL", "%s: %.3f mm3 / %.2fmm deep in all, more than recorded (%.2f mm3 / %.2fmm)" % (
                    fmt(listed), vol, depth, TAIL_KNOWN["max_vol"], TAIL_KNOWN["max_depth"]))
                failed.append(nm_k)
            elif listed:
                rec(nm_k, "KNOWN", "%s (%.3f mm3, %.2fmm deep in all; S-bend ASSUMED) -- tracked by %s" % (
                    fmt(listed), vol, depth, kb))
            gone = sorted(known - set(hits))
            if gone:
                rec("Rev B display tail run: TAIL_KNOWN refs now clear", "WARN",
                    "%s no longer overlap the tail envelope: remove them from TAIL_KNOWN (%s)" % (", ".join(gone), kb))
        if front_rigid is not None and clip_beams is not None:
            display_insertion_checks(rec, failed, fv, ev, front_rigid, clip_beams,
                                     union([m for n, (m, s, _) in parts.items() if n.startswith("insert_")]))
        else:
            rec("display panel insertion path", "FAIL", "front_rigid / clip_beams wrapper did not render")
            failed.append("display panel insertion path")
        check("U201 module+plug vs back shell (relief pocket)", union([part("U201.module"), part("U201.ufl_plug")]), back, dist=True)
        check("J401 body vs back shell (cutout/boss)", part("J401"), back, dist=True)
        if "J101.pin1" in parts:   # absent when J101 is DNP (pilink-cto)
            check("J101 header pins vs front shell", union([part("J101.pin%d" % k) for k in (1, 2, 3)]), front, dist=True,
                  note="(pin height ASSUMED, see envelope notes)")
    # --- plungers
    pl = {}
    if plunger is not None and front is not None:
        BTN = [("Y", fv["BTN_Y"]), ("X", fv["BTN_X"]), ("B", fv["BTN_B"]), ("A", fv["BTN_A"])]
        for nm, (bx, by) in BTN:
            m = plunger.copy()
            m.apply_translation([bx + ev["MARGIN_X"], ev["QTOP"] - by, 0])
            pl[nm] = m
        switches_body = group(lambda n, s: n.startswith("SW30") and n.endswith(".body"))
        switches_all = group(lambda n, s: n.startswith("SW30") and (n.endswith(".body") or n.endswith(".actuator")))
        others = group(lambda n, s: non_screw(n) and not n.startswith("SW30") and s == "F")
        for nm in "YXBA":
            check("plunger %s vs front shell (bore / panel ledge)" % nm, pl[nm], front, dist=True, note="(rest position)")
        check("plungers vs each other", union([pl["Y"]]), union([pl["X"], pl["B"], pl["A"]]), dist=True)
        check("plungers (rest) vs switches body+actuator", union(list(pl.values())), switches_all,
              note="(stem stops WORKING_CLEARANCE short of the actuator)", dist=True)
        check("plungers (rest) vs other F-side components", union(list(pl.values())), union([others, part("DISPLAY"), screws[1], screws[2], screws[3], screws[4]]))
        if plunger_pr is not None:
            plp = []
            for nm, (bx, by) in BTN:
                m = plunger_pr.copy()
                m.apply_translation([bx + ev["MARGIN_X"], ev["QTOP"] - by, 0])
                plp.append(m)
            allp = union(plp)
            check("plungers (fully pressed) vs front shell", allp, front, note="(PREVIEW_PRESSED=true)")
            check("plungers (fully pressed) vs switch bodies (flange ring)", allp, switches_body)
            rec("plungers (fully pressed) vs actuators", "INFO",
                "contact intended (overlap %.3f mm3 = actuator travel)" % inter(allp, group(lambda n, s: n.endswith(".actuator") and n.startswith("SW30")))[0])
    # --- knob
    k = None
    if knob is not None and front is not None:
        kx, ky = fv["ENCODER_BOARD_CX"] + ev["MARGIN_X"], ev["QTOP"] - fv["ENCODER_BOARD_CY"]
        kg = kv["KNOB_GAP"]
        T = np.eye(4)
        T[2, 2] = -1.0           # knob +z (up from underside) -> face-frame -Z (outward)
        T[:3, 3] = [kx, ky, -kg]
        k = knob.copy()
        k.apply_transform(T)
        if k.volume < 0:
            k.invert()
        check("knob vs front shell (face)", k, front, dist=True, note="(knob gap %.1f)" % kg)
        encs2 = union([parts[n][0] for n in enc_parts if n.endswith((".bushing", ".shaft"))])
        check("knob vs encoder bushing/shaft model", k, encs2, dist=True, note="(shaft tip bottoms in bore: touching expected)")
        if plunger is not None:
            check("knob vs plungers", k, union(list(pl.values())), dist=True)
    # --- antenna mount
    a = None
    if ant is not None and front is not None and back is not None:
        lo, hi = ant.bounds
        wall_inner_q = fv["FACE_H"] - fv["WALL"]            # 54
        win0, win1 = fv["FACE_T"], BODY_T - bv["BACK_WALL_T"]  # inner face .. inner back wall
        span = hi[1] - lo[1]
        # pilink-atv: local x -> X, local z -> down from the top wall, local y
        # -> -Z (the printed part's +Y faces the front). The face frame is
        # left-handed, so a physical rotation of the printed STL is a det -1
        # matrix here; the det +1 map used before placed a mirror image.
        R = np.array([[1, 0, 0], [0, 0, -1], [0, -1, 0]], dtype=float)
        assert round(np.linalg.det(R)) == -1
        d0 = (win0 + win1) / 2 + (lo[1] + hi[1]) / 2
        T = np.eye(4)
        T[:3, :3] = R
        T[:3, 3] = [av["MOUNT_X_MIN"], wall_inner_q, d0]
        a = ant.copy()
        a.apply_transform(T)
        if a.volume < 0:
            a.invert()
        print("  antenna mount: local Y span %.1f mm vs top-wall cavity window %.1f mm (Z %.1f..%.1f), centred; placed at X +%.2f (MOUNT_X_MIN)" % (
            span, win1 - win0, win0, win1, av["MOUNT_X_MIN"]))
        print("  (placement ASSUMED: printed STL rotated, local Z -> down from inner top wall Q=%.0f, local Y -> -Z centred in the cavity depth; the scad has no real placement)" % wall_inner_q)
        printed_antenna_handedness_check(rec, failed, av, a, ev, parts)
        rec("antenna mount depth span fits top-wall cavity", "OK" if span <= win1 - win0 else "FAIL",
            "%.2f mm span vs %.2f mm available" % (span, win1 - win0))
        if span > win1 - win0:
            failed.append("antenna mount depth span")
        check("antenna mount vs front shell", a, front, dist=True, note="(touches top-wall inner surface by design)")
        check("antenna mount vs back shell", a, back, dist=True)
        check("antenna mount vs shell screws + inserts (pilink-8hx.7)", a,
              union([m for n, (m, s, _) in parts.items() if n.startswith(("screw_", "insert_"))]), dist=True)
        check("antenna mount vs PCB envelope (slab+components)", a, union([pcb, env_all]), dist=True)
    # --- board clearance to the cavity walls, all four sides (pilink-6lz)
    # Edge.Cuts tolerance (JLCPCB +/-0.2mm) and the FDM wall tolerance
    # (+/-0.1-0.2mm) are stacked below; the nominal clearance must exceed it.
    CLEAR_MIN = 0.3   # mm nominal required per side (0.2 JLCPCB outline + ~0.1 FDM, one-sided)
    CLEAR_WORST = 0.4  # mm: JLCPCB 0.2 + FDM 0.2 on the same side
    if back is not None:
        inner = {
            "left":   bv["WALL_T"],
            "right":  bv["FACE_W"] - bv["WALL_T"],
            "bottom": bv["WALL_T"],
            "top":    bv["FACE_H"] - bv["WALL_T"],
        }
        gaps = {
            "left":   ev["MARGIN_X"] - inner["left"],
            "right":  inner["right"] - (ev["MARGIN_X"] + meta["board_w"]),
            "bottom": (ev["QTOP"] - meta["board_h"]) - inner["bottom"],
            "top":    inner["top"] - ev["QTOP"],
        }
        for side, g in gaps.items():
            rec("board edge vs cavity wall, " + side, "OK" if g >= CLEAR_MIN else "WARN",
                "%.2f mm nominal clearance (%.2f mm worst case after the +/-0.2 JLCPCB outline + FDM wall tolerance)" % (g, g - CLEAR_WORST))
        # centred in the shell, both axes
        rec("board centred in cavity (X)", "OK" if abs(gaps["left"] - gaps["right"]) < 0.01 else "FAIL",
            "left %.2f / right %.2f" % (gaps["left"], gaps["right"]))
        rec("board centred in cavity (Y)", "OK" if abs(gaps["bottom"] - gaps["top"]) < 0.01 else "FAIL",
            "bottom %.2f / top %.2f" % (gaps["bottom"], gaps["top"]))
        if abs(gaps["left"] - gaps["right"]) >= 0.01:
            failed.append("board centred X")
        if abs(gaps["bottom"] - gaps["top"]) >= 0.01:
            failed.append("board centred Y")

    # --- face-centring of window / knob / diamond (pilink-4qc / pilink-6lz)
    def fxq(bx, by):
        return bx + ev["MARGIN_X"], ev["QTOP"] - by
    # pilink-crd: active area from the panel's board position and the
    # datasheet insets (wide one on the knob side), common.scad
    wx, wq = fxq(fv["PANEL_BOARD_X0"] + fv["AA_INSET_RIBBON"] + fv["AA_W"] / 2,
                 fv["PANEL_BOARD_Y0"] + fv["AA_INSET_TB"] + fv["AA_H"] / 2)
    # left-right centred; PANEL_DROP (0..1mm, 0.85 since 2026-12-06, to clear H4's insert) below the
    # face centre (review of PR #118)
    drop = fv["PANEL_DROP"]
    ok_w = abs(wx - fv["FACE_W"] / 2) < 0.01 and abs(fv["FACE_H"] / 2 - wq - drop) < 0.01 and 0 <= drop <= 1.0
    rec("display window centred left-right, PANEL_DROP below centre", "OK" if ok_w else "FAIL",
        "window (%.2f, %.2f) vs face centre (%.2f, %.2f); PANEL_DROP %.2f" % (wx, wq, fv["FACE_W"] / 2, fv["FACE_H"] / 2, drop))
    if not ok_w:
        failed.append("window centring")
    ky = fxq(fv["ENCODER_BOARD_CX"], fv["ENCODER_BOARD_CY"])[1]
    dy = fxq(*fv["BTN_X"])[1]
    ok_l = abs(ky - fv["FACE_H"] / 2) < 0.01 and abs(dy - fv["FACE_H"] / 2) < 0.01 and abs(fxq(*fv["BTN_B"])[1] - dy) < 0.01
    rec("knob and diamond on the face horizontal centreline", "OK" if ok_l else "FAIL",
        "knob Q %.2f, diamond X/B Q %.2f, face centre Q %.2f" % (ky, dy, fv["FACE_H"] / 2))
    if not ok_l:
        failed.append("knob/diamond centreline")
    # --- display fit test print (pilink-crd): same tunables as the shell, and
    # printed the same way round (relief on the left seen from the front).
    tv = scad_vars(os.path.join(enc, "display_fit_test.scad"))
    tun = ("POCKET_CLEARANCE", "PANEL_BACK_GAP", "RETAINER_LIP_OVERLAP", "CLIP_PRELOAD", "CLIP_BARB", "CLIP_BEAM_T",
           "RECESS_DEPTH", "WINDOW_REVEAL", "WINDOW_LAND", "INSERT_HOLE_D", "INSERT_POCKET_EXTRA", "STANDOFF_WALL")
    diff = ["%s %s vs %s" % (k, fv.get(k), tv.get(k)) for k in tun if fv.get(k) != tv.get(k)]
    rec("display fit tunables: front_shell.scad == display_fit_test.scad", "FAIL" if diff else "OK",
        "; ".join(diff) if diff else ", ".join("%s %g" % (k, fv[k]) for k in tun))
    if diff:
        failed.append("display fit tunables differ")
    tp = renders.get("display_fit_test")
    if tp is None:
        rec("printed display fit test handedness", "FAIL", "display_fit_test.scad did not render")
        failed.append("printed display fit test handedness")
    else:
        # Test-plate face X -> STL X: W - (X - TEST_X0) (mirrored like the shell).
        # (TEST_X0 depends on the H4 standoff, a list comprehension the
        # line reader can't evaluate: take the plate width from the render.)
        Wt = float(tp.bounds[1][0] - tp.bounds[0][0])
        tv["TEST_X0"] = tv["TEST_X1"] - Wt
        xr = tv["PANEL_X0"] - tv["POCKET_CLEARANCE"] - tv["RIBBON_RELIEF_W"] / 2   # ribbon relief centre, face X
        qm = (tv["RIBBON_RELIEF_Q0"] + tv["RIBBON_RELIEF_Q1"]) / 2 - tv["TEST_Q0"]
        zr = tv["RECESS_DEPTH"] - tv["RIBBON_RELIEF_DEEPEN"] / 2
        def solid_at(x):
            return inter(box(x - 0.2, x + 0.2, qm - 0.2, qm + 0.2, zr - 0.1, zr + 0.1), tp)[0] > 1e-3
        want, mirrored = Wt - (xr - tv["TEST_X0"]), xr - tv["TEST_X0"]
        ok = not solid_at(want) and solid_at(mirrored)
        rec("printed display fit test handedness (ribbon relief on the knob side)", "OK" if ok else "FAIL",
            "relief expected at STL X %.2f: %s; mirror position X %.2f: %s" % (
                want, "open" if not solid_at(want) else "SOLID", mirrored, "solid" if solid_at(mirrored) else "OPEN"))
        if not ok:
            failed.append("printed display fit test handedness")
    # --- printed front shell handedness vs the board (pilink-8hx.9)
    if printed_front is not None:
        printed_front_handedness_checks(rec, failed, fv, printed_front, os.path.abspath(args.pcb), ev)
    else:
        rec("printed front shell handedness", "FAIL", "front_shell.scad did not render")
        failed.append("printed front shell handedness")
    # --- pigtail crossing (pilink-6lz): a straight d1.13 probe through the
    # notch across the PCB plane, centred in the notch.
    if front is not None and back is not None:
        cable_d = av["ANTENNA_CABLE_DIAMETER"]
        gap_plain = (fv["FACE_H"] - fv["WALL"]) - ev["QTOP"]
        qmid = (ev["QTOP"] + fv["FACE_H"] - fv["WALL"] + fv["PIGTAIL_NOTCH_DEPTH"]) / 2.0  # centre of board edge .. notch top
        xmid = (fv["PIGTAIL_NOTCH_X0"] + fv["PIGTAIL_NOTCH_X1"]) / 2.0
        probe = cyl(xmid, qmid, fv["PIGTAIL_NOTCH_Z0"] + 0.1, fv["PIGTAIL_NOTCH_Z1"] - 0.1, cable_d, 16)
        # centre the probe vertically in the notch+gap crossing region
        probe_ok = True
        for nm, other in (("front", front), ("back", back), ("PCB", pcb)):
            v, _ = inter(probe, other)
            if v > 1e-3:
                probe_ok = False
                rec("pigtail probe d%.2f vs %s" % (cable_d, nm), "FAIL", "overlap %.3f mm3" % v)
                failed.append("pigtail probe vs " + nm)
        rec("pigtail d%.2f probe crosses PCB plane via top-wall notch" % cable_d, "OK" if probe_ok else "FAIL",
            "plain top-edge gap %.2f mm (< d%.2f, so the notch is needed); notch crossing height %.2f mm at face X %.1f" % (
                gap_plain, cable_d, gap_plain + fv["PIGTAIL_NOTCH_DEPTH"], xmid))
        # the unnotched gap really is too small (sanity: why the notch exists)
        rec("plain top-edge gap vs mount stack + coax", "INFO",
            "gap %.2f mm vs lip %.1f + element %.1f + coax %.2f = %.2f mm" % (
                gap_plain, av["LIP_HEIGHT"], av["ANTENNA_ELEMENT_THICKNESS_NOMINAL"], cable_d,
                av["LIP_HEIGHT"] + av["ANTENNA_ELEMENT_THICKNESS_NOMINAL"] + cable_d))
    # --- fin stand (pilink-s98)
    LEAN = bv["LEAN_DEG"]
    F2W = face_to_world(LEAN, BODY_T)
    pad_r = bv["FOOT_PAD_D"] / 2
    if fins is not None:
        cav = box(bv["WALL_T"], bv["FACE_W"] - bv["WALL_T"], bv["WALL_T"], bv["FACE_H"] - bv["WALL_T"],
                  BODY_T - bv["BACK_SHELL_DEPTH"], BODY_T - bv["WALL_T"])
        check("fins vs back-shell cavity (must stay outside)", fins, cav, dist=True)
        if front is not None:
            check("fins vs front shell", fins, front, dist=True)
        check("fins vs PCB slab + all envelope bodies", fins, union([pcb, env_all]), dist=True)
        # USB-C: a max-spec plug overmould (USB-IF Type-C rev 1.2: 12.35 x 6.5)
        # straight back out of the opening, then the cable dropping to the
        # table between the fins (world frame). Centre from the J401 envelope.
        jb = parts["J401"][0].bounds
        jx, jq = (jb[0][0] + jb[1][0]) / 2, (jb[0][1] + jb[1][1]) / 2
        plug = box(jx - 6.175, jx + 6.175, jq - 3.25, jq + 3.25, BODY_T - bv["USBC_MATING_BZ"], BODY_T + 60)
        check("USB-C plug overmould 12.35x6.5, 60mm straight back, vs fins", plug, fins, dist=True)
        fins_w = fins.copy()
        fins_w.apply_transform(F2W)
        a_ = math.radians(LEAN)
        ey = jq * math.cos(a_) + bv["USBC_MATING_BZ"] * math.sin(a_)
        ez = -jq * math.sin(a_) + bv["USBC_MATING_BZ"] * math.cos(a_)
        drop = trimesh.creation.box(extents=[12.35, ey + bv["FLOAT_GAP"] + 5, 100])
        drop.apply_translation([jx, (ey - bv["FLOAT_GAP"] - 5) / 2, ez - 50])
        check("USB-C cable corridor 12.35 wide, exit -> table, 100mm back, vs fins (world)", drop, fins_w, dist=True)
        notch = box(bv["PIGTAIL_NOTCH_X0"], bv["PIGTAIL_NOTCH_X1"], bv["FACE_H"] - bv["WALL_T"],
                    bv["FACE_H"] - bv["WALL_T"] + bv["PIGTAIL_NOTCH_DEPTH"], bv["PIGTAIL_NOTCH_Z0"], bv["PIGTAIL_NOTCH_Z1"])
        check("antenna pigtail notch (top wall) vs fins", notch, fins, dist=True)
    # LEAN_DEG x FLOAT_GAP sweep: the fin bottoms land at Y = -FLOAT_GAP, the
    # rear end at the same Z, and the only material a straight-on front view
    # can see at FLOAT_GAP 0 is the front pads' lip under the bottom edge.
    for lean, gap, off, ro, rk, st in sweep_entries():
        m = renders.get(sweep_key(lean, gap, off, ro, rk, st))
        ffz = bv["FRONT_FOOT_Z"] if off is None else off - pad_r   # this render's front foot centre
        if m is None:
            continue
        lo, hi = m.bounds
        rear_z = bv["REAR_FOOT_Z"] - pad_r
        geo_ok = abs(lo[1] + gap) < 0.02 and abs(lo[2] - rear_z) < 0.05 and lo[0] > -1e-6 and hi[0] < bv["FACE_W"] + 1e-6
        vis = trimesh.boolean.difference([m, body_shadow(bv, lean, gap)], engine="manifold")
        vb = solid_bounds(vis)
        if vb is None:
            vdesc, vis_ok = "nothing visible from the front", True
        else:
            vlo, vhi = vb
            # The front pads also hide what is directly behind them
            # (e.g. the fin's front tip under the bottom edge when the front
            # pad sits forward of it): remove each pad's front-view shadow,
            # pad_d wide x FOOT_PAD_T (its upright side) tall, from the foot axis back.
            occl = union([box(x - pad_r, x + pad_r, -gap - 0.01, -gap + bv["FOOT_PAD_T"],
                              -300, ffz) for x in bv["FIN_X"]])
            resid = trimesh.boolean.difference([vis, occl], engine="manifold")
            rb = solid_bounds(resid)
            in_front_pads = rb is None or rb[0][2] > ffz - pad_r - 0.05
            vis_ok = in_front_pads if gap == 0 else True
            vdesc = "visible from the front: %.1f mm3, Y %.2f..%.2f (%.2f above the fin bottom), Z %.2f..%.2f%s" % (
                mesh_volume(vis), vlo[1], vhi[1], vhi[1] + gap, vlo[2], vhi[2],
                " (front pads only)" if in_front_pads else " (includes fin/rear pad: float gap)")
        ok = geo_ok and vis_ok and m.is_watertight
        rec("fin stand " + sweep_label(lean, gap, off, ro, rk, st), "OK" if ok else "FAIL",
            "watertight=%s, bottom Y %.2f (want %.2f), rear Z %.2f (want %.2f); %s" % (
                m.is_watertight, lo[1], -gap, lo[2], rear_z, vdesc))
        if not ok:
            failed.append("fin stand " + sweep_label(lean, gap, off, ro, rk, st))
    # Tip-over (static): CoG vs the four feet's contact rectangle, front/back.
    if front is not None and back is not None and fins is not None:
        bodies = [(front, DENSITY_PRINT), (back, DENSITY_PRINT), (pcb, DENSITY_FR4)]
        bodies += [(m, DENSITY_PRINT) for m in [k, a] + list(pl.values()) if m is not None]
        for n, (m, s, _) in parts.items():
            if n in ("PCB", "RIBBON_TAIL"):   # RIBBON_TAIL: an envelope, not a solid (pilink-u01)
                continue
            if n.startswith("screw_"):
                bodies.append((m, DENSITY_SCREW))
            elif n.startswith("insert_"):
                bodies.append((m, DENSITY_BRASS))
            else:
                bodies.append((m, DENSITY_DISPLAY if n == "DISPLAY" else DENSITY_COMPONENT))
        mass = sum(abs(m.volume) * d for m, d in bodies) * 1e-3
        cog = sum(abs(m.volume) * d * m.center_mass for m, d in bodies) * 1e-3 / mass
        fin_mass = abs(fins.volume) * DENSITY_PRINT * 1e-3
        cog_all = (cog * mass + fins.center_mass * fin_mass) / (mass + fin_mass)
        q, bz = cog[1], BODY_T - cog[2]
        a_ = math.radians(LEAN)
        cz = -q * math.sin(a_) + bz * math.cos(a_)
        cy = q * math.cos(a_) + bz * math.sin(a_)
        cz_all = (F2W @ np.append(cog_all, 1.0))[2]
        front_edge = bv["FRONT_FOOT_Z"] + bv["FOOT_DIA"] / 2
        rear_edge = bv["REAR_FOOT_Z"] - bv["FOOT_DIA"] / 2
        m_front, m_back = front_edge - cz, cz_all - rear_edge
        m_front_all = front_edge - cz_all
        h = cy + bv["FLOAT_GAP"] + bv["FOOT_H"] - bv["FOOT_RECESS_DEPTH"]   # CoG above the table (FOOT_H display value)
        ok = m_front > 0 and m_back > 0
        rec("tip-over: CoG inside the feet contact (LEAN %g, FLOAT %g)" % (LEAN, bv["FLOAT_GAP"]), "OK" if ok else "FAIL",
            "body %.0f g + fins %.1f g; CoG world Z %.2f (no fins) / %.2f (with), %.1f mm above the table; "
            "feet contact Z %.2f..%.2f -> margin front %.2f mm (tilt %.1f deg; %.2f mm with fins), back %.2f mm (tilt %.1f deg)" % (
                mass, fin_mass, cz, cz_all, h, rear_edge, front_edge, m_front,
                math.degrees(math.atan2(m_front, h)), m_front_all, m_back, math.degrees(math.atan2(m_back, h))))
        if not ok:
            failed.append("tip-over")
        drift = max(abs(q - bv["COG_Q"]), abs(bz - bv["COG_BZ"]))
        rec("tip-over: back_shell.scad COG_Q/COG_BZ vs mass model", "OK" if drift <= 0.5 else "WARN",
            "model Q %.2f, bz %.2f (no fins) vs scad %.2f, %.2f" % (q, bz, bv["COG_Q"], bv["COG_BZ"]))
        # Button press tipping it back over the rear feet: press at the
        # A/B/X/Y diamond centre, along the face normal (face frame +Z).
        bx_, by_ = fv["BTN_X"][0] + 8.0, fv["BTN_X"][1]   # diamond centre = X button + pitch
        p = F2W @ np.array([bx_ + ev["MARGIN_X"], ev["QTOP"] - by_, 0.0, 1.0])
        d = F2W[:3, :3] @ np.array([0.0, 0.0, 1.0])
        piv_y = -(bv["FLOAT_GAP"] + bv["FOOT_H"] - bv["FOOT_RECESS_DEPTH"])
        rz, ry = p[2] - rear_edge, p[1] - piv_y
        tip_arm = abs(rz * d[1] - ry * d[2])          # moment arm of a unit press about the rear feet edge
        w_n = (mass + fin_mass) * 1e-3 * 9.81
        rec("tip-over: button press force to tip back over the rear feet", "INFO",
            "%.2f N (weight %.2f N x %.1f mm / %.1f mm arm; ADR estimates a ~2.5 N press, friction permitting)" % (
                w_n * m_back / tip_arm, w_n, m_back, tip_arm))
        # Knob detent torque rolling it sideways over one fin's feet (ADR
        # Rationale, "Two legs, not one strut"). The torque acts about the
        # shaft (face normal, LEAN_DEG above horizontal); its component about
        # the fore-aft roll axis through a fin's feet is T cos(LEAN). Restoring
        # moment = weight x lateral CoG-to-feet-outer-edge distance.
        cx = (F2W @ np.append(cog_all, 1.0))[0]
        feet_l = bv["FACE_W"] / 2 - bv["FIN_OFFSET_X"] - bv["FOOT_DIA"] / 2
        feet_r = bv["FACE_W"] / 2 + bv["FIN_OFFSET_X"] + bv["FOOT_DIA"] / 2
        roll_arm = min(cx - feet_l, feet_r - cx)
        restoring = w_n * roll_arm
        t_nom, t_max = KNOB_DETENT_TORQUE_NMM
        rec("tip-over: knob detent torque roll margin over one fin's feet", "INFO",
            "%.1f N.mm restoring (%.2f N x %.2f mm, CoG X %.2f vs face centre %.2f) vs detent T cos(LEAN): %.1f N.mm nominal / %.1f worst -> %.2fx / %.2fx" % (
                restoring, w_n, roll_arm, cx, bv["FACE_W"] / 2, t_nom * math.cos(a_), t_max * math.cos(a_),
                restoring / (t_nom * math.cos(a_)), restoring / (t_max * math.cos(a_))))
    # --- rim profile mismatch
    if front is not None and back is not None:
        rec("shell corner radii front vs back", "INFO" if fv.get("CORNER_RADIUS") == bv.get("CORNER_R") else "WARN",
            "front %.1f mm vs back %.1f mm (outer rim steps at the joint if different)" % (fv.get("CORNER_RADIUS", 0), bv.get("CORNER_R", 0)))
        # pilink-4pk: the faceted top-left corner's plan-view clip runs through
        # both shells; each file has its own toggle, and they must agree.
        same = fv.get("FACETED_CORNER_ENABLED") == bv.get("FACETED_CORNER_ENABLED")
        rec("faceted corner toggle front vs back", "INFO" if same else "WARN",
            "front_shell FACETED_CORNER_ENABLED %s, back_shell %s, clip leg %s mm (common.scad FACET_CLIP)%s" % (
                fv.get("FACETED_CORNER_ENABLED"), bv.get("FACETED_CORNER_ENABLED"), bv.get("FACET_CLIP"),
                "" if same else ": the clip steps at the seam"))
        seam_outline_step_check(rec, failed, fv, bv, front, back)

    # ---------------------------------------------------------------- summary
    return finish(render_fail)


if __name__ == "__main__":
    sys.exit(main())
