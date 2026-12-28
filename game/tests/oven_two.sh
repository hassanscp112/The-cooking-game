#!/bin/bash
# Three players and one oven. The first puts a pot of water in, throws wood on the fire and rakes embers out; the second shuts the door and opens it again
# with full hands; the third comes while the door is shut. All three have to see the same fire, heat, ash, door and pot.
#   tests/oven_two.sh            (needs `godot` on the path; about 60 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=${KEEP:-$(mktemp -d)}; mkdir -p "$T"
play() { timeout 110 godot --headless --max-fps 60 res://tests/oven_try.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; wait 2; ogo 0 1.5; pour pot water 700 60; wait .5; gets pot; ospot .12 .05 .3 .3; both; click; wait 1.8; go 4.74 -12.50; stackwood 1; click; wait 1.6; ogo 0 1.4; ospot 0 .08 .35 .4; both; click; wait 1.6; gets rake; ospot 0 .05 .3 .3; both; click; wait 1.6; same one; meet one 2; ogo -.6 2.0; meet shut 2; until 3; wait 5; same two; meet two 3; meet open 2; wait 1.5; same three; meet three 3; wait 5; same four; meet last 3; wait 1" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; ogo .7 1.9; meet one 2; same one; gets oven_door; ogo .1 1.5; ospot 0 .08 .4 .3; both; click; wait 1.4; both; meet shut 2; until 3; wait 5; same two; meet two 3; gets wide_pot; ospot 0 .12 .55 .3; both; click; wait 1.4; both; meet open 2; wait 1.5; same three; meet three 3; wait 5; same four; meet last 3; wait 1" b &
sleep 0.5
play "wait 27; join 127.0.0.1; until 3; ogo -.2 2.4; wait 5; same two; meet two 3; meet three 3; wait 5; same four; meet last 3; wait 1" c &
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
near = dict(hot=.02, flame=.06, embers=.03, wood=0, ash=.03, glow=.06, steam=.12)
for when in ("one", "two", "three", "four"):
    a = t[0].get(when)
    if a is None: bad.append("nothing from a, " + when); continue
    for n, o in zip("bc", t[1:]):
        o = o.get(when)
        if o is None:
            if not (n == "c" and when in ("one", "three")): bad.append("nothing from %s, %s" % (n, when))
            continue
        for k, e in near.items():
            if abs(a[k] - o[k]) > e: bad.append("%s, %s: %s is %s, not %s" % (when, n, k, o[k], a[k]))
        if a["shut"] != o["shut"]: bad.append("%s, %s: the door is shut %s, not %s" % (when, n, o["shut"], a["shut"]))
        if any(abs(x - y) > .01 for x, y in zip(a["door"], o["door"])): bad.append("%s, %s: the door is at %s, not %s" % (when, n, o["door"], a["door"]))
        for what, e in (("things", [.01, .01, .01]), ("water", [25, 4])):
            if set(a[what]) != set(o[what]): bad.append("%s, %s: other %s: %s, not %s" % (when, n, what, sorted(o[what]), sorted(a[what])))
            for i in set(a[what]) & set(o[what]):
                if any(abs(x - y) > z for x, y, z in zip(a[what][i], o[what][i], e)): bad.append("%s, %s: %s %s is %s, not %s" % (when, n, what, i, o[what][i], a[what][i]))
one, two, four = (t[0].get(x) or {} for x in ("one", "two", "four"))
if "1" not in one.get("things", {}): bad.append("the pot never got into the oven")
if one.get("wood", 0) != 4: bad.append("no wood came in")
if one.get("embers", 1) > .85 or one.get("glow", 0) < .4: bad.append("nothing was raked out")
if not two.get("shut"): bad.append("nobody shut the door")
if four.get("shut", True): bad.append("nobody opened it")
print("a pot in, wood on, embers out, the door shut and nudged open, the same for all three" if not bad else "\n".join(bad))
sys.exit(1 if bad else 0)
P
r=$?; [ -z "$KEEP" ] && rm -r "$T"; exit $r
