#!/bin/bash
# Three players at one pizza. One pours and spreads the sauce, the other strews cheese on it, bakes it and turns it, the first cuts it, the other
# takes a slice, and a third comes when it lies there in pieces. Then all three have to see the same pizza.
#   tests/pizza_two.sh            (needs `godot` on the path; about 60 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-whole}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=${KEEP:-$(mktemp -d)}
play() { timeout 110 godot --headless --max-fps 60 res://tests/pizza_try.tscn -- "$T" "$1" 2>&1 | while IFS= read -r l; do echo "$(( ($(date +%s%N) - T0) / 1000000 )) $l"; done > "$T/$2"; }
T0=$(date +%s%N)
play "start; known; oven 1 0.9; bake 2; ladle; wait .3; near ladle 4.82 0.05 1.5; near knife 4.54 0.24 1.57; until 2; wait 1; flat .155 4.87 0.65; go 4.27 0.65; wait .3; now sauce;
on ladle .3 0 .25 .237; click; wait .6; on sauce_crock; wait .3; down; wait 1.2; up; wait .4; to 4.87 .9 0.65; wait .2; down; wait 1.8; spiral 5 3.4 .01 .11; up; wait .4; to 4.82 .9 -0.05; click; wait 1; now sauced; tell;
near ladle 1 .1 0; go 4.12 0; wait ${WA:-33}; now cuts; go 4.12 0.58; wait .3; on knife .3; see; click; wait .6; now knife; to 4.82 .9 0.48 .5; wait .4; down; drag 0 .8 1.1; up; wait .3; to 4.87 .9 0.6 .5; wait .3; down; drag 0 .8 1; up; wait .3;
to 4.87 .9 0.38 .5; wait .3; down; drag 0 .8 1; up; wait .4; now cut; to 4.52 1.2 -0.5; until 3; wait 8; slices; wait 3" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; known; oven 1 0.9; bake 2; wait 15; brew ladle; brew sauce_crock; go 4.27 0.65; now cheese; tub; click; wait .6; to 4.87 .9 0.65 .4; wait .1; down; wait .2; spiral 2 2.5 0 .1; up; wait .3; tell; to 4.67 .9 0.88 .3; click; wait .8; see;
go 3.97 1.5; on peel .3 0 0 -.85; click; wait .7; on dough .4; wait .2; click; wait 1.4; go 3.8 4.01; ospot .05 0 .1; wait .3; click; wait 1.7; now baking; wait 5; ospot .12 0 .1; wait .3; down; drag .5 0 .8; up; wait 5; ospot 0 0 .1; wait .3; click; wait 1.5; now baked;
go 3.97 1.5; to 4.82 .95 0.6; wait .3; click; wait 1.4; tell; now laid; go 3.8 4.01; to 4.52 1.45 3.57 .4; see; click; wait 1.2; go 4.02 1; now empty; wait 11; to 4.84 .9 0.5 .4; see; click; wait 1.4; now slice; until 3; wait 8; slices; wait 3" b &
sleep 0.5
play "wait ${WC:-64}; join 127.0.0.1; until 3; now there; wait 8; slices; wait 1" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import re, sys
def table(f):
    out = {}
    for l in open(f):
        m = re.search(r"MARK slice (\d+) at \((\S+), (\S+), (\S+)\), (\d+) g, things (\d+), up \S+, eats (.*)", l)
        if m: out[int(m[1])] = ([float(x) for x in m.group(2, 3, 4)], int(m[5]), int(m[6]), {k: (float(g), float(d), float(b)) for k, g, d, b in re.findall(r'"(\w+) ([\d.]+)g d([\d.]+) b([\d.]+)', m[7])})
    if not out: sys.exit("no slices at " + f + "\n" + open(f).read()[-1500:])
    return out
t = [table(f) for f in sys.argv[1:]]
bad = [] if len(t[0]) == 6 else ["%d slices, not 6" % len(t[0])]
if not any(p[1] > 0.93 for p, *_ in t[0].values()): bad.append("nobody has a slice in the hand")
if not all("melting_cheese" in s[3] and s[3]["dough"][1] > 0.5 for s in t[0].values()): bad.append("a slice without cheese, or raw")
for n, o in zip("bc", t[1:]):
    if set(o) != set(t[0]): bad.append("other slices at %s: %s" % (n, sorted(set(o) ^ set(t[0]))))
    for i in set(o) & set(t[0]):
        a, b = t[0][i], o[i]
        if max(abs(p - q) for p, q in zip(a[0], b[0])) > 0.03: bad.append("%s sees %d at %s, not %s" % (n, i, b[0], a[0]))
        if abs(a[1] - b[1]) > 3 or a[2] != b[2] or set(a[3]) != set(b[3]): bad.append("%s has another %d: %s, not %s" % (n, i, b[1:], a[1:]))
        elif any(abs(p - q) > e for k in a[3] for p, q, e in zip(a[3][k], b[3][k], (1.5, 0.06, 0.06))): bad.append("%s: %d is done otherwise: %s, not %s" % (n, i, b[3], a[3]))
print("%d slices of %s g, the same for all three" % (len(t[0]), sorted(s[1] for s in t[0].values())) if not bad else "\n".join(bad))
sys.exit(1 if bad else 0)
P
r=$?; [ -n "$KEEP" ] && grep -E "MARK|SEE" "$T"/? | cut -c1-200 | sed "s|$T/||"; [ -z "$KEEP" ] && rm -r "$T"; exit $r
