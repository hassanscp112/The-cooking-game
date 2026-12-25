#!/bin/bash
# Two players on this machine, no screen: the friend who comes late gets the same hour, and when one asks for the morning it is morning for both.
#   tests/day_two.sh            (needs `godot` on the path; about 20 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 50 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; clock; hour 21.3; until 2; wait 2; clock now; wait 11.0; clock now; wait 2" a &
sleep 0.5
play "wait 2; join 127.0.0.1; until 2; wait 2; clock now; morning; wait 10.0; clock now" b &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b"
python3 - "$T/a" "$T/b" <<'P'
import sys
a, b = ([list(map(float, l.split()[1:])) for l in open(f) if l.startswith("CLOCK")] for f in sys.argv[1:])
print("host", a, "friend", b)
if len(a) != 2 or len(b) != 2: sys.exit("no clocks\n" + open(sys.argv[2]).read()[-1200:])
ok = abs(a[0][0] - b[0][0]) < 0.1 and a[0][0] > 21 and a[0][1] == b[0][1] == 1 and abs(a[1][0] - b[1][0]) < 0.1 and 5.4 < a[1][0] < 6 and a[1][1] == b[1][1] == 2
sys.exit(0 if ok else "The two clocks are different.")
P
r=$?; rm -r "$T"; exit $r
