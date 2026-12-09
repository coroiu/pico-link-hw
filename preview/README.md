# Hardware preview service

A local docker-compose service that watches `../hardware/*.kicad_pcb`,
`../hardware/*.kicad_sch` and `../enclosure/*.scad` for changes, re-exports
the PCB to GLB (plus a 2D render) and the root schematic sheet to PDF, and
serves a page with Google's `<model-viewer>` web component so you can check
design progress in a browser without asking Claude -- on this machine or on
your phone over the LAN.

## Run it

```sh
cd preview
docker compose up --build
```

Then visit `http://<this-machine's-LAN-IP>:8788/` (or `http://localhost:8788/`).
The port is bound on `0.0.0.0`, so it's reachable from other devices on the
same network. (Host port is 8788, not 8787, to dodge a clash with something
else already using 8787 on the host; change the left side of the `ports:`
mapping in `docker-compose.yml` if 8788 is also taken on your machine.)

Edit `hardware/*.kicad_pcb`, any `hardware/*.kicad_sch` sheet, or
`enclosure/*.scad` while the stack is running and the page updates within a
few seconds -- no restart needed.

`scripts/` and `site/index.html` are mounted from the checkout over the
copies baked into the image, so the container always runs the export code
that's checked out: editing an `export*.py`/`export.sh` re-exports on the
spot, and an `entrypoint.sh` or `index.html` change needs only
`docker compose restart`. Before this mount existed, a restart kept running
the scripts copied in at the last `--build`, which is how the preview came to
show the front shell mirrored after the scripts had been fixed
(pilink-8hx.13). Changes to `Dockerfile` or `docker-compose.yml` itself
still need `docker compose up -d --build` (a plain `restart` doesn't apply
compose changes).

## How it works

- Base image: `kicad/kicad:10.0` (ships `kicad-cli`), plus `openscad`,
  `trimesh` (pip; for STL -> GLB, since OpenSCAD has no native glTF
  export) and `inotify-tools` (file watcher), installed in `Dockerfile`.
- `scripts/export.sh` finds the first `*.kicad_pcb` under `hardware/` and
  exports it straight to GLB (and a 2D SVG render) via `kicad-cli`. It then
  runs `scripts/export_enclosure.py`, which renders every enclosure part
  (front shell, back shell + fins, knob, button plunger,
  antenna mount) to STL via `openscad` (in parallel), converts them with
  `trimesh` into one coloured GLB per part (the back shell once per board
  revision, see "Board revisions" below) plus one assembly GLB per board
  revision -- every part in its assembled position, with the PCB placed using the .scad files' own
  face mapping (`X = board_x + 2.5`, `Q = 53 - board_y`, from `enclosure/common.scad`; PCB front surface
  7.5mm behind the outer face) and the back shell's `LEAN_DEG` lean -- and a
  `parts.json` manifest the page's part picker is built from. Each GLB is
  meshopt-compressed like the PCB one. It also finds the root
  schematic sheet (the `*.kicad_sch` whose basename matches the project's
  `*.kicad_pro` file -- the project's child sheets are separate `.kicad_sch`
  files that would sort first alphabetically, so a name match against the
  `.kicad_pro` is used to pick the root rather than picking the first file by
  name) and exports it to a single PDF via `kicad-cli sch export pdf`, which
  pulls in every hierarchical child sheet as extra pages.
