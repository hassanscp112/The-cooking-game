#!/bin/bash
# Two players at one pan. One lets food fall in, the other tosses it twice, then a third player comes. Then the first carries the pan
# off and tips it out onto the board. All tables have to have the same food in the pan, lying alike, and afterwards the same on the board.
#   tests/pan_two.sh            (needs `godot` on the path; about 30 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 60 godot --headless --max-fps 60 res://tests/pan_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; wait .5; go .34 -1.05; whole; wait 9.5; until 3; wait 4; lies; wait 1; over .4; click; wait .8; go -.05 -1.05; wait .5; to -.40 1.03 -.47 .6; see; down; wait .2; drag 0 .55 1; see; wait 1.8; up; wait 1.7; print second; lies; wait 1" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait .3; go .5 -1.05; wait 3; over .5; flick 0.22 0.12; wait 2; flick 0.28 0.12; wait 2.2; until 3; wait 4.6; lies; wait 8; print second; lies; wait .5" b &
sleep 0.5
play "wait 11; join 127.0.0.1; until 3; wait 3.6; lies; wait 8; print second; lies; wait .5" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T"/?; grep -h "^SEE" "$T"/a
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import sys
def tables(f):
    one, two = [{}, {}], 0
    for l in open(f):
        w = l.split()
        if " second " in l and l.startswith("T"): two = 1
        if l.startswith("BIT"): one[two][int(w[1])] = (w[2], int(w[4]), [float(x) for x in w[6:9]])
        if l.startswith("AT") and two: one[1][int(w[1])] = (w[2], int(w[7]), [float(x) for x in w[3:6]])
    if not one[0] or not one[1]: sys.exit("no table from " + f + "\n" + open(f).read()[-1500:])
    return one
t = [tables(f) for f in sys.argv[1:]]
bad = 0
for k, name in ((0, "in the pan"), (1, "afterwards")):
    far = 0.
    for n, o in zip("bc", t[1:]):
        if set(o[k]) != set(t[0][k]): bad += 1; print("other pieces at", n, name, sorted(set(o[k]) ^ set(t[0][k])))
        for i in set(o[k]) & set(t[0][k]):
            d = max(abs(p - q) for p, q in zip(o[k][i][2], t[0][k][i][2]))
            far = max(far, d)
            if d > .012: bad += 1; print("elsewhere", n, name, i, t[0][k][i], o[k][i])
        if k == 0:
            for i in set(o[0]) & set(t[0][0]):
                if o[0][i][1] != t[0][0][i][1]: bad += 1; print("another side down", n, i, t[0][0][i], o[0][i])
    print("%s: %d pieces, at most %.4f m apart" % (name, len(t[0][k]), far))
left = sum(1 for i in t[0][0] if t[0][1][i][1] == 42)
print("%d of them still in the pan" % left)
sys.exit(1 if bad or left or len(t[0][0]) < 5 else 0)
P
r=$?; [ $r -ne 0 ] && tail -n 25 "$T"/?; rm -r "$T"; exit $r
