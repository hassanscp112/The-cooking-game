#!/bin/bash
# When does the graphics card have to prepare something for the first time? Every line after "ready" is a picture that stands still.
#   bash tests/firsts.sh ["start; until 1; NOW cutting; on carrot .3; click; ..."]
#   REAL=1 as in the real game: the menu opens before all paints are ready. COLD=1 the driver remembers nothing either: a new computer
cd "$(dirname "$0")/.."
D=$(mktemp -d)
[ -n "$COLD" ] && export XDG_CACHE_HOME=$D/driver
PLAY="${1:-start; until 1; wait 2; NOW a day; hour 9; yaw 0; wait .3; yaw 1.5; wait .3; yaw 3.1; wait .3; yaw -1.5; wait .3; hour 14; wait .6; hour 18.5; wait .6; hour 21; wait .6; hour 1; wait .6; NOW tea; brew quri 90 tea 300; on glass#0 .3; click; wait .7; on quri .3 0 .05 0; click; wait .7; to -.7 1 .25 .3; down; wait 1; up; wait .8}"
XDG_DATA_HOME=$D timeout ${T:-400} xvfb-run -a -s "-screen 0 1280x720x24" godot --fixed-fps 30 --resolution 640x360 res://tests/firsts.tscn -- x "$PLAY" 2>&1 | grep -E '^ *[0-9]+ ms|^==|^start|SCRIPT ERROR|SHADER ERROR'
