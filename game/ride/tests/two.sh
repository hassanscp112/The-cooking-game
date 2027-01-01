#!/bin/bash
# One rides away, the other stays at the camp, a third comes late while the horse trots along the road. Everybody has to see the horse, the rider and both baskets
# in the same place. Then a basket comes off and goes back, and another cook rides home.  gone: whoever rides leaves the game.
# food: a friend unloads a full basket into the crates, and both have the same in them
#   ride/tests/two.sh [out|gone|food]            (needs `godot` on the path; about a minute each; nothing else may run)
cd "$(dirname "$0")/../.."
bad=0
for PART in ${1:-out gone food}; do
T=$(mktemp -d)
play() { timeout 110 godot --headless --max-fps 60 res://ride/tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
if [ $PART = out ]; then
play "newcart journey; burning; saddle 9; until 2; wait 1; meet here 2; ride here; meet go 2; wait 2.5; meet walks 2; ride walks; mark come; until 3; meet late 3; ride late; meet told 3; meet stands 3; wait 1; ride stands; meet seen 3; meet down 3; wait 1; ride down; meet off 3; wait 1; ride off; meet hung 3; wait 1; ride hung; meet mine 3; mount; meet other 3; wait .6; ride other; meet back 3; trot -11.2,14.9 -8,13 -7.3,4 -7.5,1.5; dismount; wait 7; meet home 3; wait .5; ride home; meet end 3" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; wait 1; meet here 2; ride here; meet go 2; mount; trot on -7.3,4 -8,13 -11.2,14.9; meet walks 2; ride walks; paces 3 -20,13 -12,14.7; trot on -20,13 -12,14.7 -20,13; trot on -12,14.7; meet late 3; ride late; trot -20,13 -12,14.7; meet told 3; meet stands 3; wait 1; ride stands; meet seen 3; dismount; meet down 3; wait 1; ride down; unhook 1; meet off 3; wait 1; ride off; hook 1; meet hung 3; wait 1; ride hung; meet mine 3; meet other 3; wait .6; ride other; meet back 3; meet home 3; wait .5; ride home; meet end 3" b &
sleep 0.5
play "after come; join 127.0.0.1; until 3; meet late 3; ride late; meet told 3; meet stands 3; wait 1; ride stands; meet seen 3; meet down 3; wait 1; ride down; meet off 3; wait 1; ride off; meet hung 3; wait 1; ride hung; meet mine 3; meet other 3; wait .6; ride other; meet back 3; meet home 3; wait .5; ride home; meet end 3" c &
elif [ $PART = food ]; then
play "newcart journey; burning; saddle 0; empties; until 2; wait 2; meet here 2; dry; wait 1; meet dry 2; stock before; unhook 0; load 0; meet full 2; wait .5; unload; meet half 2; wait 2; load 1; stock half; meet loaded 2; meet done 2; wait 2; stock after; meet end 2" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; wait 2; meet here 2; dry; wait 1; meet dry 2; stock before; unhook 1; load 0; meet full 2; meet half 2; wait 2; load 1; stock half; meet loaded 2; wait .5; unload; meet done 2; wait 2; stock after; meet end 2" b &
else
play "newcart journey; burning; saddle 9; until 2; wait 1; meet here 2; until 1; wait 2; ride gone; mount; wait .5; ride on; trot -7.3,4 -7.5,1.5; dismount; wait 9; ride home; meet end 1" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; wait 1; meet here 2; mount; trot -7.3,4 -8,13" b &
fi
while [ -n "$(jobs -r)" ]; do sleep 1; grep -q "SCRIPT ERROR" "$T"/? && { sleep 1; pkill -f -- "play.tscn -- $T"; }; done
grep -hE -A3 "SCRIPT ERROR|rpc|STUCK" "$T"/? | sort | uniq -c | head
python3 - $PART "$T"/? <<'P'
import json, sys
part = sys.argv[1]
if part == "food":
    t = [{(d := json.loads(l[6:]))["at"]: d for l in open(f) if l.startswith("STOCK {")} for f in sys.argv[2:]]
    bad = 0
    for at in ("before", "half", "after"):
        a, b = (x.get(at) for x in t)
        print("  ", at, a, "" if a == b else "\n       and the friend", "" if a == b else b)
        if not a or not b or a["bags"] != b["bags"] or a["loose"] or b["loose"] or a["way"] or b["way"] or any(abs(a["has"][k] - b["has"][k]) > (3 if k == "oil" else 0) for k in a["has"]): bad += 1; print("WRONG", at)
    for i, (x, y) in enumerate((("before", "half"), ("half", "after"))):
        for k, n in {"tomato": 7, "potato": 2, "onion": 1, "oil": (380, 0)[i]}.items():
            if abs(t[0][y]["has"][k] - t[0][x]["has"][k] - n) > 3: bad += 1; print("WRONG", y, k, t[0][x]["has"][k], t[0][y]["has"][k])
    if t[0]["after"]["bags"] != [[], ["bag_oil"]]: bad += 1; print("WRONG a full cruet takes no more:", t[0]["after"]["bags"])
    print("food: %d wrong" % bad)
    sys.exit(bad > 0)
t = [{(d := json.loads(l[5:]))["at"]: d for l in open(f) if l.startswith("RIDE {")} for f in sys.argv[2:]]
bad = 0
def wrong(*w):
    global bad
    bad += 1; print("WRONG", *w)
apart = lambda a, b: sum((x - z) ** 2 for x, z in zip(a, b)) ** .5
steps = {"out": {"here": 2, "walks": 2, "late": 3, "stands": 3, "down": 3, "off": 3, "hung": 3, "other": 3, "home": 3}, "gone": {"gone": 1, "on": 1, "home": 1}}[part]
most = 0
for at, many in steps.items():
    have = [(n, x[at]) for n, x in zip("abc", t) if at in x]
    if len(have) < many: wrong("missing", at, len(have)); continue
    p = have[0][1]
    print("  ", at, {k: p[k] for k in ("out", "rider", "v", "horse", "home")}, [b[:3] + [len(b[3])] for b in p["bags"]])
    for n, q in have[1:]:
        for k in ("out", "rider", "home", "saddled", "sign"):
            if p[k] != q[k]: wrong(at, n, k, p[k], q[k])
        dt = abs(q["clock"] - p["clock"])
        off = apart(p["horse"], q["horse"])
        room = 0.05 + max(abs(p["v"]), abs(q["v"])) * (dt + 0.25)
        most = max(most, off)
        if off > room: wrong(at, n, "horse apart", round(off, 3), p["horse"], q["horse"], p["v"], q["v"], round(dt, 2))
        if apart(p["cart"], q["cart"]) > 0.01: wrong(at, n, "the cart moved", p["cart"], q["cart"])
        for i in range(2):
            a, b = p["bags"][i], q["bags"][i]
            if a[:4] != b[:4]: wrong(at, n, "basket", a, b)
            if b[0] < 0 and apart(a[4], b[4]) > room + 0.05: wrong(at, n, "basket apart", a[4], b[4])
        for k, v in p["cooks"].items():
            if v[0] != q["cooks"][k][0]: wrong(at, n, "sits", k, v, q["cooks"][k])
            if v[0] and apart(v[1], q["cooks"][k][1]) > room + 0.05: wrong(at, n, "heads apart", v, q["cooks"][k])
a = t[0]
if part == "out":
    if a["walks"]["rider"] != 1 or a["other"]["rider"] != 0: wrong("who rides", a["walks"]["rider"], a["other"]["rider"])
    if a["off"]["bags"][1][0] != 1: wrong("the basket should be on an arm", a["off"]["bags"])
    if not a["hung"]["bags"][1][1]: wrong("the basket should hang again", a["hung"]["bags"])
    if a["home"]["out"] or a["home"]["rider"] >= 0: wrong("it should be home", a["home"])
else:
    if a["gone"]["rider"] != -1: wrong("somebody who has left still rides", a["gone"])
    if a["on"]["rider"] != 0: wrong("the other can't ride it", a["on"])
    if a["home"]["out"]: wrong("not home", a["home"])
print("%s: %d wrong. The horse was at most %.2f m apart" % (part, bad, most))
sys.exit(bad > 0)
P
r=$?; [ $r -ne 0 ] && { bad=1; grep -hE "ERROR|gd:[0-9]" "$T"/? | grep -v ENet | tail -n 20; }; [ -n "$KEEP" ] && cp -r "$T" "$KEEP"; rm -r "$T"
done
exit $bad
