#!/bin/bash
# Two cooks pack up and ride: the guest drives by the keys, the host sits at the side. A third comes late, while it rolls. They stop and set the camp up there
# together. Then the cart stands near its home, one rolls it in, and a third comes late while it is on its way.
# Everybody has to see the cart in the same place, the same seats, the same tripod.
#   tests/ride_two.sh [out|home]            (needs `godot` on the path; about 70 seconds each; nothing else may run)
cd "$(dirname "$0")/.."
bad=0
for PART in ${1:-out home}; do
T=$(mktemp -d)
play() { timeout 150 godot --headless --max-fps 60 res://tests/travel_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
if [ $PART = out ]; then
play "newcart journey; burning; until 2; wait 1; take pot; wait .6; meet hold 2; wait .3; travel hold; meet held 2; lay pot cart; wait .3; meet folded 2; wait .5; travel folded; horse; deed hitch true; wait .5; deed coil true; wait .3; deed reins true; meet loose 2; deed sit 1; wait 1; meet on 2; wait .5; travel on; meet go 2; wait 4; meet walks 2; travel walks; mark come; until 3; meet late 3; wait .8; travel late; meet told 3; meet far 3; wait 1.5; travel stands; meet off 3; deed hop; wait .5; take poles; wait .5; meet hold2 3; travel hold2; wait .5; lay poles stand; wait .2; deed open 0.5; wait .2; deed open 1.0; meet set 3; wait 2; meet up 3; travel up; meet end 3" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; wait 1.5; meet hold 2; wait .3; travel hold; deed open 0.6; wait .2; take poles; wait .4; meet held 2; lay poles cart; meet folded 2; wait .5; travel folded; meet loose 2; deed sit 0; wait 1; meet on 2; wait .5; travel on; meet go 2; steer 8.6,3 8.4,7; meet walks 2; travel walks; steer 10.5,17 14.5,24; until 3; meet late 3; wait .8; travel late; meet told 3; steer 21,34 27,41 34,46.5; meet far 3; wait 1.5; travel stands; meet off 3; deed hop; meet hold2 3; travel hold2; meet set 3; take pot; wait .5; lay pot chain; wait 1.5; meet up 3; travel up; meet end 3" b &
sleep 0.5
play "after come; join 127.0.0.1; until 3; wait 1; meet late 3; wait .8; travel late; meet told 3; deed sit 3; meet far 3; wait 1.5; travel stands; meet off 3; deed hop; meet hold2 3; travel hold2; meet set 3; meet up 3; travel up; meet end 3" c &
else
play "newcart journey; burning; place 8.6 3 0.25 0.97; until 2; wait 1; meet here 2; wait .3; travel here; push 0.4; mark come; meet half 2; wait .8; travel half; until 3; meet late 3; wait 1; travel late; meet told 3; wait 1.2; travel rolls; meet in 3; wait 8; meet back 3; wait .5; travel home; meet end 3" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; wait 1.5; meet here 2; wait .3; travel here; meet half 2; wait .8; travel half; until 3; meet late 3; wait 1; travel late; meet told 3; push 1; meet in 3; wait 8; meet back 3; wait .5; travel home; meet end 3" b &
sleep 0.5
play "after come; join 127.0.0.1; until 3; wait 1; meet late 3; wait 1; travel late; meet told 3; wait 1.2; travel rolls; meet in 3; wait 8; meet back 3; wait .5; travel home; meet end 3" c &
fi
while [ -n "$(jobs -r)" ]; do sleep 1; grep -q "SCRIPT ERROR" "$T"/? && { sleep 1; pkill -f -- "travel_play.tscn -- $T"; }; done
grep -hE -A3 "SCRIPT ERROR|rpc|STUCK" "$T"/? | sort | uniq -c | head
python3 - $PART "$T/a" "$T/b" "$T/c" <<'P'
import json, sys
part = sys.argv[1]
t = [{(d := json.loads(l[7:]))["at"]: d for l in open(f) if l.startswith("TRAVEL {")} for f in sys.argv[2:]]
bad = 0
def wrong(*w):
    global bad
    bad += 1; print("WRONG", *w)
apart = lambda a, b: sum((x - z) ** 2 for x, z in zip(a, b)) ** .5
steps = {"out": {"hold": 2, "folded": 2, "on": 2, "walks": 2, "late": 3, "stands": 3, "hold2": 3, "up": 3}, "home": {"here": 2, "half": 2, "late": 3, "rolls": 2, "home": 3}}[part]
most = 0
for at, many in steps.items():
    have = [(n, x[at]) for n, x in zip("abc", t) if at in x]
    if len(have) < many: wrong("missing", at, len(have)); continue
    p = have[0][1]
    for n, q in have[1:]:
        for k in ("gait", "place", "poles", "pot", "hitched", "reins", "shaft", "open", "held", "roof", "camp", "home"):
            if p[k] != q[k] and (at, k) not in (("hold", "open"), ("on", "gait"), ("walks", "gait"), ("late", "gait")): wrong(at, n, k, p[k], q[k])
        dt = q["clock"] - p["clock"]
        off = abs(p["s"] + p["v"] * dt - q["s"])      # it rolled on between the two pictures
        r = abs(p["rolls"][2] + p["rolls"][3] * dt - q["rolls"][2])
        most = max(most, off, r)
        if off > 0.25: wrong(at, n, "cart apart", round(off, 3), p["s"], q["s"])
        if r > 0.25 or p["rolls"][:2] != q["rolls"][:2]: wrong(at, n, "rolling apart", p["rolls"], q["rolls"], round(dt, 2))
        still = p["v"] == 0 and p["rolls"][3] == 0
        if still and apart(p["cart"], q["cart"]) > 0.02: wrong(at, n, "cart elsewhere", p["cart"], q["cart"])
        if {k: v[0] for k, v in p["cooks"].items()} != {k: v[0] for k, v in q["cooks"].items()}: wrong(at, n, "seats", p["cooks"], q["cooks"])
        for k in p["things"]:
            if k in q["things"] and not at.startswith("hold") and still and apart(p["things"][k], q["things"][k]) > 0.05: wrong(at, n, "thing apart", k, p["things"][k], q["things"][k])
        if still:
            for k, v in p["cooks"].items():
                if v[0] >= 0 and apart(v[1:], q["cooks"][k][1:]) > 0.05: wrong(at, n, "heads apart", v, q["cooks"][k])
a = t[0]
if part == "out":
    if a.get("walks", {}).get("s", 0) < 8: wrong("it should have driven", a.get("walks"))
    if a.get("up", {}).get("pot") != "chain" or a["up"].get("open") != 1: wrong("not set up", a.get("up"))
    if a.get("up", {}).get("home"): wrong("that is at home")
    if a.get("hold2", {}).get("held") != [2, 0]: wrong("the poles in two hands", a.get("hold2"))
else:
    if not a.get("home", {}).get("home"): wrong("not home", a.get("home"))
    if not 0.3 < a.get("half", {}).get("rolls", [0, 0, 0])[2] / 10 < 0.6: wrong("not half way", a.get("half"))
print("%s: %d wrong. The carts were at most %.2f m apart" % (part, bad, most))
sys.exit(bad > 0)
P
r=$?; [ $r -ne 0 ] && { bad=1; grep -hE "ERROR|gd:[0-9]" "$T"/? | tail -n 20; }; [ -n "$KEEP" ] && cp -r "$T" "$KEEP"; rm -r "$T"
done
exit $bad
