#!/bin/bash
# The fire under the shawarma for three players: the guest clicks the iron of the tower twice, the host pushes the one of the spit in by holding,
# the third comes afterwards. All three have to have the same two fires.
#   tests/shawarma_fire_two.sh      (needs `godot` on the path, nothing else running; about 50 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 75 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; wait 2; go -8.05 -6.6; wait .4; to -8.55 .47 -7.47 .4; wait .6; down; wait 1.5; up; wait 1; until 3; wait 6; fires; wait 3" a &
sleep 0.5
play "wait 2; join 127.0.0.1; until 2; wait 2; go 4.58 .75; wait .4; to 5.22 .67 1.12 .4; wait .6; click; wait 1.3; click; wait 1.3; until 3; wait 6; fires; wait 3" b &
sleep 14
play "wait 2; join 127.0.0.1; until 3; wait 6; fires; wait 3" c &
wait
grep -hE "SCRIPT ERROR|rpc|push_error" "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import sys
t = [{w[1]: (float(w[2]), float(w[4]), float(w[6])) for w in (l.split() for l in open(f)) if w and w[0] == "FIRE"} for f in sys.argv[1:]]
print(*t, sep="\n")
if any(len(x) < 2 for x in t): sys.exit("somebody has no fires")
for n in ("Spit", "Tower"):
    if any(abs(x[n][0] - t[0][n][0]) > .02 or abs(x[n][1] - t[0][n][1]) > .06 or abs(x[n][2] - t[0][n][2]) > .004 for x in t): sys.exit(n + " is different.")
if t[0]["Tower"][0] != 1.0: sys.exit("two clicks of the guest have not made the tower fierce")
if not .2 < t[0]["Spit"][0] < .9: sys.exit("the host has not pushed the iron of the spit in")
P
r=$?; [ $r -ne 0 ] && tail -n 5 "$T"/?; rm -r "$T"; exit $r
