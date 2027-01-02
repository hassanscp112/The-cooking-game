#!/bin/bash
# Two cooks fill a tower that was shaved thin: first the guest presses a stack on, then the host another one, each by only holding. Every push makes the old meat
# give way, and afterwards both have to have the same roll.
#   tests/shawarma_press_two.sh      (needs `godot` on the path, nothing else running; about 40 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 60 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
TAKE="go 4.58 .75; wait .4; to 5.20 .60 1.43 .4; wait .4; click; wait 1.1; to 5.33 .78 .75 .4; wait .7; down; wait 2.8; up; wait .5"
play "start; roll 1 chicken 30; thin 1 .1 .6 .05; until 2; wait 12; $TAKE; wait 2; shaved; wait 4" a &
sleep 0.5
play "wait 2; join 127.0.0.1; until 2; wait 3; $TAKE; wait 10; shaved; wait 1" b &
wait
grep -hE "SCRIPT ERROR|rpc|push_error" "$T"/?
python3 - "$T/a" "$T/b" <<'P'
import sys
t = [{int(w[1]): (int(w[3]), int(w[5]), int(w[7])) for w in (l.split() for l in open(f)) if w and w[0] == "SHAVED"} for f in sys.argv[1:]]
print(*t, sep="\n")
if not t[0] or not t[1]: sys.exit("no rolls")
a, b = t[0][1], t[1][1]
if a[:2] != b[:2] or abs(a[2] - b[2]) > 150: sys.exit("The two are different.")
if a[1] < 34 or a[2] < 25000: sys.exit("nobody has pressed anything on")
P
r=$?; [ $r -ne 0 ] && tail -n 5 "$T"/?; rm -r "$T"; exit $r
