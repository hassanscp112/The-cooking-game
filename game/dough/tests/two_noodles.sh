#!/bin/bash
# Three players on this machine, no screen: the first folds a sheet of dough twice and slices half of it, the second sees that and slices the
# rest, the third comes then and sees the strips; the second shakes them up, and in the end all three see the same bundles of noodles.
#   dough/tests/two_noodles.sh      (needs `godot` on the path; about 50 seconds)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout 90 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
FOLD="on 7000 .3; down; wait .4; drag 0 -.30 .6; drag 0 .20 .35; drag 0 .30 .4; up; wait 1.0"
SLICE="drag .15 0 .5; drag -.15 0 .5; drag .15 0 .5; drag -.15 0 .5"
SHAKE="drag .12 0.05 .3; drag -.12 0.05 .3; drag .12 -0.05 .3; drag -.12 -0.05 .3"
play "start; wait .5; off trough; until 2; wait 1; sheet 3.42 .89 -.42 420 .16; wait .3; go 2.72 -.42; $FOLD; $FOLD; doughs; go -.7 -1.1; on knife .3; click; wait .9; go 2.72 -.42; on 7000 .3; wait .3; down; wait .2; $SLICE; drag .10 0 .4; strips; up; wait 2; strips; doughs; to 9 1.2 -.42 .3; go 2.4 .6; until 3; wait 17; strips; wait 1.5" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; go 2.2 -1.2; wait 7.1; doughs; wait 7.0; strips; wait 1.6; strips; doughs; until 3; wait 4; go 2.72 -.42; on strips .3; wait .3; down; wait .2; $SHAKE; $SHAKE; $SHAKE; up; wait 2.5; strips; wait 5" b &
sleep 21
play "wait .5; join 127.0.0.1; until 3; wait 2; strips; doughs; wait 15; strips; wait .5" c &
wait
for f in a b c; do echo "== $f"; grep "STRIPS\|BUNDLE\|DOUGH 7\|SCRIPT\|rpc" $T/$f | cut -c1-260; done
