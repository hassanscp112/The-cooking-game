#!/bin/bash
# Three cooks and both carts, everything by one hold each.
#   out     two pack up together and harness the horses, one from each side. The guest drives out, the host brings the food cart to the hook, and a third comes late
#           when it is half way there. The guest goes on with it, and they drive.
#   home    they are back with both carts. The guest brings the kitchen home, a third comes late when it is half way there. The host rolls the first cart home,
#           then the roof goes up and the tripod down.
# Everybody has to see the same.
#   tests/travel_train.sh [out|home]            (needs `godot` on the path; about 90 seconds each; nothing else may run)
cd "$(dirname "$0")/.."
bad=0
for PART in ${1:-out home}; do
T=$(mktemp -d)
play() { timeout 200 godot --headless --max-fps 60 res://tests/travel_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
if [ $PART = out ]; then
play "newcart journey; burning roof kitchen; until 2; wait 1.5; hold pack; meet packed 2; wait .8; travel packed; hold down; meet low 2; wait .8; travel low; hold pair; meet ready 2; wait .8; travel ready; meet ready_ 2; deed sit 1; wait 1; meet on 2; wait .5; travel on; meet on_ 2; meet out 2; wait .5; deed hop; wait 1; travel out; hold kitchen 0.4; mark come; meet half 2; wait .8; travel half; until 3; meet late 3; wait 1; travel late; meet told 3; meet hooked 3; wait .8; travel hooked; meet told2 3; deed sit 1; wait 1; meet all 3; wait 2; meet rolls 3; travel rolls; meet told3 3; meet far 3; wait 2; travel stands; meet end 3" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; wait 1.5; meet packed 2; wait .8; travel packed; meet low 2; wait .8; travel low; hold pair; meet ready 2; wait .8; travel ready; meet ready_ 2; deed sit 0; wait 1; meet on 2; wait .5; travel on; meet on_ 2; steer -4.7,8.5 -1.5,12.3; gas 0; meet out 2; wait .5; deed hop; wait 1; travel out; meet half 2; wait .8; travel half; until 3; meet late 3; wait 1; travel late; meet told 3; hold kitchen; meet hooked 3; wait .8; travel hooked; meet told2 3; deed sit 0; wait 1; meet all 3; steer 3,14.9 6,14.6; meet rolls 3; travel rolls; meet told3 3; gas .2; meet far 3; wait 2; travel stands; meet end 3" b &
sleep 0.5
play "after come; join 127.0.0.1; until 3; wait 1; meet late 3; wait 1; travel late; meet told 3; meet hooked 3; wait .8; travel hooked; meet told2 3; deed sit 3; wait 1; meet all 3; wait 2; meet rolls 3; travel rolls; meet told3 3; meet far 3; wait 2; travel stands; meet end 3" c &
else
play "newcart journey; burning roof kitchen; until 2; wait 1.5; place 3.0 3.6 -1 0 2; meet here 2; wait .8; travel here; meet half 2; wait .8; travel half; until 3; meet late 3; wait 1; travel late; meet told 3; meet kitchen 3; wait 1; travel kitchen; meet told2 3; hold home 0.5; wait .8; meet in 3; wait .3; travel rolls; meet told3 3; hold home; meet back 3; wait 8; travel back; meet told4 3; hold up; meet high 3; wait .8; travel high; meet told5 3; meet up 3; wait 1.5; travel up; meet end 3" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; wait 1.5; place 3.0 3.6 -1 0 2; meet here 2; wait .8; travel here; hold kitchen 0.45; mark come; meet half 2; wait .8; travel half; until 3; meet late 3; wait 1; travel late; meet told 3; hold kitchen; meet kitchen 3; wait 1; travel kitchen; meet told2 3; meet in 3; wait .3; travel rolls; meet told3 3; meet back 3; wait 8; travel back; meet told4 3; meet high 3; wait .8; travel high; meet told5 3; hold set_up; meet up 3; wait 1.5; travel up; meet end 3" b &
sleep 0.5
play "after come; join 127.0.0.1; until 3; wait 1; meet late 3; wait 1; travel late; meet told 3; meet kitchen 3; wait 1; travel kitchen; meet told2 3; meet in 3; wait .3; travel rolls; meet told3 3; meet back 3; wait 8; travel back; meet told4 3; meet high 3; wait .8; travel high; meet told5 3; meet up 3; wait 1.5; travel up; meet end 3" c &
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
steps = {"out": {"packed": 2, "low": 2, "ready": 2, "on": 2, "out": 2, "half": 2, "late": 3, "hooked": 3, "rolls": 3, "stands": 3},
    "home": {"here": 2, "half": 2, "late": 3, "kitchen": 3, "rolls": 3, "back": 3, "high": 3, "up": 3}}[part]
most = behind = 0
for at, many in steps.items():
    have = [(n, x[at]) for n, x in zip("abc", t) if at in x]
    if len(have) < many: wrong("missing", at, len(have)); continue
    p = have[0][1]
    for n, q in have[1:]:
        dt = q["clock"] - p["clock"]
        for k in ("gait", "place", "poles", "pot", "hitched", "reins", "shaft", "open", "held", "roof", "home"):
            if p[k] != q[k] and not (at == "rolls" and k in ("gait", "shaft")): wrong(at, n, k, p[k], q[k])
        off = abs(p["s"] + (p["v"] + q["v"]) * 0.5 * dt - q["s"])      # it rolled on between the two pictures
        r = abs(p["rolls"][2] + p["rolls"][3] * dt - q["rolls"][2])
        most = max(most, off, r)
        near = 0.25 + 0.04 * abs(p["v"])               # (a picture and a half of the drive)
        if off > near: wrong(at, n, "cart apart", round(off, 3), p["s"], q["s"])
        if r > 0.25 or p["rolls"][:2] != q["rolls"][:2]: wrong(at, n, "rolling apart", p["rolls"], q["rolls"], round(dt, 2))
        a, b = p["train"], q["train"]
        if bool(a) != bool(b): wrong(at, n, "two carts for one of them only", a, b); continue
        still = p["v"] == 0 and p["rolls"][3] == 0 and (not a or a["v"] == 0 and a["rolls"][3] == 0)
        if a:
            for k in ("pole", "bars", "tied", "reins", "strap", "hung", "hooked", "high", "here", "back"):
                if a[k] != b[k]: wrong(at, n, "train", k, a[k], b[k])
            off = abs(a["u"] + (a["v"] + b["v"]) * 0.5 * dt - b["u"]) if a["hooked"] else abs(a["rolls"][2] + a["rolls"][3] * dt - b["rolls"][2])
            behind = max(behind, off)
            if off > near or a["rolls"][:2] != b["rolls"][:2]: wrong(at, n, "food cart apart", round(off, 3), a, b)
            if still and apart(a["cart"], b["cart"]) > 0.03: wrong(at, n, "food cart elsewhere", a["cart"], b["cart"])
            if still and a["here"] and apart(a["horse"], b["horse"]) > 0.35: wrong(at, n, "second horse elsewhere", a["horse"], b["horse"])
        if still and apart(p["cart"], q["cart"]) > 0.02: wrong(at, n, "cart elsewhere", p["cart"], q["cart"])
        if still and p["hitched"] and apart(p["horse"], q["horse"]) > 0.35: wrong(at, n, "horse elsewhere", p["horse"], q["horse"])
        if len(p["kitten"]) != len(q["kitten"]) or still and apart(p["kitten"], q["kitten"]) > 0.05: wrong(at, n, "kitten elsewhere", p["kitten"], q["kitten"])
        if {k: v[0] for k, v in p["cooks"].items()} != {k: v[0] for k, v in q["cooks"].items()}: wrong(at, n, "seats", p["cooks"], q["cooks"])
        for k in p["things"]:
            if k in q["things"] and sum(p["held"]) == 0 and still and apart(p["things"][k], q["things"][k]) > 0.05: wrong(at, n, "thing apart", k, p["things"][k], q["things"][k])
        if still:
            for k, v in p["cooks"].items():
                if v[0] >= 0 and apart(v[1:], q["cooks"][k][1:]) > 0.05: wrong(at, n, "heads apart", v, q["cooks"][k])
a = t[0]
of = lambda at, k: a.get(at, {}).get("train", {}).get(k)
if part == "out":
    if of("low", "high") != 0: wrong("the roof is not down", a.get("low"))
    if not all(of("ready", k) for k in ("tied", "reins", "strap", "hung")): wrong("the two horses are not in", a.get("ready"))
    if a.get("out", {}).get("s", 0) < 6: wrong("it should have driven out", a.get("out"))
    if not (of("late", "rolls") or [0])[0]: wrong("the third did not come half way", a.get("late"))
    if not of("hooked", "hooked"): wrong("not hooked on", a.get("hooked"))
    if a.get("rolls", {}).get("v", 0) < 1: wrong("it should trot", a.get("rolls"))
    if len(a.get("stands", {}).get("cooks", {})) != 3 or any(v[0] < 0 for v in a["stands"]["cooks"].values()): wrong("somebody fell off", a.get("stands"))
else:
    if not (of("late", "rolls") or [0])[0]: wrong("the third did not come half way", a.get("late"))
    if of("kitchen", "rolls") and of("kitchen", "rolls")[0]: wrong("the kitchen is not home", a.get("kitchen"))
    if not a.get("back", {}).get("home"): wrong("the first cart is not home", a.get("back"))
    if a.get("high", {}).get("train", {"high": 0}).get("high", 1) != 1: wrong("the roof is not up", a.get("high"))
    if a.get("up", {}).get("pot") != "chain" or a["up"].get("open") != 1: wrong("not set up", a.get("up"))
print("%s: %d wrong. The first carts were at most %.2f m apart, the food carts %.2f" % (part, bad, most, behind))
sys.exit(bad > 0)
P
r=$?; [ $r -ne 0 ] && { bad=1; grep -hE "ERROR|gd:[0-9]" "$T"/? | grep -v "RID\|resources still\|PagedAlloc" | tail -n 20; }; [ -n "$KEEP" ] && cp -r "$T" "$KEEP"; rm -r "$T"
done
exit $bad
