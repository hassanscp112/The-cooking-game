#!/bin/bash
# Three players on this machine, and the plates with food on them. The friend who joined fills one and sets it down, the host carries it away,
# and for one who comes late everything lies where the others see it.
#   plates/tests/two.sh        (about 40 seconds, nothing else running)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout 75 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; wait .5; go .17 1.05; wait 12; how before dinner_plate#5 dinner_plate#4 32 9; to .17 1.012 .035 .4; wait .2; click; wait 1; how took dinner_plate#5 32 9; go -.4 1.05; to -.4 .99 .3 .4; wait .4; click; wait 1.2; how end dinner_plate#5 dinner_plate#4 32 9; wait 12; how late dinner_plate#5 dinner_plate#4 32 9; wait 4" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; go .45 -1.05; wait 2; on dinner_plate#5 .4; click; wait 1; how mine dinner_plate#5; go .9 -1.05; on 32 .4 0 0 0; wait .3; click; wait 1.2; go 1.3 -1.05; on 9 .4 0 .01 0; wait .3; click; wait 1.2; how full dinner_plate#5 32 9; go .45 -1.05; to .2 .99 -.42 .4; wait .4; click; wait 1.2; how down dinner_plate#5 32 9; wait 17; how late dinner_plate#5 dinner_plate#4 32 9; wait 4" b &
play "wait 19; join 127.0.0.1; until 3; wait 7; how late dinner_plate#5 dinner_plate#4 32 9; wait 1" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b" "$T/c"
echo A; grep -h ^HOW "$T/a"; echo B; grep -h ^HOW "$T/b"; echo C; grep -h ^HOW "$T/c"
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import re, sys
def all(f, word):
    return {m[1]: (tuple(map(float, m[2].split(","))), int(m[3]), int(m[4])) for m in (re.match(r"HOW %s \| (\S+) \(([^)]*)\) \| in hands of (\d+) \| inside (\d+)" % word, l) for l in open(f)) if m}
P, O, C = "dinner_plate#5", "32", "9"
bad = []
def ok(what, yes):
    print("ok   " if yes else "WRONG", what)
    if not yes: bad.append(what)
def near(a, b, far=0.04): return max(abs(p - q) for p, q in zip(a[0], b[0])) < far
def over(food, plate): return abs(food[0][0] - plate[0][0]) < 0.13 and abs(food[0][2] - plate[0][2]) < 0.13 and -0.02 < food[0][1] - plate[0][1] < 0.14
a, b, c = sys.argv[1:4]
ok("the friend has the plate in the hand", all(b, "mine").get(P, (0, 0, 0))[1] == 1)
full, down, before = all(b, "full"), all(b, "down"), all(a, "before")
ok("and lays a carrot and a loaf on it", len(full) == 3 and over(full[O], full[P]) and over(full[C], full[P]))
ok("and puts it down with both on it", len(down) == 3 and down[P][1] == 0 and over(down[O], down[P]) and over(down[C], down[P]))
ok("the host sees it there", len(before) == 4 and len(down) == 3 and near(before[P], down[P]) and over(before[O], before[P]) and over(before[C], before[P]))
took, end = all(a, "took"), all(a, "end")
ok("the host takes the friend's plate, and the food comes along", len(took) == 3 and took[P][1] == 1 and over(took[O], took[P]) and over(took[C], took[P]))
ok("and puts it somewhere else", len(end) == 4 and end[P][1] == 0 and abs(end[P][0][0] - down[P][0][0]) > 0.3 and over(end[O], end[P]) and over(end[C], end[P]))
h = all(a, "late")
for who, f in (("friend", b), ("late friend", c)):
    o = all(f, "late")
    ok("four things to compare, for the %s" % who, len(h) == len(o) == 4)
    for k in h:
        if k in o: ok("%s is where the host sees it, for the %s" % (k, who), near(h[k], o[k]) and h[k][1] == o[k][1])
sys.exit(1 if bad else 0)
P
r=$?; [ -n "$KEEP" ] && mkdir -p "$KEEP" && cp "$T"/[abc] "$KEEP"; rm -r "$T"; exit $r
