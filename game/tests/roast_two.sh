#!/bin/bash
# Three players and one leg. The first hangs it up and spins it, the second swings the pole and brushes honey on it, the third comes while it still
# turns, and then the first carves. All three have to see the same leg, the same slices, as done, as brown, as sweet.
#   tests/roast_two.sh            (needs `godot` on the path; about 60 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=${KEEP:-$(mktemp -d)}; mkdir -p "$T"
play() { timeout 100 godot --headless --max-fps 60 res://tests/roast_try.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; wait 2; rgo -0.95 -1.44; peg .3; wait .3; click; wait 1.2; hung .3 -.2; wait .4; click; wait 1.3; flick 7; haste 6; wait 7; until 3; wait 4; same first; haste 0.001; raw_off; wait 2; go -0.75 -1.1; on knife .3; click; wait 1; rgo -0.95 -1.44; hung .3; wait .5; click; wait 2.4; click; wait 2.4; click; wait 5; same last; wait 3" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; haste 6; rgo -1.50 -1.56; wait 8; pole .3 .3; wait .4; down; wait .5; drag 0.08 0 .6; up; wait .4; on brush .3; wait .3; click; wait 1; brushed honey; rgo -1.15 -1.36; hung .3; wait .3; down; wait .4; drag 0.02 -0.2 .6; drag 0.02 0.2 .6; up; until 3; wait 4; same first; haste 0.001; wait 17; same last; wait 3" b &
sleep 0.5
play "wait 18; join 127.0.0.1; until 3; haste 6; rgo -1.50 -2.26; wait 4; same first; haste 0.001; wait 17; same last; wait 3" c &
wait
grep -hE "SCRIPT ERROR|rpc" -A2 "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import json, re, sys
t = []
for f in sys.argv[1:]:
    now = {}
    for l in open(f):
        if m := re.search(r"SAME (\w+) (.*)", l): now[m[1]] = json.loads(m[2])
    t.append(now)
bad = []
for when in ("first", "last"):
    a = t[0].get(when)
    if a is None: bad.append("nothing from a, " + when); continue
    for n, o in zip("bc", t[1:]):
        o = o.get(when)
        if o is None: bad.append("nothing from %s, %s" % (n, when)); continue
        for k in ("hung", "leg"):
            if a[k] != o[k]: bad.append("%s, %s: %s is %s, not %s" % (when, n, k, o[k], a[k]))
        for k, e in (("swing", .03), ("sweet", .05), ("ml", 12)):
            if abs(a[k] - o[k]) > e: bad.append("%s, %s: %s is %s, not %s" % (when, n, k, o[k], a[k]))
        if set(a["parts"]) != set(o["parts"]): bad.append("%s, other parts at %s: %s" % (when, n, set(a["parts"]) ^ set(o["parts"])))
        for i in set(a["parts"]) & set(o["parts"]):
            p, q = a["parts"][i], o["parts"][i]
            if abs(p[0] - q[0]) > 2 or max(abs(x - y) for x, y in zip(p[1:3], q[1:3])) > .06 or when == "last" and max(abs(x - y) for x, y in zip(p[3:], q[3:])) > .05: bad.append("%s, %s sees %s as %s, not %s" % (when, n, i, q, p))
last = t[0].get("last") or {"parts": {}, "sweet": 0}
if len(last["parts"]) < 3: bad.append("hardly anything was cut off")
if last["sweet"] < .3: bad.append("no honey on it")
print("a leg and %d slices, the same for all three" % (len(last["parts"]) - 1) if not bad else "\n".join(bad))
sys.exit(1 if bad else 0)
P
r=$?; [ -z "$KEEP" ] && rm -r "$T"; exit $r
