#!/bin/bash
# Two cooks make burgers at the same time. One smashes a ball on the iron plate, the other takes a handful out of the basin and builds a
# pile; the first takes that pile away and shakes it until the top falls off. Then a third cook comes late. All tables have to have the
# same meat, equally flat, the same piles in the same order, and cheese equally soft.
# They wait for each other (`meet`), so a slow machine changes nothing. Whoever joins is behind with melting cheese by as long as it took
# to load, until all of it is soft: so they look at it only then.
#   tests/burger_two.sh            (needs `godot` on the path; about 45 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 90 godot --headless --max-fps 60 res://tests/burger_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; fire; basin 1200 1 .6; away .03 -.6 .16; away .17 -.51 .06; ball -.03 -.02 120; pile .05 -.58 bun_bottom patty:110:1:.55 cheese_block patty:100:1:.6 onion bun_top patty cheese_block bun_bottom patty onion@12,0 bun_top patty@8,5 cheese_block bun_top; give beetroot .30 -.62; mark piled; until 2; go .80 -1.15; on smasher; wait .2; click; wait .5; on patty#0 .3; wait .4; down; wait .12; drag 0 .34 .09; drag 0 .12 .35; wait .45; up; wait 1.6; meet flat 2; wait 6; print flat; burgers; wait .3; meet on 2; to .62 1.02 -.66 .2; click; wait .5; meet laid 2; meet carried 2; wait .8; print carried; burgers; wait .3; meet go 2; go .10 -1.12; to .30 1.006 -.62 .3; wait .2; click; wait .6; over_pile; click; wait 1; mark come; until 3; meet late 3; wait 3; print late; burgers; meet end 3" a &
sleep 0.5
play "after piled; join 127.0.0.1; until 2; by block; wait .5; on basin .5; wait .2; click; wait 1.0; see; wait .5; meet flat 2; wait 6; print flat; burgers; wait .3; meet on 2; meet laid 2; go 1.0 -1.35; on iron_plate .4 .07 .02 .05; click; wait .6; go .08 -1.12; wait .3; to .05 1.014 -.58 .3; wait .2; see; click; wait .9; see; walk 1 0 .5; walk -1 0 .7; shake; wait .3; to .05 1.0 -.58 .3; click; wait 1.2; meet carried 2; wait .8; print carried; burgers; wait .3; meet go 2; until 3; meet late 3; wait 3; print late; burgers; meet end 3" b &
sleep 0.5
play "after come; join 127.0.0.1; until 3; meet late 3; wait 3; print late; burgers; meet end 3" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T"/? | sort | uniq -c; grep -h "^SEE" "$T"/a "$T"/b
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import sys
def tables(f):
    out, now = {}, None
    for l in open(f):
        w = l.split()
        if not w: continue
        if l.startswith("T") and len(w) > 2 and w[2] == "cooks": now = out[w[1]] = {}
        elif now is None: continue
        elif w[0] == "MEAT": now[("meat", w[1])] = [float(w[i]) for i in (3, 5, 7, 9, 11, 12, 13, 15)]
        elif w[0] == "PILE": now[("pile", w[1])] = ([float(w[i]) for i in (3, 5, 6, 7)], w[8:])
        elif w[0] == "MELT": now[("melt", w[1])] = [float(w[3])]
        elif w[0] == "COUNT": now[("count", "")] = l
        elif w[0] == "BOWL": now[("bowl", "")] = l
    return out
t = [tables(f) for f in sys.argv[1:]]
PILE = lambda k: next((v[1] for i, v in t[0].get(k, {}).items() if i[0] == "pile"), [])
bad = 0
for k in ("flat", "carried", "late"):
    have = [x[k] for x in t if k in x]
    if len(have) < (3 if k == "late" else 2): bad += 1; print("missing", k, len(have)); continue
    for n, o in zip("bc", have[1:]):
        if set(o) != set(have[0]): bad += 1; print(k, "others at", n, sorted(set(o) ^ set(have[0])))
        for i in set(o) & set(have[0]):
            p, q = have[0][i], o[i]
            if i[0] == "meat": ok = abs(p[0]-q[0]) < .0005 and abs(p[1]-q[1]) < .05 and abs(p[2]-q[2]) < .002 and abs(p[3]-q[3]) < .2 and max(abs(a-b) for a, b in zip(p[4:7], q[4:7])) < .012 and abs(p[7]-q[7]) < .20
            elif i[0] == "pile":
                L = [[x.split(":") for x in r[1][2:]] for r in (p, q)]
                ok = p[1][:1] == q[1][:1] and [x[0] for x in L[0]] == [x[0] for x in L[1]] and max(abs(a-b) for a, b in zip(p[0], q[0])) < .015 and all(abs(float(a)-float(b)) < .006 for x, y in zip(*L) for a, b in zip(x[2:], y[2:]))
            elif i[0] == "melt": ok = abs(p[0]-q[0]) < .12
            else: ok = p == q
            if not ok: bad += 1; print(k, n, "differs", i, "\n   ", p, "\n   ", q)
    print("%s: %s" % (k, ", ".join("%d %s" % (sum(1 for i in have[0] if i[0] == w), w) for w in ("meat", "pile", "melt"))))
f, c = t[0].get("flat", {}), t[0].get("late", {})
if not any(i[0] == "meat" and v[0] < .014 for i, v in f.items()): bad += 1; print("nothing was smashed")
if sum(1 for i in f if i[0] == "meat") < 2: bad += 1; print("no ball out of the basin")
if len(PILE("flat")) <= len(PILE("carried")): bad += 1; print("nothing fell off")
sys.exit(1 if bad else 0)
P
r=$?; [ $r -ne 0 ] && tail -n 30 "$T"/?; rm -r "$T"; exit $r
