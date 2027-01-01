#!/bin/bash
# Two players on this machine cut at the same time. One chops the slices smaller, sweeps them up and tips them into the pot, the other gathers a
# handful and stands there with it when a third player comes. Each of them also turns a food into another one. Then the three tables have to hold the same pieces in the same places.
#   tests/cut_two.sh            (needs `godot` on the path; about 45 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 90 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; opens carrot#1 meat; opens carrot#2 meat; until 2; wait 1.5; becomes carrot#2; wait .1; on knife#0 .3; click; wait .8; on carrot#0 .3 0 .02 -.09; wait .4; down; wait .3; drag -.62 0 2.4; drag .2 0 .5; drag -.2 0 .5; drag .2 0 .5; drag -.2 0 .5; drag .2 0 .5; drag -.2 0 .5; up; wait .8; to -.30 1.034 -.46 .3; wait .5; click; wait 1.6; on pot .4; wait .4; click; wait 1; on onion#1 .3 0 .03 0; wait .3; down; wait .3; drag .12 0 1.2; up; wait .4; to .1 1 -.6 .4; until 3; meet end 3; wait 3; foods; wait 4" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; opens carrot#1 meat; opens carrot#2 meat; wait 2.5; becomes carrot#1; go -.6 1.05; wait 16; on onion#6 .3; wait .3; see; click; wait 1.2; see; until 3; meet end 3; wait 3; foods; wait 3" b &
sleep 0.5
play "wait 19; join 127.0.0.1; until 3; wait 1; on mushroom#0 .3 0 .05 0; click; wait .8; to .1 1 .3 .4; click; wait 2.4; meet end 3; wait 3; foods; wait 2" c &
wait
grep -h SEE "$T"/b
grep -hE "SCRIPT ERROR|rpc" "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import sys
def table(f):
    out = {}
    for l in open(f):
        if l.startswith("FOOD"):
            w = l.split()
            out[int(w[1])] = (w[2], int(w[4]), int(w[6]), int(w[8]), int(w[14]), int(w[16]), int(w[18]), int(w[19]), [float(x) for x in w[10:13]])
    if not out: sys.exit("no table from " + f + "\n" + open(f).read()[-1500:])
    return out
t = [table(f) for f in sys.argv[1:]]
bad = 0
far = 0.0
for n, o in zip("bc", t[1:]):
    if set(o) != set(t[0]):
        bad += 1; print("other pieces at", n, sorted(set(o) ^ set(t[0])))
    for i in set(o) & set(t[0]):
        if o[i][:8] != t[0][i][:8]:
            bad += 1; print("different at", n, i, t[0][i], o[i])
        if o[i][5] < 0:                                   # where it swims in a pot is not told, only that it does
            d = max(abs(p - q) for p, q in zip(o[i][8], t[0][i][8]))
            far = max(far, d)
            if d >= 0.03: print("lies somewhere else at", n, i, t[0][i], o[i])
if sum(v[0] == "meat" for v in t[0].values()) != 4:
    bad += 1; print("two of the carrots should have become meat: that makes four")
cut = sum(1 for i in t[0] if 7000 <= i < 40000)
pot = sum(1 for v in t[0].values() if v[5] >= 0)
chips = sum(v[6] for v in t[0].values() if v[6] > 1)
held = sum(1 for v in t[0].values() if v[4] >= 0)
print("%d foods, %d of them cut pieces, %d in the pot, %d in a hand's pile, chopped into %d chips, %d differences, at most %.3f m apart" % (len(t[0]), cut, pot, held, chips, bad, far))
sys.exit(0 if bad == 0 and cut >= 4 and pot >= 3 and held >= 2 and chips > 12 and far < 0.03 else "The tables are different.")
P
r=$?; [ $r -ne 0 ] && tail -n 5 "$T"/?; rm -r "$T"; exit $r
