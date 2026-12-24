#!/bin/bash
# Two players on this machine, no screen. Both press, carry and pass things, then the two tables are compared.
#   tests/two.sh            (needs `godot` on the path; about 15 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 40 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; wait .5; on dough .3 0 .05 0; down; wait .5; on dough .4 .05 .03 .04; up; on bowl#0 .3 .08 .06 0; down; wait .3; at .5 .35 .4; wait 2; up; wait 3; sum; wait 1.5" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait 2.8; on bowl#0 .3 .08 .06 0; down; wait 1.2; at .5 .55 .4; up; go -0.6 -1.14; wait .1; on dough .4 0 .04 0; down; wait .4; up; wait 1.6; sum" b &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b"
python3 - "$T/a" "$T/b" <<'P'
import re, sys
def table(f):
    line = [l for l in open(f) if l.startswith("SUM")]
    if not line: sys.exit("no table from " + f + "\n" + open(f).read()[-1500:])
    head, things = line[0].split("|")
    return float(re.search(r"dough ([\d.]+)", head)[1]), int(re.search(r"presses (\d+)", head)[1]), [tuple(map(float, x.split(","))) for x in re.findall(r"\(([^)]*)\)", things)]
a, b = table(sys.argv[1]), table(sys.argv[2])
far = max(max(abs(p - q) for p, q in zip(x, y)) for x, y in zip(a[2], b[2]))
print("dough %.2f and %.2f, presses %d and %d, things at most %.3f m apart" % (a[0], b[0], a[1], b[1], far))
sys.exit(0 if abs(a[0] - b[0]) < 0.6 and a[1] == b[1] and a[1] > 0 and far < 0.03 else "The two tables are different.")
P
r=$?; rm -r "$T"; exit $r
