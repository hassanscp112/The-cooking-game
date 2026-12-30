#!/bin/bash
# Builds and shows the village. From anywhere:
#   see.sh build [quick]                    build.py and godot --import. quick: rougher shade, half the time
#   see.sh sun                              the sun's shade over everything (100 s): only before a version is handed over
#   see.sh look OUT "hour 15; clear; cam X Y Z TX TY TZ FOV; shot a"     tests/village_look.gd, without the kitchen
#   see.sh near OUT NAME "shot hour ex ez lx lz pitch" ...               through a cook's eyes. NAME: a building; from (ex, ez) one looks towards (lx, lz), both in that
#                                           building's own frame (+z out of its front). pitch in radians. NAME world: metres of the world
#   see.sh walk                             can feet reach every door, counter and seat? How long does it take? (90 s)
H="$(cd "$(dirname "$0")" && pwd)"; G="$H/../../../game"; T="${TMPDIR:-/tmp}/village_see"; mkdir -p "$T"; export MESA_SHADER_CACHE_DIR="$T/mesa"
X="xvfb-run -a"
import_() { (cd "$G" && timeout 170 godot --headless --import 2>&1 | grep -E "SCRIPT ERROR|Parse|ERROR: .*village" | head -5); }
walk_() { (cd "$G" && timeout 280 godot --headless --fixed-fps 60 res://tests/village_walk.tscn -- "$T/walk.json" 2>&1 | grep -vE "leak|^$|^ *at: |Leaked|godot-cpu-note|WARNING" | tail -40); }
case "$1" in
build) (cd "$H" && { [ "$2" = quick ] && export QUICK=1; python3 build.py "$G/assets/village" > "$T/build.log" 2>&1 || { tail -8 "$T/build.log"; exit 1; }; tail -1 "$T/build.log"; }) && import_ ;;
sun) (cd "$G" && timeout 170 $X godot res://tests/bake_sun.tscn -- village 2>&1 | grep -E "SCRIPT ERROR|gd:" | head -3); import_ ;;
look) mkdir -p "$2"; (cd "$G" && timeout 170 $X godot --resolution 1280x720 res://tests/village_look.tscn -- "$(realpath "$2")" "$3" 2>&1 | grep -E "SCRIPT|Parse|gd:" | head) ;;
near) O="$(mkdir -p "$2" && realpath "$2")"; N="$3"; shift 3; [ -f "$T/walk.json" ] || walk_ > /dev/null
	mapfile -t A < <(cd "$H" && python3 - "$N" "$@" <<'P'
import sys; sys.path.insert(0, '.')
import plan as at
n = sys.argv[1]
o = at.HOUSES.get(n) or at.L.get(n) or dict(at=[0, 0], turn=0)
for a in sys.argv[2:]:
    name, hour, *v = a.split(); v = [float(x) for x in v]
    q = at.outof(o['at'], o['turn'], [v[:2], v[2:4]])
    print('%s %s %.2f %.2f %.2f %.2f %.3f' % (name, hour, *q[0], *q[1], v[4]))
P
)
	(cd "$G" && timeout 280 $X godot --fixed-fps 60 --resolution 1280x720 res://tests/film_village.tscn -- "$T/walk.json" stills "$O" "${A[@]}" 2>&1 | grep -E "LOAD|PARTS|SCRIPT|gd:") ;;
walk) walk_ ;;
*) sed -n 2,12p "$0" ;;
esac
