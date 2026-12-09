#!/usr/bin/env python3
"""Render every enclosure part and build the preview's enclosure GLBs.

Called by export.sh. Writes, under <out_dir>:
  <part>.glb      one per printed part, each in its assembled pose
  <part>_rev_<r>.glb  instead, for a part in REV_PARTS: one per board
                  revision (back_shell.scad's BOARD_REV, pilink-u01/-kko)
  assembly_rev_<r>.glb  every part in place for board revision <r>, plus
                  the PCB of that revision if one was given (--pcb)
  parts.json      manifest the web page builds its part picker and its
                  Rev A / Rev B switch from
  stl/<part>.stl  print-oriented STL per part (REV_PARTS: the default
                  BOARD_REV's), + stl/orientation.json
Anything a previous run left in <out_dir> is removed first: the output set
is rebuilt from PARTS, never added to.

Board revisions (pilink-kko): back_shell.scad's Customizer toggle
`BOARD_REV = "A"; // [A, B]` moves the USB-C opening between the Rev A and
Rev B J401 positions. Every revision listed in that annotation is rendered on
every export (so neither can go stale), with `-D BOARD_REV="<r>"`, for the
parts in REV_PARTS; the other parts don't read BOARD_REV and are rendered
once. Each --pcb board is matched to a revision by where its J401 sits
(back_shell.scad's J401_BOARD_REV_<r>, the same test check_fit.py makes), so
an assembly never shows a shell with the other revision's board in it; a
revision with no matching board gets an enclosure-only assembly. If the
value list can't be read, only the default revision is rendered (the page's
switch then disappears) and boards are still matched against it. Such
problems never stop the export: they are listed in parts.json "warnings",
which the page shows.

Everything is placed in back_shell.scad's "world" frame (X = across the
face, left -> right seen from the front; Y = up; Z = forward, toward the
viewer), which is already glTF's Y-up convention, then scaled mm -> m to
match the kicad-cli PCB export.

Frames, as the .scad files define them (and as enclosure/scripts/check_fit.py
uses them):
  face frame (front_shell's face-frame module, knob, plungers, antenna mount):
      X = board_x + MARGIN_X (2.5), Q = QTOP (53) - board_y, Z = 0 at the outer face
      (MARGIN_X / QTOP come from enclosure/common.scad, the single shared
      board-to-face mapping)
      increasing into the body (PCB front surface at Z = FRONT_SHELL_DEPTH).
  back-shell local frame: same X/Q, bz = BODY_T - Z (0 at the back wall's
      outer surface), so face -> local is a mirror in Z.
  world frame: rotate([-LEAN_DEG, 0, 0]) applied to the local frame
      (back_shell.scad's PART="back_shell" output, shell + fins, is already world).

The face frame is left-handed (X right and Q up seen from the front, Z away
from the viewer), so geometry modelled straight in it is a mirror image of the
real part. That is why front_shell.scad renders front_shell_printable() (X
mirrored, pilink-8hx.9), and the front shell is placed here by undoing that
mirror before face_to_world: printed part -> world is then a rotation.

The antenna mount has no real placement in the .scad files; like
check_fit.py it is put against the inner top wall at X = MOUNT_X_MIN,
centred in the cavity depth (ASSUMED) -- rotated, never mirrored, since it
is a printed part. antenna_mount() is modelled in the left-handed face-style
frame too, so the file renders antenna_mount_printable() (mirrored in Y,
pilink-atv) and that is what is exported and placed here.

The extra openscad renders are run in parallel; per-part failures are logged
and skipped so one broken file doesn't blank the whole view.
"""
import argparse
import concurrent.futures as cf
import json
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile

import numpy as np
import trimesh
from trimesh.visual.material import PBRMaterial

# (key, label, colour RGBA 0-255). Order = order in the page's picker.
PARTS = [
    ("front_shell", "Front shell", (226, 226, 222, 255)),
    ("back_shell", "Back shell + fins", (88, 96, 110, 255)),
    ("knob", "Knob", (200, 48, 48, 255)),
    ("button_plunger", "Button plunger (x4)", (60, 130, 200, 255)),
    ("antenna_mount", "Antenna mount", (90, 170, 90, 255)),
]

