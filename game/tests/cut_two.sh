#!/bin/bash
# Two players on this machine cut at the same time, a third comes later. Then the three tables have to hold the same pieces.
#   tests/cut_two.sh            (needs `godot` on the path; about 25 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 60 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
C="drag 0 .2 .14; drag 0 -.2 .14; drag -.05 0 .1"
play "start; until 2; wait .5; on knife#0 .3; click; wait .8; on carrot#0 .3 0 .02 -.05; wait .3; down; wait .3; $C; $C; $C; $C; up; until 3; wait 7; foods; wait 1.5" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait .5; on carrot#1 .3 0 .03 0; click; wait .8; to -.95 1 -.1 .4; click; wait 1; until 3; wait 5; foods; wait .5" b &
sleep 0.5
play "wait 7; join 127.0.0.1; until 3; wait 1; on onion#0 .3 0 .04 0; click; wait .8; to .1 1 .3 .4; click; wait 4.6; foods" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import sys
def table(f):
    out = {}
    for l in open(f):
        if l.startswith("FOOD"):
            w = l.split()
            out[int(w[1])] = (w[2], int(w[4]), int(w[6]), int(w[8]), [float(x) for x in w[10:13]])
    if not out: sys.exit("no table from " + f + "\n" + open(f).read()[-1500:])
    return out
t = [table(f) for f in sys.argv[1:]]
bad = 0
far = 0.0
for n, o in zip("bc", t[1:]):
    if set(o) != set(t[0]):
        bad += 1; print("other pieces at", n, sorted(set(o) ^ set(t[0])))
    for i in set(o) & set(t[0]):
        if o[i][:4] != t[0][i][:4]:
            bad += 1; print("different", i, t[0][i], o[i])
        far = max(far, max(abs(p - q) for p, q in zip(o[i][4], t[0][i][4])))
cut = sum(1 for i in t[0] if i >= 256)
print("%d foods, %d of them cut pieces, %d differences, at most %.3f m apart" % (len(t[0]), cut, bad, far))
sys.exit(0 if bad == 0 and cut >= 4 and far < 0.03 else "The tables are different.")
P
r=$?; [ $r -ne 0 ] && tail -5 "$T"/?; rm -r "$T"; exit $r
