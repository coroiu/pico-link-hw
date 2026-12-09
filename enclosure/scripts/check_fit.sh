#!/usr/bin/env bash
# Run the CAD-level enclosure fit check (check_fit.py).
#
#   enclosure/scripts/check_fit.sh [--board-rev A|B] [check_fit.py args, e.g. --reuse --json out.json]
#
# Board revision (pilink-u01): the enclosure's BOARD_REV Customizer toggle
# (back_shell.scad) picks which PCB the shell is for, and this script checks
# it against the matching board. --board-rev A (the default, as in the .scad)
# checks against the board as fabricated, read from the git tag rev-a
# ($FITCHECK_REV_A_REF overrides the ref) with `git show` into a temp file;
# --board-rev B checks against the working tree's
# hardware/pico-link-hw.kicad_pcb. An explicit --pcb overrides either (host
# route only: the docker route sees only the repo and that temp file).
#
# Host route: used when `openscad` is on PATH and python3 can import pcbnew,
# trimesh, manifold3d, scipy and rtree. Otherwise falls back to the preview
# docker image (has openscad + pcbnew + trimesh) under its own compose
# project, leaving a running `preview` service untouched. The first docker
# run builds that image (~3GB, several minutes); the extra python deps
# (manifold3d scipy rtree) are pip-installed ONCE into a host cache dir
# ($FITCHECK_PYDEPS, default ~/.cache/pilink-fitcheck-pydeps) and reused, so
# later runs need no network. The `<project>_default` compose network created
# by `run` is removed on exit. Snap docker can only bind-mount paths under
# /home, so run from a checkout under /home and keep the cache under /home
# (the Rev A board's temp file goes under the same cache root for that
# reason).
# Generated STLs go to $FITCHECK_WORK (default a fresh mktemp dir on the host;
# in the container they are throwaway unless FITCHECK_WORK names a directory
# to bind-mount) -- never into the repo. Exit status is non-zero if any check
# FAILs.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
# pilink-c6z: the committed single-file Customizer copies (enclosure/dist/)
# must match their sources; fail fast if one is stale. Not counted among
# check_fit.py's checks.
python3 "$HERE/make_customizer.py" --check

# --- board revision -> PCB file (pilink-u01)
REV=A
USER_PCB=0
prev=""
for a in "$@"; do
  case "$a" in
    --board-rev=*) REV="${a#--board-rev=}" ;;
    --pcb|--pcb=*) USER_PCB=1 ;;
  esac
  [[ "$prev" == "--board-rev" ]] && REV="$a"
  prev="$a"
done
case "$REV" in A|B) ;; *) echo "check_fit.sh: --board-rev must be A or B, not '$REV'" >&2; exit 2 ;; esac
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}"
PCBDIR=""
cleanup() {
  docker network rm scadcheck_default >/dev/null 2>&1 || true
  [[ -n "$PCBDIR" ]] && rm -rf "$PCBDIR"
  return 0
}
trap cleanup EXIT
PCB_HOST="hardware/pico-link-hw.kicad_pcb"   # relative to $ROOT
PCB_DOCKER="hardware/pico-link-hw.kicad_pcb" # relative to /work
if [[ "$USER_PCB" == 1 ]]; then
  # The user's --pcb (in "$@") is the only one passed on.
  PCB_HOST=""
  PCB_DOCKER=""
elif [[ "$REV" == A ]]; then
  REF="${FITCHECK_REV_A_REF:-rev-a}"
  mkdir -p "$CACHE"
  PCBDIR="$(mktemp -d "$CACHE/pilink-fitcheck-pcb.XXXXXX")"
  if ! git -C "$ROOT" show "$REF:hardware/pico-link-hw.kicad_pcb" > "$PCBDIR/rev-a.kicad_pcb" 2>/dev/null; then
    echo "check_fit.sh: cannot read hardware/pico-link-hw.kicad_pcb at '$REF' (fetch the tag: git fetch --tags)," >&2
    echo "  or check the Rev B layout with --board-rev B" >&2
    exit 2
  fi
  PCB_HOST="$PCBDIR/rev-a.kicad_pcb"
  PCB_DOCKER="/revpcb/rev-a.kicad_pcb"
fi
REVARGS=(--board-rev "$REV")
PCBARGS=()
[[ -n "$PCB_HOST" ]] && PCBARGS=(--pcb "$PCB_HOST")
if [[ "$USER_PCB" == 1 ]]; then src="your --pcb"
elif [[ "$REV" == A ]]; then src="git ref $REF"
else src="the working tree"; fi
echo "check_fit.sh: board revision $REV, PCB from $src"

# pilink-ebd: the orientation checks need only pcbnew, so run them on the host
# whenever it has pcbnew (no OpenSCAD, trimesh or docker).
if [[ " $* " == *" --orientation-only "* ]] && python3 -c "import pcbnew" >/dev/null 2>&1; then
  cd "$ROOT"
  status=0
  python3 enclosure/scripts/check_fit.py --enclosure enclosure \
    "${PCBARGS[@]}" "${REVARGS[@]}" "$@" || status=$?
  exit $status
fi
if command -v openscad >/dev/null 2>&1 && \
   python3 -c "import pcbnew, trimesh, manifold3d, scipy, rtree" >/dev/null 2>&1; then
  cd "$ROOT"
  status=0
  python3 enclosure/scripts/check_fit.py --enclosure enclosure \
    "${PCBARGS[@]}" "${REVARGS[@]}" --work "${FITCHECK_WORK:-$(mktemp -d)}" "$@" || status=$?
  exit $status
fi
PYDEPS="${FITCHECK_PYDEPS:-$CACHE/pilink-fitcheck-pydeps}"
mkdir -p "$PYDEPS"
cd "$ROOT/preview"
# Run as the host user so the pip cache / work dir are not root-owned.
status=0
docker compose -p scadcheck run --rm --entrypoint bash \
  --user "$(id -u):$(id -g)" -e HOME=/tmp \
  -v "$ROOT/enclosure:/work/enclosure:ro" \
  -v "$ROOT/hardware:/work/hardware:ro" \
  -v "$PYDEPS:/pydeps" \
  ${PCBDIR:+-v "$PCBDIR:/revpcb:ro"} \
  ${FITCHECK_WORK:+-v "$FITCHECK_WORK:/fitwork"} \
  -e PCB_DOCKER="$PCB_DOCKER" \
  preview -c '
set -e
export PYTHONPATH=/pydeps${PYTHONPATH:+:$PYTHONPATH}
python3 -c "import manifold3d, scipy, rtree" 2>/dev/null || \
  pip install --break-system-packages -q --no-cache-dir --target /pydeps manifold3d scipy rtree 2>&1 | grep -v WARNING || true
cd /work
python3 enclosure/scripts/check_fit.py --enclosure enclosure ${PCB_DOCKER:+--pcb "$PCB_DOCKER"} --work "$([ -d /fitwork ] && echo /fitwork || mktemp -d)" "$@"
' bash "${REVARGS[@]}" "$@" || status=$?
exit $status
