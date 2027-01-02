#!/bin/bash
# Three cooks and the grill. The first has meat on the grate, the second rubs spices on one piece, brushes sauce on two others and turns one over,
# the third comes late. What lies there, how brown it is, its lines, its sauce and its spices have to be alike everywhere.
#   grill/tests/two.sh            (needs `godot` on the path, and the machine for itself; about 50 seconds)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout 110 godot --headless --max-fps 60 --audio-driver Dummy res://grill/tests/two.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
MADE="both 7000 short_ribs -0.10 0.05; both 7001 tomahawk 0.11 0.06; both 7002 lamb_ribs 0.02 -0.12"
play "start; until 2; after in; $MADE; wait .3; hot; mark lies; after done; wait 1.5; say one; until 3; after late; wait 1; say two; mark said; wait 3" a &
sleep 0.5
play "wait 4; join 127.0.0.1; until 2; mark in; $MADE; wait .3; hot; after lies; wait 3; rub 1; dip; brush 0; dip; brush 2; wait 8; turn 1; wait 7; mark done; wait 1.5; say one; until 3; after late; wait 1; say two; after said; wait .5" b &
sleep 0.5
play "after done; wait 3; join 127.0.0.1; until 3; wait 4; mark late; wait 1; say two; after said; wait .5" c &
wait
grep -hE "SCRIPT ERROR|rpc|ERROR: .*number" "$T"/? | sort | uniq -c
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import sys, json
def tables(f):
    return {l.split(" ", 2)[1]: json.loads(l.split(" ", 2)[2]) for l in open(f) if l.startswith("GRILL ")}
t = [tables(f) for f in sys.argv[1:]]
FAR = dict(place=.012, on=0, side=0, done=.08, brown=.12, sides=.14, crust=.08, glaze=.05, dust=.10, bars=.16)
bad = n = 0
for when in ("one", "two"):
    first = t[0].get(when)
    if not first: sys.exit("nothing from the first at " + when)
    for who, o in zip("bc", t[1:]):
        if when == "one" and who == "c": continue
        o = o.get(when)
        if o is None: bad += 1; print("nothing from", who, when); continue
        if set(o) != set(first): bad += 1; print("other things at", who, when, sorted(set(o) ^ set(first)))
        for k in sorted(set(o) & set(first)):
            for what, far in FAR.items():
                x, y = first[k][what], o[k][what]
                n += 1
                d = max([abs(p - q) for p, q in zip(x, y)] + [0]) if len(x) == len(y) else 99
                if d > far: bad += 1; print("different at", who, when, k, what, "\n   ", [round(v, 3) for v in x], "\n   ", [round(v, 3) for v in y])
last = t[0]["two"]
if not (last.get("short_ribs0", {}).get("glaze") and last["tomahawk1"]["dust"][0] > .1 and max(last["lamb_ribs2"]["crust"][1:]) > .05 and last["tomahawk1"]["bars"]):
    bad += 1; print("nobody brushed, strewed or laid it there", last)
print("%d things compared, %d differ" % (n, bad))
sys.exit(1 if bad else 0)
P
r=$?; [ $r -ne 0 ] && tail -n 5 "$T"/? | cut -c1-900; rm -r "$T"; exit $r
