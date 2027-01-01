#!/bin/bash
# Two cooks pack up while travelers wait and come along the road; a third joins while those walk away. Everybody has to see the same ones go, and none stays.
#   tests/ride_folk.sh            (needs `godot` on the path; about 80 seconds; nothing else may run)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 150 godot --headless --max-fps 60 res://tests/travel_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "newcart journey; burning; guest wanderer; wait 8; guest lantern; until 2; wait 26; guest door; wait 6; meet before 2; wait .3; folk before; mark come; hold pack; meet folded 2; wait 1.5; folk go; travel folded; until 3; meet late 3; wait 1; folk late; wait 24; meet gone 3; wait .5; folk gone; travel gone; meet end 3" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; meet before 2; wait .3; folk before; meet folded 2; wait 1.5; folk go; travel folded; until 3; meet late 3; wait 1; folk late; meet gone 3; wait .5; folk gone; travel gone; meet end 3" b &
sleep 0.5
play "after come; join 127.0.0.1; until 3; meet late 3; wait 1; folk late; meet gone 3; wait .5; folk gone; travel gone; meet end 3" c &
while [ -n "$(jobs -r)" ]; do sleep 1; grep -q "SCRIPT ERROR" "$T"/? && { sleep 1; pkill -f -- "travel_play.tscn -- $T"; }; done
grep -hE -A3 "SCRIPT ERROR|rpc|STUCK" "$T"/? | sort | uniq -c | head
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import json, sys
t = [{(d := json.loads(l[5:]))["at"]: d for l in open(f) if l.startswith("FOLK {")} for f in sys.argv[1:]]
bad = 0
def wrong(*w):
    global bad
    bad += 1; print("WRONG", *w)
for at, many in {"before": 2, "go": 2, "late": 3, "gone": 3}.items():
    have = [(n, x[at]) for n, x in zip("abc", t) if at in x]
    if len(have) < many: wrong("missing", at, len(have)); continue
    p = have[0][1]; print(at, p)
    for n, q in have[1:]:
        near = lambda x: {w for w, v in x["who"].items() if v[2] > -38}        # beyond that each of them goes out of sight when it is there
        if near(p) - set(q["who"]) or near(q) - set(p["who"]): wrong(at, n, "others are there", p["who"], q["who"]); continue
        for w, v in p["who"].items():
            if w not in q["who"]: continue
            u = q["who"][w]
            if v[0] != u[0] or (v[1] == "off") != (u[1] == "off") or v[4] != u[4]: wrong(at, n, w, v, u)
            # (who comes late sees only its back, somewhere on its way)
            if ((v[2] - u[2]) ** 2 + (v[3] - u[3]) ** 2) ** .5 > (8 if n == "c" else 2.5): wrong(at, n, w, "stands elsewhere", v, u)
a = t[0]
if len(a.get("before", {}).get("who", {})) < 3: wrong("three should be there", a.get("before"))
if any(v[1] != "off" or v[4] for v in a.get("go", {}).get("who", {}).values()): wrong("they should all go, and take their slips", a.get("go"))
if any(v[2] > -30 for v in a.get("gone", {}).get("who", {"": [0, 0, 0]}).values()): wrong("somebody is still there", a.get("gone"))
print("folk: %d wrong" % bad)
sys.exit(bad > 0)
P
r=$?; [ $r -ne 0 ] && grep -hE "ERROR|gd:[0-9]" "$T"/? | tail -n 20; [ -n "$KEEP" ] && cp -r "$T" "$KEEP"; rm -r "$T"
exit $r