# Parts whose geometry depends on back_shell.scad's BOARD_REV (pilink-u01):
# rendered once per revision. front_shell.scad, display_mount.scad and the
# small parts have no BOARD_REV (their geometry is the same on both boards).
REV_PARTS = {"back_shell"}

# J401 position match tolerance (mm), as in check_fit.py's J401 check.
J401_TOL = 0.05


def board_revs(scad):
    """(revisions, default, warnings) from back_shell.scad's Customizer line
    `BOARD_REV = "A"; // [A, B]`, so a revision added there is rendered here
    without a second list to keep in sync. Labelled entries (`[A:Rev A, ...]`)
    and quoted ones count by their value. Never fails the export: without a
    readable value list only the default revision is rendered (with a
    warning), and a default missing from the list is added to it.
    (None, None, []) when the file has no BOARD_REV at all."""
    with open(scad) as f:
        for line in f:
            m = re.match(r'^\s*BOARD_REV\s*=\s*"([^"]*)"\s*;(.*)$', line)
            if m:
                break
        else:
            return None, None, []
    default, rest = m.group(1), m.group(2)
    warnings = []
    lst = re.search(r"//\s*\[([^\]]*)\]", rest)
    revs = []
    for entry in (lst.group(1).split(",") if lst else []):
        value = entry.split(":", 1)[0].strip().strip("\"'").strip()
        if value and value not in revs:
            revs.append(value)
    if not revs:
        warnings.append("back_shell.scad: no readable Customizer value list on the BOARD_REV line "
                        "(expected `// [A, B]`); only the default, Rev %s, was rendered" % default)
        revs = [default]
    elif default not in revs:
        warnings.append("back_shell.scad: BOARD_REV default %r is not in its Customizer list %r; "
                        "rendered it as well" % (default, revs))
        revs.append(default)
    return revs, default, warnings


def scad_vars(path, env=None):
    """Evaluate top-level `NAME = expr;` numeric/list assignments (best effort,
    same approach as check_fit.py), following `include <file>` lines so the
    constants in enclosure/common.scad are visible."""
    if env is None:
        env = {"max": max, "min": min,
               "tan": lambda d: math.tan(math.radians(d)),
               "cos": lambda d: math.cos(math.radians(d)),
               "sin": lambda d: math.sin(math.radians(d))}
    with open(path) as f:
        for line in f:
            inc = re.match(r"^include\s*<([^>]+)>", line)
            if inc:
                scad_vars(os.path.join(os.path.dirname(path), inc.group(1)), env)
                continue
            m = re.match(r"^([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.+?);\s*(//.*)?$", line)
            if not m:
                continue
            try:
                env[m.group(1)] = eval(m.group(2), {"__builtins__": {}}, env)
            except Exception:
                pass
    return env


def strip_calls(src, dst, names):
    """Copy a .scad file minus its top-level `name();` render calls so its
    modules + constants can be included from a wrapper."""
    pat = re.compile(r"^(%s)\(\);\s*$" % "|".join(names))
    with open(src) as f, open(dst, "w") as g:
        for line in f:
            if not pat.match(line):
                g.write(line)


def run_openscad(scad, out, defs=()):
    cmd = ["openscad", "-o", out]
    for d in defs:
        cmd += ["-D", d]
    cmd.append(scad)
    p = subprocess.run(cmd, capture_output=True, text=True)
    ok = p.returncode == 0 and os.path.exists(out) and os.path.getsize(out) > 0
    return ok, (p.stdout + p.stderr)[-600:]


PRINT_NOTES = {
    "front_shell": "outer face on the bed, open side up (as modelled, face frame Z = 0 at the face).",
    "back_shell": "upright on the fin bottoms, as it stands on a desk (pilink-s98). The bottom wall's outside underside (30 deg from horizontal) needs slicer support from the bed: BOTTOM_FILL (pilink-8hx.11) is off by default since pilink-72x, and a flat parallel to the bed on the bottom-rear edge (REAR_EDGE_FLAT_W) is there for the support to land on (owner test print with slicer support worked, 2026-12-09); inside, the top wall's underside (30 deg from horizontal) and the boss undersides still need 'everywhere' supports; see enclosure/README.md.",
    "knob": "upright as modelled, underside on the bed (knob.scad: print upright, dish up).",
    "button_plunger": "as modelled, flat on the bed.",
    "antenna_mount": "as modelled (own frame, land face on the bed).",
}


