#!/bin/bash
# Two cooks pack up and ride: the guest drives, the host sits beside. A third comes late, while it rolls. Then they arrive and unpack together.
# Everybody has to see the cart in the same place, the same seats and the same tripod.
#   tests/travel_two.sh            (needs `godot` on the path; about 70 seconds; nothing else may run)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 120 godot --headless --max-fps 60 res://tests/travel_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "newcart journey; burning roof; until 2; wait 1; take pot; wait .6; meet hold 2; wait .3; travel hold; meet held 2; lay pot cart; wait .3; meet folded 2; wait .5; travel folded; horse; meet horse 2; deed hitch true; wait .5; deed coil true; wait .3; deed reins true; meet loose 2; deed sit 1; wait 1; meet on 2; wait .5; travel on; meet go 2; wait 5.5; meet walks 2; travel walks; mark come; until 3; meet late 3; wait .8; travel late; meet told 3; ahead 160; meet far 3; wait 12; meet there 3; travel there; meet off 3; deed hop; wait .5; take wedge; wait .4; lay wedge wheel; wait .4; take poles; wait .5; meet hold2 3; travel hold2; wait .5; lay poles stand; wait .2; deed open 0.5; wait .2; deed open 1.0; meet stands 3; wait 2; meet up 3; travel up; meet end 3" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; wait 1.5; meet hold 2; wait .3; travel hold; deed open 0.6; wait .2; take poles; wait .4; meet held 2; lay poles cart; take wedge; wait .3; lay wedge peg; meet folded 2; wait .5; travel folded; horse; meet horse 2; meet loose 2; deed sit 0; wait 1; meet on 2; wait .5; travel on; deed rein 1; meet go 2; wait 1.5; deed rein 2; wait 4; meet walks 2; travel walks; until 3; meet late 3; wait .8; travel late; meet told 3; meet far 3; wait 12; meet there 3; travel there; meet off 3; deed hop; meet hold2 3; travel hold2; meet stands 3; take pot; wait .5; lay pot chain; wait 1.5; meet up 3; travel up; meet end 3" b &
sleep 0.5
play "after come; join 127.0.0.1; until 3; wait 1; meet late 3; wait .8; travel late; meet told 3; deed sit 3; meet far 3; wait 12; meet there 3; travel there; meet off 3; deed hop; meet hold2 3; travel hold2; meet stands 3; meet up 3; travel up; meet end 3" c &
while [ -n "$(jobs -r)" ]; do sleep 1; grep -q "SCRIPT ERROR" "$T"/? && { sleep 1; pkill -f -- "travel_play.tscn -- $T"; }; done
grep -hE -A3 "SCRIPT ERROR|rpc" "$T"/? | sort | uniq -c | head
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import json, sys
t = [{(d := json.loads(l[7:]))["at"]: d for l in open(f) if l.startswith("TRAVEL {")} for f in sys.argv[1:]]
bad = 0
def wrong(*w):
    global bad
    bad += 1; print("WRONG", *w)
most = 0
for at in ("hold", "folded", "on", "walks", "late", "there", "hold2", "up"):
    have = [x[at] for x in t if at in x]
    if len(have) < (3 if at in ("late", "there", "hold2", "up") else 2): wrong("missing", at, len(have)); continue
    p = have[0]
    for n, q in zip("bc", have[1:]):
        for k in ("gait", "place", "wedge", "poles", "pot", "hitched", "reins", "shaft", "open", "held", "roof"):
            if p[k] != q[k] and (at, k) not in (("hold", "open"), ("on", "gait")): wrong(at, n, k, p[k], q[k])
        off = abs(p["s"] + p["v"] * (q["clock"] - p["clock"]) - q["s"])      # it rolled on between the two pictures
        most = max(most, off)
        if off > 0.25: wrong(at, n, "cart apart", round(off, 3), p["s"], q["s"])
        if {k: v[0] for k, v in p["cooks"].items()} != {k: v[0] for k, v in q["cooks"].items()}: wrong(at, n, "seats", p["cooks"], q["cooks"])
        for k in p["things"]:
            if k in q["things"] and not at.startswith("hold") and p["v"] == 0 and sum((x - z) ** 2 for x, z in zip(p["things"][k], q["things"][k])) ** .5 > 0.05: wrong(at, n, "thing apart", k, p["things"][k], q["things"][k])
        if p["v"] == 0:
            for k, v in p["cooks"].items():
                if v[0] >= 0 and sum((x - z) ** 2 for x, z in zip(v[1:], q["cooks"][k][1:])) ** .5 > 0.05: wrong(at, n, "heads apart", v, q["cooks"][k])
a = t[0]
if a.get("walks", {}).get("v", 0) < 2: wrong("it should trot", a.get("walks"))
if a.get("there", {}).get("place") != "meadow": wrong("not there", a.get("there"))
if a.get("up", {}).get("pot") != "chain" or a["up"].get("open") != 1: wrong("not unpacked", a.get("up"))
if a.get("hold", {}).get("held") != [0, 2, 0]: wrong("the pot in two hands", a.get("hold"))
if a.get("hold2", {}).get("held") != [2, 0, 0]: wrong("the poles in two hands", a.get("hold2"))
print("%d wrong. The carts were at most %.2f m apart; on the meadow: %s" % (bad, most, a.get("there", {}).get("cooks")))
sys.exit(bad > 0)
P
r=$?; [ $r -ne 0 ] && grep -hE "ERROR|gd:[0-9]" "$T"/? | tail -n 20; [ -n "$KEEP" ] && cp -r "$T" "$KEEP"; rm -r "$T"; exit $r
