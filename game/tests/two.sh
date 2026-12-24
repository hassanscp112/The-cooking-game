#!/bin/bash
# Two players on this machine, no screen. Both press, carry and pass things, then the two tables are compared.
#   tests/two.sh            (needs `godot` on the path; about 15 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 40 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; wait .5; on dough .3 0 .03 0; down; wait .5; drag .1 .05 .4; drag -.1 0 .3; up; wait .5; on bowl#0 .3 .078 .07 0; click; wait .4; to .1 1 .25 .4; click; wait 3; sum; wait 1.5" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait 4.2; on bowl#0 .3 .078 .07 0; click; wait .4; to .3 1 .45 .3; click; wait .4; to 0 1 .6; wait 1.6; sum" b &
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
for i, (x, y) in enumerate(zip(a[2], b[2])):
    if max(abs(p - q) for p, q in zip(x, y)) >= 0.03: print("thing", i, x, y)
print("dough %.2f and %.2f, presses %d and %d, things at most %.3f m apart" % (a[0], b[0], a[1], b[1], far))
who = [[l.split()[1:] for l in open(f) if l.startswith("WHO")][0] for f in sys.argv[1:3]]
for i, (p, q) in enumerate(zip(a[2], b[2])):
    if max(abs(x - y) for x, y in zip(p, q)) > 0.03: print("  %d %s / %s  at %s / %s" % (i, who[0][i], who[1][i], p, q))
sys.exit(0 if abs(a[0] - b[0]) < 0.6 and a[1] == b[1] and a[1] > 0 and far < 0.03 else "The two tables are different.")
P
r=$?; rm -r "$T"; exit $r
