#!/bin/bash
# Pictures of the washer's house inside:  village/washer/tests/look.sh OUT_DIR HOUR [name | x,y,z,tx,ty,tz,fov ...]
cd "$(dirname "$0")/../../.." || exit 1
mkdir -p "$1"
timeout ${LONG:-120} xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 res://village/washer/tests/look.tscn -- "$@" 2>&1 | grep -E "ERROR|rror|at:|draws" | head -${LINES_:-30}
