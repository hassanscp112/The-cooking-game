#!/bin/bash
# Three cooks and both carts: they pack together, the guest drives out, one pulls the food cart to it and the others push, a third comes in the middle of that.
# They ride, arrive, and set both up. Everybody has to see the same.
#   tests/travel_train.sh            (needs `godot` on the path; about 110 seconds; nothing else may run)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 200 godot --headless --max-fps 60 res://tests/travel_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "newcart journey; burning roof kitchen; until 2; wait 1; take pot; wait .6; lay pot cart; meet folded 2; wait .5; travel folded; wait 1; train sink 0.0; meet low 2; wait .3; travel low; wait 1; train pole; train bar 0; deed coil true; wait .3; deed reins true; train second; meet loose 2; wait .5; meet ready 2; wait .3; travel ready; wait 1; meet waits 2; wait .5; train grab; mark come; train pulled 0.8; train leave; until 3; wait 1.5; meet late 3; wait .8; travel late; meet told 3; train grab; wait .4; meet pull 3; train near; wait .2; travel near; wait .3; train loop; wait .5; meet hooked 3; wait .4; travel hooked; meet told2 3; deed sit 1; wait 1; meet on 3; wait 6; meet rolls 3; travel rolls; meet told3 3; ahead 160; meet far 3; wait 14; meet there 3; travel there; meet off 3; deed hop; wait .5; train sink 1.0; wait .5; meet high 3; wait .4; travel high; wait 1; take wedge; wait .4; lay wedge wheel; wait .4; take pot; wait .5; meet stands 3; lay pot chain; wait 1.5; meet up 3; travel up; meet end 3" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; wait 1.5; deed open 0.6; wait .2; take poles; wait .4; lay poles cart; take wedge; wait .3; lay wedge peg; meet folded 2; wait .5; travel folded; wait 1; train sink 0.0; meet low 2; wait .3; travel low; wait 1; train wedge 1; train bar 1; meet loose 2; train rein; train tie; wait .5; meet ready 2; wait .3; travel ready; wait 1; deed sit 0; wait .5; deed rein 1; wait .5; deed rein 2; train waits; deed rein 0; deed hop; wait .5; meet waits 2; wait .7; train grab behind; until 3; wait 1.5; meet late 3; wait .8; travel late; meet told 3; wait .4; meet pull 3; train near; wait .2; travel near; meet hooked 3; wait .4; travel hooked; meet told2 3; deed sit 0; wait 1; meet on 3; deed rein 1; wait 1; deed rein 2; wait 5; meet rolls 3; travel rolls; meet told3 3; meet far 3; wait 14; meet there 3; travel there; meet off 3; deed hop; wait .5; train sink 1.0; wait .5; meet high 3; wait .4; travel high; wait 1; take poles; wait .5; lay poles stand; wait .2; deed open 0.5; wait .2; deed open 1.0; meet stands 3; wait 1.5; meet up 3; travel up; meet end 3" b &
sleep 0.5
play "after come; join 127.0.0.1; until 3; wait 1.5; meet late 3; wait .8; travel late; meet told 3; train grab side; wait .4; meet pull 3; train near; wait .2; travel near; meet hooked 3; wait .4; travel hooked; meet told2 3; deed sit 3; wait 1; meet on 3; wait 6; meet rolls 3; travel rolls; meet told3 3; meet far 3; wait 14; meet there 3; travel there; meet off 3; deed hop; meet high 3; wait .4; travel high; wait 1; train wedge 0; meet stands 3; wait 1.5; meet up 3; travel up; meet end 3" c &
while [ -n "$(jobs -r)" ]; do sleep 1; grep -q "SCRIPT ERROR" "$T"/? && { sleep 1; pkill -f -- "travel_play.tscn -- $T"; }; done
grep -hE -A3 "SCRIPT ERROR|rpc" "$T"/? | sort | uniq -c | head
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import json, sys
t = [{(d := json.loads(l[7:]))["at"]: d for l in open(f) if l.startswith("TRAVEL {")} for f in sys.argv[1:]]
bad = 0
def wrong(*w):
    global bad
    bad += 1; print("WRONG", *w)
