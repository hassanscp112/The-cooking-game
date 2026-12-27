#!/bin/bash
# Two players at the rice and dolma table, twice. First one rolls two rows of vine leaves and packs them into the pot while the other scoops and
# washes rice and opens the stove; a third player comes. Then one turns a full pot over while the other holds the far side, both fill a plate from the same tray at the same moment,
# and a third one comes again. All of them have to have the same food in the same places.
#   tests/dolma_two.sh            (needs `godot` on the path; about 80 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 100 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
ROW="on roll_board .3; wait .1; click; wait 1.7"
play "start; off cloth_lid; pour wide_pot sour_red 1100 20; until 2; wait 1; tgo -0.085 -0.72; $ROW; $ROW; $ROW; wait 2.2; wait .8; $ROW; $ROW; $ROW; wait 2.2; wait .6; see; tgo -1.16 -0.62; on wide_pot .3 0 .05 0; wait .2; down; drag .16 0 .3; drag 0 .16 .3; drag -.16 0 .3; drag 0 -.16 .3; drag .16 0 .3; drag 0 .16 .3; drag -.16 0 .3; drag 0 -.16 .3; wait .6; up; wait .5; until 3; wait 7; meals; wait 1" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait 1; tgo -0.45 -0.75; on scoop .3; click; wait .8; on rice_sack .3 0 .24 0; click; wait 1.4; on wash_bowl .3; click; wait 2.8; on rice_sack .3 0 .24 0; click; wait 1.4; on wash_bowl .3; click; wait 2.8; till packed; wait .5; tto -0.36 .88 -0.30; click; wait .9; see; tgo -1.16 -0.75; door; wait .2; see; down; drag 0 -.25 .5; up; wait .3; until 3; wait 7; meals; wait 1" b &
sleep 0.5
play "wait 29; join 127.0.0.1; until 3; wait 7; meals; wait 1" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T"/?; grep -H "^SEE" "$T"/?
for n in a b c; do mv "$T/$n" "$T/${n}1"; done
play "start; off cloth_lid; off pot_weight; pack 34 0.2 1; rest 30; until 2; wait 1; tgo 0.95 -0.75; on big_tray .4; wait .2; click; wait 1; tgo -1.16 -0.62; on wide_pot .4 0 .05 0; wait .2; click; wait 1.1; on wide_pot .3 0 .1 0; wait .2; down; till helped; wait .4; drag 0 -.45 .6; till turned; wait .3; up; wait 1; on wide_pot .3 0 .05 0; wait .3; down; drag 0 -.6 2.2; up; wait 1; see; tgo 0.95 -0.80; to -0.69 .72 -2.87 .3; click; wait 1; see; tgo 0.65 -0.72; on plate#3 .3; click; wait .9; tgo -1.0 -0.68; on big_tray .3 0 .05 0; wait 2; click; wait 2; until 3; wait 5; meals; wait 1" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait 1; tgo -1.16 0.80; on wide_pot .3 0 .05 0; till gripped; wait .2; see; down; wait .8; see; till turned; till free; wait .3; up; wait 5; tgo 0.60 -0.72; on plate#2 .3; click; wait .9; tgo -1.45 -0.60; wait .5; on big_tray .3 0 .05 0; wait .3; see; click; wait 2; until 3; wait 5; meals; wait 1" b &
sleep 0.5
play "wait 22; join 127.0.0.1; until 3; wait 5; meals; wait 1" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T"/?; grep -H "^SEE" "$T"/?
python3 - "$T" <<'P'
import sys
T = sys.argv[1]
bad = 0
def read(f):
    out = {}
    for l in open(f):
        w = l.split()
        if l.startswith("PACK "): out["pack", w[1]] = sorted(tuple(float(x) for x in p.split(":")) for p in w[4].split(","))
        elif l.startswith("ROLLS "): out["rolls", w[1]] = int(w[2])
        elif l.startswith("BOARD "): out["board", w[1]] = w[2:]
        elif l.startswith("LOT "): out["lot", w[1]] = [float(x) for x in w[2:]]
        elif l.startswith("DOOR "): out["door", ""] = w[1:]
    if not out: sys.exit("nothing from " + f + "\n" + open(f).read()[-1500:])
    return out
for r in "", "1":
    t = {n: read(f"{T}/{n}{r}") for n in "abc"}
    far = 0.
    for n in "bc":
        for k in set(t["a"]) | set(t[n]):
            a, o = t["a"].get(k), t[n].get(k)
            if a is None or o is None: bad += 1; print("only one has", k, "a" if a is not None else n)
            elif k[0] == "pack":
                if [p[0] for p in a] != [p[0] for p in o]: bad += 1; print("other pieces at", n, k, len(a), len(o)); continue
                d = max(max(abs(x - y) for x, y in zip(p[1:3], q[1:3])) for p, q in zip(a, o)); far = max(far, d)
                if d > .012: bad += 1; print("elsewhere at", n, k, d)
                if max(abs(p[3] - q[3]) for p, q in zip(a, o)) > 4.: bad += 1; print("drank something else at", n, k)
            elif k[0] == "lot":
                if any(abs(x - y) > .06 * max(abs(x), abs(y), 1.) for x, y in zip(a, o)): bad += 1; print("other rice at", n, k, a, o)
            elif a != o and not (k[0] == "door" and abs(float(a[0]) - float(o[0])) < .03): bad += 1; print("different at", n, k, a, o)
    p = {k[1]: len(v) for k, v in t["a"].items() if k[0] == "pack"}
    print("run", r or "2", p, {k: v for k, v in t["a"].items() if k[0] != "pack"}, "at most %.4f m apart" % far)
    if r == "1" and list(p.values()) != [10]: bad += 1; print("ten rolls should lie in the pot")
    if r == "" and (sum(p.values()) != 34 or len(p) != 3): bad += 1; print("34 rolls should lie on a tray and two plates")
    if r == "1" and not any(k[0] == "lot" and v[0] > 200 for k, v in t["a"].items()): bad += 1; print("there should be rice in the bowl")
sys.exit(1 if bad else 0)
P
r=$?; [ $r -ne 0 ] && grep -v "^ERROR\|^WARN\|^   at" "$T"/? | cut -c1-300; rm -r "$T"; exit $r