- `scripts/export_fab.py` (last step of `export.sh`) builds the page's Files
  section under `site/fab/`: a JLCPCB Gerber+drill zip (Protel extensions,
  Excellon PTH/NPTH), a BOM CSV (Comment, Designator, Footprint, LCSC Part #)
  and a CPL CSV (Designator, Mid X, Mid Y, Layer, Rotation), all via
  `kicad-cli` with `--exclude-dnp` (CPL positions/rotations recomputed with
  `pcbnew` as Fabrication-Toolkit does: pad-bbox centre, bottom rotation
  `180 - rot`, package offset table, `[0,360)`), plus one print-oriented STL
  per enclosure part (rendered by `export_enclosure.py`, which owns the part
  list and each part's print orientation) and `fab.json` (names, sizes, generation time, source git
  commit, parts without LCSC, parts to double-check). The schematic has no
  LCSC field, so LCSC numbers are parsed from `hardware/BOM.md`. The source
  commit comes from `../.git` mounted read-only; in a git worktree `.git` is
  a file and the commit shows as "unknown" (override the mount with
  `GIT_DIR_MOUNT`). `site/fab` is a symlink into `site/fab.d/<timestamp>`,
  swapped atomically; a failed fab export keeps the previous files but sets
  `fab_status` in `status.json`, which the page shows as STALE. BOM.md edits
  and git commits (reflog) also trigger a re-export.
- The PCB GLB (copper tracks, pads, vias and zones/GND pours included) is
  post-processed with `gltf-transform optimize` (meshopt compression, no
  simplification): the raw `kicad-cli` export is ~13.5MB in ~17k separate
  primitives, which lags in the browser; optimized it's ~1.1MB in 3 draw
  calls with identical geometry. `site/index.html` points `<model-viewer>`
  at the vendored meshopt decoder.
- `scripts/entrypoint.sh` runs that export once, starts a plain
  `python3 -m http.server` on `0.0.0.0:$PORT`, then runs `inotifywait` in
  monitor mode against the mounted `hardware/`/`enclosure/` directories and
  re-runs the export whenever a `.kicad_pcb`, `.kicad_sch` or `.scad` file
  changes.
- `site/index.html` polls `/status.json` every 5s for the last export
  timestamp and cache-busts the `<model-viewer>`/image/PDF URLs when it
  changes, so the page updates live without a manual refresh (a plain
  refresh works too).

## Board revisions (Rev A / Rev B switch)

`enclosure/back_shell.scad` has a `BOARD_REV` Customizer toggle (`"A"`, the
default, or `"B"`; `pilink-u01`) that moves the USB-C opening between the
Rev A and Rev B J401 positions. Every export renders the back shell once per
revision listed in that toggle's `// [A, B]` annotation (`-D BOARD_REV=...`),
as `back_shell_rev_a.glb` / `back_shell_rev_b.glb`, and builds one assembly
per revision (`assembly_rev_a.glb` / `assembly_rev_b.glb`). Parts that don't
read `BOARD_REV` (front shell, knob, button plunger, antenna mount: every
part not in `export_enclosure.py`'s `REV_PARTS`) are rendered once, as
before. `parts.json` lists the revisions (`board_revs`,
`default_board_rev`) and gives the back shell and the assembly a `variants`
map; the page's **Rev A / Rev B** switch (next to the part picker, default
Rev A, remembered per browser) picks which variant is shown. Both are
rebuilt on every export, so switching needs no restart and never shows a
stale copy. The served print STL (`stl/back_shell.stl`, in the Files
section) is the default revision's. Labelled (`// [A:Rev A, B:Rev B]`) and
quoted entries are read by their value. If the value list can't be read,
the export doesn't fail: only the default revision is rendered (the switch
disappears) and the page shows a warning. Such warnings go into
`parts.json`'s `warnings`.

Each assembly gets the board of its own revision. `export.sh` exports the
working tree's `hardware/*.kicad_pcb` (Rev B now) and the same file at the
`rev-a` git tag (the board as fabricated, read with `git show` from the
mounted `../.git`; `PREVIEW_REV_A_REF` overrides the ref), and
`export_enclosure.py` places each board in the assembly of the revision its
J401 position matches (`back_shell.scad`'s `J401_BOARD_REV_<rev>`, the check
`check_fit.py` also makes). A board that fits no rendered shell is left
out, with a warning, never put in the wrong one. That still holds when only
the default revision was rendered. A revision with no matching board gets
an enclosure-only assembly, labelled "no Rev X PCB found" on the page. That is
what happens when the stack runs from a git worktree (`.git` is a file
there, so the tag can't be read): point `GIT_DIR_MOUNT` at the main
checkout's `.git` to get the Rev A board. The top "PCB (3D)" card and the 2D
renders still show the working-tree board only.

## Adding enclosure parts

`export_enclosure.py` has an explicit part list (`PARTS` plus each part's
placement) rather than globbing `enclosure/*.scad`, because each file uses
its own frame and some need a `-D PART=...` flag or a wrapper. A new part
file needs an entry there to show up.

Removing a part from `PARTS` removes it from the page too: every export
rebuilds `site/models/enclosure/` and the enclosure STLs from the current
list (the output directory is replaced, not added to), and `export.sh`'s
`prune_fab_stl` deletes the retired part's STL from every kept `site/fab.d/`
generation and drops it from that generation's `fab.json`. Anything else in
`site/models/` besides `pcb.glb` and `enclosure/` (e.g. an old
`enclosure.glb`) is removed as well.

## Known cosmetic issue

Some `kicad-cli` builds export PCB GLB models with all faces white (copper
layer colors not preserved in the GLB material). This is cosmetic only and
not something this pipeline works around.
