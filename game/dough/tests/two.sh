#!/bin/bash
# Two players on this machine, no screen: one kneads and rolls, the other watches, kneads too, and their doughs are compared.
#   dough/tests/two.sh            (needs `godot` on the path; about 20 seconds)
cd "$(dirname "$0")/../.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 60 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
K="drag .02 -.26 .3; drag -.02 .24 .35; wait .05"
play "start; until 2; wait .5; go 4.14 0.15; on dough .3; down; wait .4; $K; $K; $K; up; wait 2; sum; wait 4; on pin .4; click; wait .9; see; on dough .4; see; down; wait .3; drag 0 -.2 .2; drag 0 .44 .4; drag 0 -.44 .4; drag 0 .44 .4; up; wait 2; sum; wait 1.5" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; go 4.14 0.85; wait 4.9; sum; wait .3; on dough .3; down; wait .4; $K; up; wait 7.2; sum" b &
wait
grep -h "SEE" "$T/a" | cut -c1-110
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b"
python3 - "$T/a" "$T/b" <<'P'
import re, sys
def tables(f):
    out = [(float(re.search(r"dough ([\d.]+)", l)[1]), int(re.search(r"presses (\d+)", l)[1]), float(re.search(r" r ([\d.]+)", l)[1])) for l in open(f) if l.startswith("SUM")]
    if len(out) != 2: sys.exit("no tables from " + f + "\n" + open(f).read()[-1500:])
    return out
a, b = tables(sys.argv[1]), tables(sys.argv[2])
ok = True
for what, x, y in zip(["after one kneaded", "after both kneaded and one rolled"], a, b):
    fine = abs(x[0] - y[0]) < x[0] * .01 and abs(x[2] - y[2]) < .002 and x[1] == y[1] and x[1] > 10
    ok &= fine
    print("%-36s heights %.2f and %.2f, wide %.3f and %.3f, presses %d and %d %s" % (what, x[0], y[0], x[2], y[2], x[1], y[1], "" if fine else "  WRONG"))
sys.exit(0 if ok else "The two doughs are different.")
P
r=$?; rm -r "$T"; exit $r
