#!/bin/bash
# One player halves a pomegranate and knocks both halves empty, the friend sees it, and a third player comes when it is done.
# Then the three tables have to be the same.
#   tests/knock_two.sh            (needs `godot` on the path; about 30 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 70 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
clear="gone carrot#0; gone carrot#0; gone onion#0; gone onion#0; gone mushroom#0; gone mushroom#0; gone mushroom#0; gone meat#0"
play "start; $clear; give pomegranate -.40 -.47 70; until 2; wait 2; to -.668 1.06 -.6 .3; click; wait .9; to -.40 1.06 -.47 .3; wait .5; click; wait 1.4; to -.46 1.04 -.44 .3; wait .3; click; wait 2; to -.33 1.05 -.49 .3; wait .3; click; wait 2; to -.1 1 -.7 .3; until 3; wait 4; foods; wait 3" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait 13; foods; until 3; wait 5; foods; wait 3" b &
sleep 0.5
play "wait 17; join 127.0.0.1; until 3; wait 4.5; foods; wait 2" c &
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
        far = max(far, max(abs(p - q) for p, q in zip(o[i][1], t[0][i][1])))
heaps = sum(1 for i, v in t[0].items() if v[0][0] == "pomegranate" and int(v[0][6]) > 20)
rinds = sum(1 for i, v in t[0].items() if v[0][0] == "pomegranate_rind")
print("%d foods, %d heaps of seeds, %d rinds, %d differences, at most %.3f m apart" % (len(t[0]), heaps, rinds, bad, far))
sys.exit(0 if bad == 0 and heaps == 2 and rinds == 2 and far < 0.03 else "The tables are different.")
P
r=$?; [ $r -ne 0 ] && grep -hE "^(FOOD|SEE)" "$T"/? | grep pomegranate; rm -r "$T"; exit $r