most = behind = 0
for at in ("folded", "low", "ready", "late", "near", "hooked", "rolls", "there", "high", "up"):
    have = [x[at] for x in t if at in x]
    if len(have) < (2 if at in ("folded", "low", "ready") else 3): wrong("missing", at, len(have)); continue
    p = have[0]
    for n, q in zip("bc", have[1:]):
        for k in ("gait", "place", "wedge", "poles", "pot", "hitched", "reins", "shaft", "open", "held", "roof"):
            if p[k] != q[k] and True: wrong(at, n, k, p[k], q[k])
        off = abs(p["s"] + p["v"] * (q["clock"] - p["clock"]) - q["s"])      # it rolled on between the two pictures
        most = max(most, off)
        if off > 0.25: wrong(at, n, "cart apart", round(off, 3), p["s"], q["s"])
        for k in ("out", "pole", "bars", "tied", "reins", "strap", "hung", "hooked", "high", "here"):
            if p["train"][k] != q["train"][k]: wrong(at, n, "train", k, p["train"][k], q["train"][k])
        off = abs(p["train"]["u"] + p["v"] * (q["clock"] - p["clock"]) - q["train"]["u"])
        behind = max(behind, off)
        if off > 0.25: wrong(at, n, "food cart apart", round(off, 3), p["train"], q["train"])
        if p["v"] == 0 and p["train"]["v"] == 0 and sum((x - z) ** 2 for x, z in zip(p["train"]["cart"], q["train"]["cart"])) ** .5 > 0.06: wrong(at, n, "food cart elsewhere", p["train"], q["train"])
        if p["v"] == 0 and sum((x - z) ** 2 for x, z in zip(p["train"]["horse"], q["train"]["horse"])) ** .5 > 0.35: wrong(at, n, "second horse elsewhere", p["train"]["horse"], q["train"]["horse"])
        if {k: v[0] for k, v in p["cooks"].items()} != {k: v[0] for k, v in q["cooks"].items()}: wrong(at, n, "seats", p["cooks"], q["cooks"])
        for k in p["things"]:
            if k in q["things"] and not at.startswith("hold") and p["v"] == 0 and sum((x - z) ** 2 for x, z in zip(p["things"][k], q["things"][k])) ** .5 > 0.05: wrong(at, n, "thing apart", k, p["things"][k], q["things"][k])
        if p["v"] == 0:
            for k, v in p["cooks"].items():
                if v[0] >= 0 and sum((x - z) ** 2 for x, z in zip(v[1:], q["cooks"][k][1:])) ** .5 > 0.05: wrong(at, n, "heads apart", v, q["cooks"][k])
a = t[0]
if a.get("low", {}).get("train", {}).get("high") != 0: wrong("the roof is not down", a.get("low"))
if not all(a.get("ready", {}).get("train", {}).get(k) for k in ("tied", "reins", "strap", "hung")): wrong("the two horses are not in", a.get("ready"))
if not 0.6 < a.get("late", {}).get("train", {}).get("u", 0) < 2.7: wrong("the third did not come half way", a.get("late"))
if sorted(a.get("near", {}).get("train", {}).get("pulls", [])) != [0, 1, 2]: wrong("not all three pull and push", a.get("near"))
if not a.get("hooked", {}).get("train", {}).get("hooked"): wrong("not hooked on", a.get("hooked"))
if a.get("rolls", {}).get("v", 0) < 1.5: wrong("it should trot", a.get("rolls"))
if a.get("there", {}).get("place") != "meadow": wrong("not there", a.get("there"))
if a.get("up", {}).get("pot") != "chain" or a["up"].get("open") != 1 or a["up"]["train"]["high"] != 1 or a["up"]["train"]["out"] != 0: wrong("not set up", a.get("up"))
print("%d wrong. The first carts were at most %.2f m apart, the food carts %.2f; on the meadow: %s" % (bad, most, behind, a.get("there", {}).get("cooks")))
sys.exit(bad > 0)
P
r=$?; [ $r -ne 0 ] && grep -hE "ERROR|gd:[0-9]" "$T"/? | tail -n 20; [ -n "$KEEP" ] && cp -r "$T" "$KEEP"; rm -r "$T"; exit $r
