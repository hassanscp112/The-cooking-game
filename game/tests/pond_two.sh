#!/bin/bash
# Two players at the pond, no screen. Both cast, both wait for a bite and pull a fish in, one drops it into the bucket. A third comes later.
# Then all three must have the same rods, fish and bait.      tests/pond_two.sh      (about 75 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
END=$(($(date +%s) + 68))
play() { timeout 90 ${GODOT:-godot} --headless --max-fps 60 res://tests/pond.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; port; rods; until 2; bait dough; rod 0; jetty 0.4 -0.45; wait .3; cast; near 1; wait 0.5; pond; fish 35; pond; down; drag 0 .35 .12; land 25; up; wait 1; pond; go -17.4 -2.0; wait .8; on bucket#1 0.4 0 0.2 0; wait .8; click; wait 1.2; pond; untill $END; pond; wait 1" a &
sleep 1.5
play "wait 1; meet; until 2; wait 2.5; rod 1; jetty 0.4 0.45; wait .3; cast; wait 1.5; pond; fish 35; pond; down; drag 0 .35 .12; land 25; wait 1; pond; untill $END; pond; wait 1" b &
sleep .5
play "wait 52; meet; until 3; untill $END; pond; wait .3" c &
wait
grep -hE "SCRIPT ERROR|rpc|res://.*gd:[0-9]" "$T"/? | sort | uniq -c | sort -rn | head -12
for f in a b c; do echo "== $f"; grep -E "^(POND|BITE|LAND|JOB)" "$T/$f"; done
echo "$T"
