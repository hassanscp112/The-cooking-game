#!/bin/bash
# Three players and the fish. The first stands a carp at the fire and brushes another one on the tray, the second turns the first fish round,
# fills a narrow iron and strews onion, squeezes a lemon and takes some bites, and the third comes late. Everything has to look alike everywhere.
#   tests/seafood_two.sh            (needs `godot` on the path; about 30 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 60 godot --headless --max-fps 60 res://tests/seafood_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
MADE="both 7001 carp_open 0 1.4 0.4; both 7002 carp_open 2.058 0.68 3.926; both 7003 lemon -0.2 1.05 0.3; both 7011 shrimp -0.5 1.05 0.2; both 7012 shrimp -0.6 1.05 0.2; both 7013 shrimp -0.7 1.05 0.2; both 7014 onion -0.3 1.05 0.1"
play "start; until 2; wait 1; $MADE; wait 4; ring 1 7001 0.9 0.3; go 1.56 3.52; on herb_brush#1 .3 0 0 .06; wait .2; click; wait 1; on tamarind_bowl .3 0 .03 0; wait .2; click; wait 1; to 2.02 .66 3.86 .3; wait .2; down; wait .3; drag .3 .1 .8; drag -.3 .1 .8; wait .3; up; wait 6; sea one; until 3; wait 5; sea two; wait 1" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait .5; $MADE; wait 3; tendto 1 .85 -2.0; push 0 7011 7012 7013; onion 7002 12; lemon 7003 7002; bites 7002 8 1.6 .8 3.9; wait 9; sea one; until 3; wait 5; sea two; wait .5" b &
sleep 0.5
play "wait 17.5; join 127.0.0.1; until 3; wait 5; sea two; wait .5" c &
wait
grep -hE "SCRIPT ERROR|rpc|ERROR: .*number" "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import sys, json
def tables(f):
    out = {}
    for l in open(f):
        if l.startswith("SEA "):
            w = l.split(" ", 2); out[w[1]] = json.loads(w[2])
    return out
t = [tables(f) for f in sys.argv[1:]]
bad = 0
for when in ("one", "two"):
    first = t[0].get(when)
    if not first: sys.exit("nothing from the first at " + when)
    for n, o in zip("bc", t[1:]):
        if when == "one" and n == "c": continue
        o = o.get(when)
        if o is None: bad += 1; print("nothing from", n, when); continue
        if set(o) != set(first): bad += 1; print("other things at", n, when, sorted(set(o) ^ set(first)))
        for k in sorted(set(o) & set(first)):
            d = max(abs(x - y) for x, y in zip(o[k], first[k])) if len(o[k]) == len(first[k]) else 99
            if k.startswith("ring"): d = max(abs(o[k][0] - first[k][0]), abs(o[k][1] - first[k][1]), min(abs(o[k][2] - first[k][2]), 6.2832 - abs(o[k][2] - first[k][2])))
            if d > .06: bad += 1; print("different at", n, when, k, "\n   ", first[k], "\n   ", o[k])
last = t[0]["two"]
if not (last.get("fish7002", [1])[0] < .95 and last["fish7002"][4] > 0.01 and last["fish7002"][6] > 0.005): bad += 1; print("nobody brushed or ate", last.get("fish7002"))
if sum(k.startswith("iron") for k in last) != 3: bad += 1; print("not three on the iron", list(last))
print("%d things compared, %d differ" % (len(last), bad))
sys.exit(1 if bad else 0)
P
r=$?; [ $r -ne 0 ] && tail -n 12 "$T"/? | cut -c1-600; rm -r "$T"; exit $r