def write_print_stl(key, mesh, stl_dir, lean):
    """Write <stl_dir>/<key>.stl in a print orientation (min Z on the bed, XY
    centred). Most parts are modelled in their own print frame; back_shell is
    output by back_shell.scad in the assembled world frame (Y up, its fins'
    bottoms at the lowest Y), so Y-up is mapped to Z-up and the fin bottoms
    land on the bed. Parts without an entry
    are written as rendered (see write_print_notes for the notes file)."""
    os.makedirs(stl_dir, exist_ok=True)
    m = mesh.copy()
    if key == "back_shell":
        m.apply_transform(mat3([[1, 0, 0], [0, 0, -1], [0, 1, 0]]))
    lo, hi = m.bounds
    m.apply_translation([-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2]])
    m.export(os.path.join(stl_dir, key + ".stl"))


def write_print_notes(stl_dir, keys):
    """<stl_dir>/orientation.json: the print note of each part rendered this
    run (written once, from scratch, so no note outlives its part)."""
    os.makedirs(stl_dir, exist_ok=True)
    notes = {k: PRINT_NOTES.get(k, "as rendered by OpenSCAD (no print orientation defined for this part).")
             for k in keys}
    with open(os.path.join(stl_dir, "orientation.json"), "w") as f:
        json.dump(notes, f, indent=1)


def clear_outputs(out_dir):
    """Remove every output a previous run may have left in out_dir (part GLBs,
    the assembly, parts.json, the stl/ directory), so the output set is
    rebuilt from the current PARTS list and a part that was dropped from it
    (e.g. the retired separate legs) cannot linger. Refuses a directory that
    holds pcb.glb (the site's models/ dir, not an enclosure output dir), since
    this would delete it."""
    if os.path.exists(os.path.join(out_dir, "pcb.glb")):
        sys.exit("refusing to clear %s: it holds pcb.glb (not an enclosure "
                 "output directory; use models/enclosure)" % out_dir)
    for name in os.listdir(out_dir):
        path = os.path.join(out_dir, name)
        if name == "stl" and os.path.isdir(path):
            shutil.rmtree(path)
        elif name.endswith(".glb") or name == "parts.json":
            os.remove(path)


def edge_cuts_origin(pcb_file):
    """Min (x, y) in mm over every Edge.Cuts graphic's coordinates -- the
    board-local origin the .scad files' board_x/board_y are measured from."""
    with open(pcb_file) as f:
        text = f.read()
    xs, ys = [], []
    for block in re.split(r"\n\t\(", text):
        if not block.startswith("gr_") or '(layer "Edge.Cuts")' not in block:
            continue
        for x, y in re.findall(r"\((?:start|end|mid|center|xy) (-?[\d.]+) (-?[\d.]+)\)", block):
            xs.append(float(x))
            ys.append(float(y))
    if not xs:
        raise ValueError("no Edge.Cuts graphics in %s" % pcb_file)
    return min(xs), min(ys)


def footprint_board_xy(pcb_file, ref):
    """Board-local (x, y) in mm of footprint `ref`'s anchor (its `(at ...)`
    minus the Edge.Cuts origin), or None if the board has no such ref."""
    with open(pcb_file) as f:
        text = f.read()
    ox, oy = edge_cuts_origin(pcb_file)
    for block in re.split(r"\n\t\(footprint ", text)[1:]:
        if not re.search(r'\((?:property "Reference"|fp_text reference) "%s"' % re.escape(ref), block):
            continue
        m = re.search(r"\n\t\t\(at (-?[\d.]+) (-?[\d.]+)", block)
        if m:
            return float(m.group(1)) - ox, float(m.group(2)) - oy
    return None


