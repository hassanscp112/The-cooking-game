#!/bin/bash
# Pictures of the shops:  shops/tests/look.sh OUT_DIR HOUR plain|real grocery butcher:door gear:x,y,z,tx,ty,tz,fov
cd "$(dirname "$0")/../.." || exit 1
mkdir -p "$1"
log=$(mktemp)
timeout ${LONG:-60} xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 --quit-after 40000 res://shops/tests/look.tscn -- "$@" > $log 2>&1
grep -E "ERROR|rror|triangles|at:" $log | head -${LINES_:-30}
