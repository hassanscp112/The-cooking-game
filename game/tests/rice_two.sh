#!/bin/bash
# Two players cook rice together, with a click for everything. One washes it, pours the water off, puts it into the pot and fills it up, while the other brings the next scoop.
# Then one loosens the cooked rice and the other lifts it onto a plate, both in the same pot. A third one comes right while rice is falling. All of them have to have the same rice in the same things.
#   tests/rice_two.sh            (needs `godot` on the path; about 70 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 110 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "newcart full; hour 15; home; rice wash_bowl 547; pour wash_bowl water 620 15; until 2; wait 1; tgo 0.20 -0.90; on wash_bowl .3 0 .05 0; wait .3; down; wait 2.6; up; wait .6; click; wait 1; tto -0.1 0 -1.5; wait .4; click; wait 1.8; tgo -0.20 -0.90; on wide_pot .4 0 .06 0; wait .4; click; wait 3; see; tto 0.19 0.9 0.22; wait .4; click; wait 1; on water_jar .4; click; wait 1; on wide_pot .4 0 .06 0; wait .2; down; wait 4; up; wait .5; until 3; meet 3 one; wait 4; meals; wait 3" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait 1; tgo -0.60 -0.88; on scoop .3; click; wait 1; on rice_sack .3 0 .2 0; click; wait 1.2; wait 9; on wide_pot .3 0 .06 0; wait .3; see; click; wait 1.4; until 3; meet 3 one; wait 4; meals; wait 3" b &
sleep 0.5
play "wait ${LATE:-13}; join 127.0.0.1; until 3; meet 3 one; wait 4; meals; wait 3" c &
wait
for n in a b c; do mv "$T/$n" "$T/${n}1"; done
play "newcart full; hour 15; home; rice wide_pot 547 810 1 0.19 0.35 0.3; hearth; until 2; wait 1; tgo -1.20 -0.85; own turner; wait .6; on wide_pot .3 0 .06 0; wait .3; click; wait 2; see; until 3; meet 3 two; wait 4; meals; wait 3" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait 5; tgo -1.66 -0.72; own pan_turner; wait .6; on wide_pot .3 0 .06 0; wait .3; see; click; wait 1.4; own plate#3 other; wait .8; on wide_pot .3 0 .06 0; wait .4; see; click; wait 2.0; click; wait 1.4; click; wait 2; see; until 3; meet 3 two; wait 4; meals; wait 3" b &
sleep 0.5
play "wait 17; join 127.0.0.1; until 3; meet 3 two; wait 4; meals; wait 3" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T"/?; grep -hE "SCRIPT ERROR|rpc" "$T"/?1; grep -H "^SEE" "$T"/? "$T"/?1 | cut -c1-260
python3 - "$T" <<'P'
import sys
T = sys.argv[1]
bad = 0
def read(f):
    out = {}
    for l in open(f):
        w = l.split()
        if l.startswith("LOT "): out[w[1]] = [float(x) for x in w[2:]]
    if not out: sys.exit("nothing from " + f + "\n" + open(f).read()[-1500:])
    return out
for r in "1", "":
    t = {n: read(f"{T}/{n}{r}") for n in "abc"}
    for n in "bc":
        for k in set(t["a"]) | set(t[n]):
            a, o = t["a"].get(k), t[n].get(k)
            if a is None or o is None:
                if max((a or o)[0], 0) > 15: bad += 1; print("only one has", k, a, n, o)
            elif any(abs(x - y) > max(.05 * max(abs(x), abs(y)), m) for x, y, m in zip(a, o, (30, 20, 30, .1))): bad += 1; print("other rice at", n, k, a, o)
    big = {k: v for k, v in t["a"].items() if int(k) >= 38000}
    print("run", r or "2", big)
sys.exit(1 if bad else 0)
P
r=$?; [ $r -ne 0 ] && grep -v "^ERROR\|^WARN\|^   at\|  ms (scripts" "$T"/? | cut -c1-200 | tail -30; rm -r "$T"; exit $r
