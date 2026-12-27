#!/bin/bash
# One player cuts sheets off a big piece with the long knife, the friend beside them sees every sheet land, takes the stack and puts it down
# somewhere else, and a third player comes when it is done. Then the three tables have to be the same.
#   tests/sheets_two.sh            (needs `godot` on the path; about 30 seconds)
cd "$(dirname "$0")/.."
export OLD_TABLE=1        # the places on the table of version 0.11
T=$(mktemp -d)
play() { timeout 70 godot --headless --max-fps 60 res://tests/beast_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; slab marinated_beef; until 2; wait 2; on 6960 .3 -.09 .05 0; wait .5; down; wait 4.6; up; wait 6; until 3; wait 4; foods; tools; wait 3" a &
sleep 0.5
play "slab marinated_beef; wait 1; join 127.0.0.1; until 2; go -.10 -1.05; wait 9; to -.45 1.05 -.17 .4; wait .3; click; wait 1; to -.45 1 .18 .4; wait .3; click; until 3; wait 5; foods; tools; wait 3" b &
sleep 0.5
play "slab marinated_beef; wait 15; join 127.0.0.1; until 3; wait 4.5; foods; tools; wait 2" c &
wait
grep -hE "SCRIPT ERROR|rpc" -A2 "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import sys
def table(f):
    out = {}
    for l in open(f):
        w = l.split()
        if l.startswith("FOOD"): out[int(w[1])] = ([w[2], w[4], w[6], w[8]], [float(x) for x in w[10:13]])
        if l.startswith("STACK"): out[int(w[1])] = ([w[3], w[4]], [float(x) for x in w[5:8]])
    return out
t = [table(f) for f in sys.argv[1:]]
bad = 0
far = 0.0
for n, o in zip("bc", t[1:]):
    if set(o) != set(t[0]):
        bad += 1; print("other things at", n, sorted(set(o) ^ set(t[0])))
    for i in set(o) & set(t[0]):
        if o[i][0] != t[0][i][0]:
            bad += 1; print("different at", n, i, t[0][i], o[i])
        far = max(far, max(abs(p - q) for p, q in zip(o[i][1], t[0][i][1])))
stacks = [v for v in t[0].values() if len(v[0]) == 2]
print("%d things, stacks of %s, %d differences, at most %.3f m apart" % (len(t[0]), [v[0][0] for v in stacks], bad, far))
sys.exit(0 if bad == 0 and len(stacks) == 1 and int(stacks[0][0][0]) >= 7 and stacks[0][1][0] < -0.5 and far < 0.03 else "The tables are different.")
P
r=$?; [ $r -ne 0 ] && grep -hE "^(FOOD|STACK|SEE)" "$T"/?; rm -r "$T"; exit $r