def shell_j401(bv, rev):
    """Board (x, y) where back_shell.scad puts the USB-C opening for `rev`:
    J401_BOARD_REV_<rev>, or plain J401_BOARD for a file without BOARD_REV
    (rev None). None if the file doesn't say (no board then matches)."""
    w = bv.get("J401_BOARD_REV_" + rev) if rev else bv.get("J401_BOARD")
    if isinstance(w, (list, tuple)) and len(w) >= 2 and all(isinstance(c, (int, float)) for c in w[:2]):
        return w[0], w[1]
    return None


def board_rev_of(pcb_file, bv, revs):
    """Which of the rendered shell revisions `revs` a board fits: the one whose
    USB-C opening (shell_j401) its J401 sits on, within J401_TOL -- the same
    test check_fit.py makes. Returns (rev or None if none match, J401 xy)."""
    j = footprint_board_xy(pcb_file, "J401")
    if j is None:
        return None, None
    for r in revs:
        w = shell_j401(bv, r)
        if w and math.hypot(j[0] - w[0], j[1] - w[1]) <= J401_TOL:
            return r, j
    return None, j


def rot_x(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    m = np.eye(4)
    m[1, 1], m[1, 2], m[2, 1], m[2, 2] = c, -s, s, c
    return m


def translate(x, y, z):
    m = np.eye(4)
    m[:3, 3] = [x, y, z]
    return m


def mat3(rows, t=(0, 0, 0)):
    m = np.eye(4)
    m[:3, :3] = np.array(rows, dtype=float)
    m[:3, 3] = t
    return m


def main():
    ap = argparse.ArgumentParser(description="Render the enclosure parts into preview GLBs.")
    ap.add_argument("enclosure_dir")
    ap.add_argument("out_dir")
    ap.add_argument("--pcb", nargs=3, action="append", default=[],
                    metavar=("RAW_GLB", "PCB_FILE", "SOURCE"),
                    help="a board for the assembly: kicad-cli's raw GLB export, the .kicad_pcb it came from "
                         "and a short description of where it came from (shown on the page). It goes into "
                         "the assembly of the BOARD_REV whose J401 position it matches. Repeatable.")
    args = ap.parse_args()
    enc, out_dir = args.enclosure_dir, args.out_dir
    os.makedirs(out_dir, exist_ok=True)
    clear_outputs(out_dir)
    work = tempfile.mkdtemp(prefix="encl")

    def src(name):
        return os.path.join(enc, name + ".scad")

    fv = scad_vars(src("front_shell"))
    bv = scad_vars(src("back_shell"))
    kv = scad_vars(src("knob"))
    av = scad_vars(src("antenna_mount"))

    BODY_T, LEAN = bv["BODY_T"], bv["LEAN_DEG"]
    MARGIN_X = bv["MARGIN_X"]
    QTOP = bv["QTOP"]
    Z_PCB_FRONT = fv["FRONT_SHELL_DEPTH"]
    PCB_T = bv["PCB_T"]

    # Board revisions to render. Without the toggle (an older back_shell.scad)
    # there is a single variant, rev None: no -D, no _rev_ suffix in names.
    # Problems that don't stop the export are listed in parts.json
    # ("warnings") so the page shows them, not just the container log.
    revs, default_rev, warnings = board_revs(src("back_shell"))
    for w in warnings:
        print("[enclosure] WARNING: " + w, file=sys.stderr)
    variant_revs = revs or [None]

    def suffix(rev):
        return "" if rev is None else "_rev_" + re.sub(r"[^a-z0-9]+", "_", rev.lower())

    def rev_name(rev):
        return "" if rev is None else "Rev " + rev

    def shell_name(rev):
        return "the %s shell" % rev_name(rev) if rev else "the back shell"

    # Face frame -> world: mirror Z into the back shell's local frame, then lean.
    face_to_world = rot_x(-LEAN) @ mat3([[1, 0, 0], [0, 1, 0], [0, 0, -1]], (0, 0, BODY_T))
    local_to_world = rot_x(-LEAN)

    # ---- openscad jobs: (key, rev) -> (scad, defs); rev is None for parts
    # that don't read BOARD_REV.
    def wrapper(key, file, strip, body):
        lib = os.path.join(work, "lib_%s.scad" % key)
        strip_calls(src(file), lib, strip)
        for libf in ("common", "display_mount", "front_standoffs"):   # pilink-crd: front_shell's libraries
            shutil.copy(src(libf), os.path.join(work, libf + ".scad"))
        w = os.path.join(work, "w_%s.scad" % key)
        with open(w, "w") as f:
            f.write("include <%s>\n%s\n" % (lib, body))
        return w

    base_jobs = {
        "front_shell": (src("front_shell"), []),
        "back_shell": (src("back_shell"), ['PART="back_shell"']),
        "knob": (src("knob"), []),
        "button_plunger": (wrapper("plunger", "button_plunger", ["button_plungers_x4"], "button_plunger();"), []),
        "antenna_mount": (src("antenna_mount"), []),   # renders antenna_mount_printable()
    }
    jobs = {}
    for key, (scad, defs) in base_jobs.items():
        for rev in (variant_revs if key in REV_PARTS else [None]):
            jobs[(key, rev)] = (scad, defs + (['BOARD_REV="%s"' % rev] if rev else []))

    def job_name(job):
        key, rev = job
        return key + (" (%s)" % rev_name(rev) if rev else "")

    def render(job):
        scad, defs = jobs[job]
        out = os.path.join(work, job[0] + suffix(job[1]) + ".stl")
        ok, log = run_openscad(scad, out, defs)
        return job, ok, out, log

    meshes = {}   # (key, rev) -> mesh

    def mesh_for(key, rev):
        return meshes.get((key, rev if key in REV_PARTS else None))

    with cf.ThreadPoolExecutor(max_workers=min(4, os.cpu_count() or 1)) as ex:
        for job, ok, out, log in ex.map(render, jobs):
            if not ok:
                print("[enclosure] WARNING: openscad render failed for %s:\n%s" % (job_name(job), log), file=sys.stderr)
                continue
            m = trimesh.load(out, force="mesh")
            m.merge_vertices()
            meshes[job] = m
            # One print STL per part: for a REV_PARTS part, the default
            # BOARD_REV's (what the .scad file renders as it stands).
            if job[1] in (None, default_rev):
                write_print_stl(job[0], m, os.path.join(out_dir, "stl"), LEAN)
            print("[enclosure] rendered %s (%d faces)" % (job_name(job), len(m.faces)))
    write_print_notes(os.path.join(out_dir, "stl"),
                      [k for k, _, _ in PARTS if mesh_for(k, default_rev) is not None])

    # ---- placements in world mm: key -> list of 4x4 transforms
    # front_shell.scad renders front_shell_printable(): the face-frame solid
    # mirrored in X about the face centreline (pilink-8hx.9; the face frame is
    # left-handed, so the unmirrored solid was the shell's mirror image). Undo
    # that mirror to get back to the face frame; with face_to_world's own Z
    # mirror the whole placement is a rotation, so the preview shows the part
    # exactly as printed.
    printed_to_face = mat3([[-1, 0, 0], [0, 1, 0], [0, 0, 1]], (fv["FACE_W"], 0, 0))
    place = {
        "front_shell": [face_to_world @ printed_to_face],
        "back_shell": [np.eye(4)],
    }
    kx = fv["ENCODER_BOARD_CX"] + MARGIN_X
    kq = QTOP - fv["ENCODER_BOARD_CY"]
    # knob +z (up from its underside) -> face-frame -Z (outward), KNOB_GAP proud
    place["knob"] = [face_to_world @ mat3([[1, 0, 0], [0, 1, 0], [0, 0, -1]], (kx, kq, -kv["KNOB_GAP"]))]
    place["button_plunger"] = [
        face_to_world @ translate(fv[n][0] + MARGIN_X, QTOP - fv[n][1], 0)
        for n in ("BTN_Y", "BTN_X", "BTN_B", "BTN_A")]
    if ("antenna_mount", None) in meshes:
        lo, hi = meshes[("antenna_mount", None)].bounds
        wall_inner_q = fv["FACE_H"] - fv["WALL"]
        zmid = (fv["FACE_T"] + BODY_T - bv["BACK_WALL_T"]) / 2
        # local x -> X; local z (away from the land) -> down from the top wall;
        # local y -> centred in the cavity depth, reversed so the whole map is a
        # rotation (det +1 after the face->world mirror), not a reflection.
        # The printed part's +Y faces the front, so its cable channel + clip
        # land in the front cavity at the right end (pilink-atv; check_fit.py
        # uses the same placement and checks that).
        place["antenna_mount"] = [face_to_world @ mat3(
            [[1, 0, 0], [0, 0, -1], [0, -1, 0]],
            (av["MOUNT_X_MIN"], wall_inner_q, zmid + (lo[1] + hi[1]) / 2))]

    MM = np.diag([0.001, 0.001, 0.001, 1.0])

    def coloured(mesh, rgba, T):
        m = mesh.copy()
        m.apply_transform(MM @ T)
        if m.volume < 0:
            m.invert()
        # glTF baseColorFactor is linear; convert from the sRGB picks above so
        # the viewer shows the intended colour rather than a washed-out one.
        linear = [(c / 255.0) ** 2.2 for c in rgba[:3]] + [rgba[3] / 255.0]
        m.visual = trimesh.visual.TextureVisuals(material=PBRMaterial(
            baseColorFactor=linear, metallicFactor=0.0, roughnessFactor=0.6))
        return m

    # "all_parts": every key in PARTS, rendered or not -- export.sh prunes
    # served STLs of any part not in it (a part dropped from PARTS).
    # "board_revs"/"default_board_rev": the page's Rev switch; a part or the
    # assembly with a "variants" map ({rev: {"file": ...}}) follows it, and
    # its "file" is the default revision's (what an older page shows).
    # "warnings" (added at the end): non-fatal problems, shown on the page.
    manifest = {"assembly": None, "parts": [], "all_parts": [k for k, _, _ in PARTS],
                "board_revs": revs or [], "default_board_rev": default_rev}
    for key, label, rgba in PARTS:
        files = {}
        for rev in (variant_revs if key in REV_PARTS else [None]):
            if (key, rev) not in meshes:
                continue
            # Individual view: a single copy, in its assembled pose.
            name = key + suffix(rev)
            single = trimesh.Scene()
            single.add_geometry(coloured(meshes[(key, rev)], rgba, place[key][0]), node_name=name, geom_name=name)
            single.export(os.path.join(out_dir, name + ".glb"))
            files[rev] = name + ".glb"
        if not files:
            continue
        entry = {"key": key, "label": label, "color": "#%02x%02x%02x" % rgba[:3]}
        if None in files:
            entry["file"] = files[None]
        else:
            entry["file"] = files.get(default_rev) or next(iter(files.values()))
            entry["variants"] = {rev: {"file": f} for rev, f in files.items()}
        manifest["parts"].append(entry)

    # ---- PCBs: kicad-cli GLB is metres, X = board x, Z = board y (KiCad
    # coordinates, board origin at the Edge.Cuts top-left), Y = up out of
    # F.Cu (bottom surface at Y = 0). Map to the back shell's local frame:
    #   X = bx + MARGIN_X, Q = QTOP - by, bz = BODY_T - Z_PCB_FRONT - PCB_T + h
    # (a proper rotation: F side faces forward, toward the viewer).
    # A board goes only into the assembly of a rendered shell whose USB-C
    # opening its J401 sits on (board_rev_of), never into another: that
    # holds in the single-variant fallback too (only the default revision
    # rendered, or no BOARD_REV at all), so a mismatched board is left out
    # rather than shown in the wrong shell.
    def warn(msg):
        print("[enclosure] WARNING: " + msg, file=sys.stderr)
        warnings.append(msg)

    boards = {}   # rev -> (raw_glb, pcb_file, source)
    for raw, pcb_file, source in args.pcb:
        if not (os.path.exists(raw) and os.path.exists(pcb_file)):
            print("[enclosure] WARNING: PCB %s (%s) not available; not placed" % (pcb_file, source), file=sys.stderr)
            continue
        try:
            rev, j = board_rev_of(pcb_file, bv, variant_revs)
        except Exception as e:
            warn("could not read J401 from the PCB from %s (%s); not placed" % (source, e))
            continue
        if j is None:
            warn("the PCB from %s has no J401; not placed" % source)
            continue
        if rev is None:
            want = ", ".join("%s (%.2f, %.2f)" % ((rev_name(r) or "shell",) + shell_j401(bv, r))
                             for r in variant_revs if shell_j401(bv, r)) or "none known"
            warn("the PCB from %s has J401 at (%.2f, %.2f), which matches no rendered shell's USB-C "
                 "opening (%s); not placed" % (source, j[0], j[1], want))
            continue
        print("[enclosure] PCB from %s fits %s (J401 at %.2f, %.2f)" % (source, shell_name(rev), j[0], j[1]))
        if rev in boards:
            warn("the PCB from %s also fits %s; keeping the one from %s" % (source, shell_name(rev), boards[rev][2]))
            continue
        boards[rev] = (raw, pcb_file, source)

    def pcb_meshes(raw, pcb_file):
        pcb = trimesh.load(raw)
        ox, oz = edge_cuts_origin(pcb_file)
        board_to_local = mat3(
            [[1000, 0, 0], [0, 0, -1000], [0, 1000, 0]],
            (MARGIN_X - ox, QTOP + oz, BODY_T - Z_PCB_FRONT - PCB_T))
        T = MM @ local_to_world @ board_to_local
        out = []
        for m in pcb.dump(concatenate=False):
            m.apply_transform(T)
            out.append(m)
        return out, (ox, oz)

    # ---- one assembly per revision: every part in place (the REV_PARTS
    # parts in that revision) plus that revision's board, if one was given.
    assemblies = {}
    for rev in variant_revs:
        scene = trimesh.Scene()
        for key, label, rgba in PARTS:
            m = mesh_for(key, rev)
            if m is None:
                continue
            for i, T in enumerate(place[key]):
                scene.add_geometry(coloured(m, rgba, T), node_name="%s_%d" % (key, i), geom_name="%s_%d" % (key, i))
        if not scene.geometry:
            continue
        missing = [k for k, _, _ in PARTS if mesh_for(k, rev) is None]
        with_pcb, source = False, None
        if rev in boards:
            raw, pcb_file, source = boards[rev]
            try:
                pm, (ox, oz) = pcb_meshes(raw, pcb_file)
                for i, m in enumerate(pm):
                    scene.add_geometry(m, node_name="pcb_%d" % i, geom_name="pcb_%d" % i)
                with_pcb = True
                print("[enclosure] PCB from %s placed in the assembly with %s (board origin %.1f, %.1f)"
                      % (source, shell_name(rev), ox, oz))
            except Exception as e:  # keep the enclosure-only assembly
                print("[enclosure] WARNING: could not place PCB from %s in assembly: %s" % (source, e), file=sys.stderr)
        name = "assembly" + suffix(rev)
        scene.export(os.path.join(out_dir, name + ".glb"))
        if with_pcb:
            what = "with PCB" + (" from " + source if rev else "")
        else:
            what = "no %s PCB found" % (rev_name(rev) or "matching")
        if missing:
            what += ("; " if what else "") + "missing: " + ", ".join(missing)
        alabel = "Assembly" + (", " + rev_name(rev) if rev else "") + (" (%s)" % what if what else "")
        assemblies[rev] = {"file": name + ".glb", "label": alabel, "pcb": with_pcb, "pcb_source": source}

    if assemblies:
        d = assemblies.get(default_rev) or next(iter(assemblies.values()))
        manifest["assembly"] = {"key": "assembly", "label": d["label"], "file": d["file"], "pcb": d["pcb"]}
        if None not in assemblies:
            manifest["assembly"]["variants"] = assemblies
    manifest["warnings"] = warnings
    with open(os.path.join(out_dir, "parts.json"), "w") as f:
        json.dump(manifest, f, indent=1)
    print("[enclosure] wrote %d part GLBs + %d assemblies (%s) to %s" % (
        len([n for n in os.listdir(out_dir) if n.endswith(".glb")]) - len(assemblies), len(assemblies),
        ", ".join(rev_name(r) or "single" for r in assemblies), out_dir))
    return 0 if len(meshes) == len(jobs) else 1


if __name__ == "__main__":
    sys.exit(main())
