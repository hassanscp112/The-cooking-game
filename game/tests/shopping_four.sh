#!/bin/bash
# Four players shop in the pantry together: two fill a basket at the same moment, one with a finger, a third brings a basket from the counter, one comes late.
# All of them have to see the same baskets with the same things in them:  tests/shopping_four.sh   (alone on the machine, about 40 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 110 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
end="until 4; meet in 4; wait 1; forest full"
play "start; until 3; wait 1; beside 39510 -.2 .8 .5; wait .3; click; wait 1; go -3.72 -.34; to -4.614 1.07 -.34 .4; meet go 3; down; wait 1.5; up; wait .5; $end; meet full 4; go 0 -1.1; on board .4 .05 .035 -.05; wait .3; click; wait 3; meet tipped 4; wait 1; forest end; meet over 4; wait 1" a &
sleep 0.5
play "wait 1; join 127.0.0.1; phone; until 3; wait 1; go -3.72 .1; to -4.614 1.07 -.05 .4; meet go 3; finger 1 .5 .5; wait 1.5; lift_finger 1; wait .5; $end; meet full 4; meet tipped 4; wait 1; forest end; meet over 4" b &
sleep 0.5
play "wait 1; join 127.0.0.1; until 3; wait 1; go -3.72 -.6; to -4.614 1.07 -.62 .4; down; wait .8; up; wait .3; meet go 3; down; wait .8; up; wait .5; $end; meet full 4; meet tipped 4; wait 1; forest end; meet over 4" c &
sleep 17
play "wait .5; join 127.0.0.1; $end; meet full 4; meet tipped 4; wait 1; forest end; meet over 4" d &
wait
python3 - "$T" <<'P'
import json, sys
def look(n, when):
    for l in open(f"{sys.argv[1]}/{n}"):
        if l.startswith("FOREST " + when): return json.loads(l.split(" ", 2)[2])["trugs"]
    print("nothing from", n, when); return None
bad = 0
for when in ("full", "end"):
    a = look("a", when); print(when, a)
    for n in "bcd":
        o = look(n, when)
        if a is None or o != a: bad += 1; print(when, "different at", n, o)
    if a:
        full = [t[1] for t in a.values() if t[1]]
        if len(full) != (3 if when == "full" else 2): bad += 1; print(when, "so many baskets are full:", len(full))
print(bad, "wrong"); sys.exit(bad > 0)
P
r=$?; e=$(cat "$T"/? | grep -c "SCRIPT ERROR"); [ "$e" -ne 0 ] && grep -h -A5 "SCRIPT ERROR" "$T"/? | head -30 && r=1
[ $r -ne 0 ] && tail -n 4 "$T"/?; rm -r "$T"; exit $r
