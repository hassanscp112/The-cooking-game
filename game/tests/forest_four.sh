#!/bin/bash
# Four players in the forest on this machine, no screen: one saws a trunk, one gathers sticks, feeds the fire and pushes the wheelbarrow, one picks into
# a basket and rides in the barrow, and one comes late, while that goes on. Then all four have to see the same wood, plants, baskets and barrow.
# They wait for each other (`meet`) before they are compared: a slow machine had them look seconds apart, at different moments.
#   tests/forest_four.sh            (needs `godot` on the path; about 45 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 150 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 3; wait 1; beside 39502 .75 -.5 .5; wait .3; click; wait .9; trunk 0 1 .6; wait .5; down; wait 9; up; wait 1; until 4; meet ride 4; wait 1; forest riding; meet ridden 4; meet still 4; wait 1; forest end; meet over 4; wait 1" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 3; wait 1; stick 7; wait .2; down; wait .8; up; wait 1; stick 5; wait .2; down; wait .8; up; wait 1; go -1.2 3.2; to 0 .3 4.16 .4; wait .3; see; click; wait 2; barrow 0 -3.4 9.4 -1.57; wait 1; meet barrow 2; wait 5; until 4; wait 2; walk 0 -1 .8; wait 2.2; meet ride 4; wait 1; forest riding; meet ridden 4; walk 0 -1 .3; wait .3; click; wait 3; meet still 4; wait 1; forest end; meet over 4" b &
sleep 0.5
play "wait 1; join 127.0.0.1; until 3; wait 1; beside 39510 -.2 .8 .5; wait .3; see; click; wait 1; find mint 0 .5; wait .3; see; down; wait 2.5; up; wait 5; go -3.0 7.6; meet barrow 2; wait .5; beside 39520 -.2 -.95 .4; wait .3; see; click; wait .8; until 4; meet ride 4; wait 1; forest riding; meet ridden 4; wait .4; walk 1 0 .3; wait 3; meet still 4; wait 1; forest end; meet over 4" c &
sleep 16
play "wait .5; join 127.0.0.1; until 4; meet ride 4; wait 1; forest riding; meet ridden 4; meet still 4; wait 1; forest end; meet over 4" d &
wait
grep -HE "SEE|LINE CUT" "$T"/? | sed "s#.*/##"
grep -hE -A6 "SCRIPT ERROR|rpc" "$T"/? | cut -c1-200; errors=$(cat "$T"/? | grep -c "SCRIPT ERROR")
python3 - "$T" <<'P'
import json, sys
def look(n, when):
    for l in open(sys.argv[1] + "/" + n):
        if l.startswith("FOREST " + when): return json.loads(l.split(" ", 2)[2])
    sys.exit("nothing from " + n + " " + when + "\n" + open(sys.argv[1] + "/" + n).read()[-1500:])
bad = 0
for when in ("riding", "end"):
    all = {n: look(n, when) for n in "abcd"}
    a = all["a"]
    for n in "bcd":
        o = all[n]
        for k in a:
            if k in ("pieces", "barrow"): continue
            if when == "riding" and k == "fire": continue                  # it burns on while we count
            if a[k] != o[k]:
                bad += 1; print(when, "different at", n, k, "\n  ", str(a[k])[:300], "\n  ", str(o[k])[:300])
        if set(a["pieces"]) != set(o["pieces"]):
            bad += 1; print(when, "other pieces at", n, sorted(set(a["pieces"]) ^ set(o["pieces"])))
        for i in set(a["pieces"]) & set(o["pieces"]):
            p, q = a["pieces"][i], o["pieces"][i]
            if p[:3] != q[:3] or max(abs(x - y) for x, y in zip(p[3], q[3])) > 0.03:
                bad += 1; print(when, "piece", i, "at", n, p, q)
        x, y = a["barrow"], o["barrow"]
        if (x["rider"], x["parts"], x["by"]) != (y["rider"], y["parts"], y["by"]) or max(abs(p - q) for p, q in zip(x["at"], y["at"])) > (0.25 if when == "riding" else 0.02):
            bad += 1; print(when, "barrow at", n, x, y)
        if y["sits"] > 0.12 or x["sits"] > 0.12:
            bad += 1; print("rider is not where it sits", x["sits"], y["sits"])
    print(when, "| rounds off", [t[0] for t in a["trunks"]], "| sticks left", a["twigs_left"], "| plants left", a["plants_left"], "| fire", len(a["fire"]), "| pieces", len(a["pieces"]), "| baskets", [t[1] for t in a["trugs"].values()], "| barrow", a["barrow"])
r = look("a", "riding"); e = look("a", "end")
if not r["barrow"]["rider"]: bad += 1; print("nobody rode")
if e["barrow"]["rider"] or e["barrow"]["by"]: bad += 1; print("still in the barrow")
if not any(t[1] for t in e["trugs"].values()): bad += 1; print("nothing was picked")
if e["twigs_left"] >= 240: bad += 1; print("no sticks were taken")
if e["trunks"][0][0][1] < 1: bad += 1; print("nothing was sawn off")
sys.exit("%d things are different." % bad if bad else 0)
P
r=$?; [ "$errors" -ne 0 ] && echo "$errors script errors" && r=1; [ $r -ne 0 ] && tail -n 4 "$T"/?; rm -r "$T"; exit $r
