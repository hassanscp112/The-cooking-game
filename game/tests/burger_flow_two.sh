#!/bin/bash
# Two cooks at the burgers' station: one lays a bun down and a slice of cheese on the patty, the other takes a ball out of the bowl of mince, and then the
# patty with its cheese into the closed bun. A third cook comes late. All tables have to have the same pile, as much mince in the bowl, and the same meat.
#   tests/burger_flow_two.sh            (needs `godot` on the path; about 50 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 100 godot --headless --max-fps 60 res://tests/burger_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; fire; ball .05 -.06 110 9.5 1.0 .7; wait .5; mark piled; until 2; go -4.424 -8.298; meet here 2; wait .2; on mince_bowl .4; click; wait 1; to -4.96 1.01 -8.27 .4; click; wait 1; meet ball 2; meet bun 2; meet cheese 2; wait 1.5; on patty#0 .4; wait .2; click; wait 1; on bun_top .4; wait .3; see; click; wait 1.6; meet in 2; wait 2; print in; burgers; wait .3; mark come; until 3; meet late 3; wait 3; print late; burgers; meet end 3" a &
sleep 0.5
play "after piled; join 127.0.0.1; until 2; go -4.589 -7.721; meet here 2; meet ball 2; on bun_bottom .4; wait .2; click; wait 1; to -5.05 .90 -7.999 .4; wait .2; see; click; wait 1; see; meet bun 2; to -5.464 .96 -8.311 .4; wait .2; click; wait .9; on patty#0 .4; wait .2; see; click; wait 1.2; meet cheese 2; meet in 2; wait 2; print in; burgers; wait .3; until 3; meet late 3; wait 3; print late; burgers; meet end 3" b &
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
        elif w[0] == "MEAT": now["meat", w[1]] = (round(float(w[3]), 3), float(w[9]))
        elif w[0] == "PILE": now["pile", w[1]] = [x.split(":")[:2] for x in w[11:]] if "of" not in w else [x.split(":")[:2] for x in w[w.index("of") + 1:]]
        elif w[0] == "BOWL": now["ready", ""] = w[3]
        elif w[0] == "COUNT": now["count", ""] = l
    return out
t = [tables(f) for f in sys.argv[1:]]
bad = 0
for k in ("in", "late"):
    have = [x[k] for x in t if k in x]
    if len(have) < (3 if k == "late" else 2): bad += 1; print("missing", k, len(have)); continue
    for n, o in zip("bc", have[1:]):
        for i in set(o) | set(have[0]):
            if o.get(i) != have[0].get(i): bad += 1; print(k, n, "differs", i, have[0].get(i), o.get(i))
    piles = [[x[1] for x in v] for i, v in have[0].items() if i[0] == "pile"]
    print(k, piles, "mince", have[0].get(("ready", "")))
    if ["patty", "cheese_block", "bun_top"] not in piles: bad += 1; print("no burger")
    if have[0].get(("ready", "")) != "670": bad += 1; print("the ball didn't come out of the bowl")
sys.exit(1 if bad else 0)
P
r=$?; [ $r -ne 0 ] && tail -n 30 "$T"/?; rm -r "$T"; exit $r
