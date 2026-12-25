#!/bin/bash
# One player cuts a bunch of spinach into a green heap, chops it finer, sweeps it up and tips it into the pot. The friend looks on,
# and a third player comes when it is done. Then the three tables have to be the same, chip for chip.
#   tests/leaves_two.sh            (needs `godot` on the path; about 40 seconds)
cd "$(dirname "$0")/.."
export OLD_TABLE=1        # the places on the table of version 0.11
T=$(mktemp -d)
play() { timeout 70 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
clear="gone carrot#0; gone carrot#0; gone onion#0; gone onion#0; gone mushroom#0; gone mushroom#0; gone mushroom#0; gone meat#0"
play "start; $clear; give spinach -.40 -.47 90; until 2; wait 1; to -.668 1.06 -.6 .3; click; wait .9; to -.51 1.03 -.47 .3; wait .4; down; wait .3; drag -.44 0 2.4; up; wait .5; to -.40 1.03 -.47 .3; wait .2; down; wait .3; drag -.2 0 .5; drag .2 0 .5; drag -.2 0 .5; drag .2 0 .5; up; wait .5; to -.40 1.03 -.33 .3; wait .3; click; wait 1.6; see; on pot .4; wait .4; click; wait 1.5; to .1 1 -.7 .3; until 3; wait 5; foods; wait 4" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait 16; foods; until 3; wait 5; foods; wait 3" b &
sleep 0.5
play "wait 19; join 127.0.0.1; until 3; wait 4.5; foods; wait 2" c &
wait
grep -hE "SCRIPT ERROR|rpc" -A2 "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import sys
def table(f):
    out = {}
    for l in open(f):
        w = l.split()
        if l.startswith("FOOD"): out[int(w[1])] = ([w[2], w[4], w[6], w[8], w[14], w[16], w[18], w[19]], [float(x) for x in w[10:13]])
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
        if o[i][0][5] == "-1":                                # where it swims in a pot is not told, only that it does
            far = max(far, max(abs(p - q) for p, q in zip(o[i][1], t[0][i][1])))
green = [v[0] for v in t[0].values() if v[0][0] == "spinach" and int(v[0][6]) > 1]
print("%d foods, %d heaps of spinach (%d in the pot, %d chips), %d differences, at most %.3f m apart" % (len(t[0]), len(green), sum(v[5] != "-1" for v in green), sum(int(v[6]) for v in green), bad, far))
sys.exit(0 if bad == 0 and len(green) >= 5 and any(v[5] != "-1" for v in green) else "The tables are different.")
P
r=$?; [ $r -ne 0 ] && grep -hE "^(FOOD|SEE)" "$T"/? | grep -E "spinach|SEE"; rm -r "$T"; exit $r
