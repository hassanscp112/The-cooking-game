#!/bin/bash
# Two players in the water: in the pool behind the cart, in the middle of the big pond, up on a log. Both have to see each other in the same
# place, equally high. One walks through the pool while the other stands in the way. What falls into the deep pond comes back by itself.
#   tests/wade_two.sh        (needs `godot` on the path; about 40 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 100 ${GODOT:-godot} --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; go .65 -19.35; meet in 2; wait 2.5; where pool; meet pool 2; meet go 2; wait 2.6; where past; meet past 2; go -26 0; meet pond 2; wait 1; where pond; meet pond_ 2; go -1.955 11.5; wait .5; go -1.955 10.30; meet log 2; wait 1; where log; meet log_ 2; go -0.64 1.15; on onion .3; wait .2; click; wait .6; where has; go -17.0 -2.0; wait .6; to -25 0.6 -3.0 .3; wait .2; where throw; click; wait 1.2; things; print thrown; wait 4.5; things; print later; meet end 2" a &
sleep 1.5
play "wait 1; join 127.0.0.1; until 2; go 1.65 -21.15; to -.05 1.4 -17.65 .3; meet in 2; wait 2.5; where pool; meet pool 2; meet go 2; walk 0 -1 1.7; wait .9; where past; meet past 2; go -33.6 -3.4; meet pond 2; wait 1; where pond; meet pond_ 2; go -16.9 1.4; meet log 2; wait 1; where log; meet log_ 2; meet end 2" b &
wait
grep -hE "SCRIPT ERROR|rpc|res://.*gd:[0-9]" "$T"/a "$T"/b | sort | uniq -c
python3 - "$T/a" "$T/b" <<'P'
import re, sys
def where(f):
    out = {}
    for l in open(f):
        if l.startswith("WHERE"):
            out[l.split()[1]] = {m[0]: tuple(map(float, m[1:])) for m in re.findall(r"\| (me|friend) (\S+) (\S+) air (\S+) \S+ high (\S+)", l)}
    return out
a, b = where(sys.argv[1]), where(sys.argv[2])
bad = 0
def check(what, ok, more=""):
    global bad
    bad += not ok
    print("fine  " if ok else "WRONG ", what, more)
for k in ("pool", "past", "pond", "log"):
    if k not in a or k not in b or len(a[k]) < 2 or len(b[k]) < 2: check("both were there: " + k, False); continue
    for n, mine, theirs in (("a", a[k]["me"], b[k]["friend"]), ("b", b[k]["me"], a[k]["friend"])):
        check("%s: %s stands in the same place on both screens" % (k, n), max(abs(p - q) for p, q in zip(mine, theirs)) < 0.04, (mine, theirs))
if not bad:
    check("the pool comes to the knees and higher", a["pool"]["me"][3] < 1.25, a["pool"]["me"][3])
    check("the pond comes no higher than the waist", 0.2 < a["pond"]["me"][3] < 0.5, a["pond"]["me"][3])
    check("up on the log", a["log"]["me"][3] > 1.95, a["log"]["me"][3])
    check("a friend in the way stops nobody", b["past"]["me"][1] > -18.65, b["past"]["me"])
t = open(sys.argv[1]).read()
first, last = t[:t.find(" thrown ")], t[t.find(" thrown "):]
at = [re.findall(r"THING (\d+) onion \((\S+), (\S+), (\S+)\)", x) for x in (first, last)]
gone = [i for i, x, y, z in at[0] if float(x) < -17]
back = [i for i, x, y, z in at[1] if i in gone and float(x) > -3 and float(y) > 0.8]
check("an onion flies into the pond", len(gone) == 1, at[0])
check("and is back at the cart after a moment", bool(gone) and gone == back, at[1])
sys.exit(1 if bad else 0)
P
r=$?; [ $r -ne 0 ] && grep -hv "^THING" "$T/a" "$T/b" | grep -v "^ \|^WARN\|^ERROR" | tail -n 40; rm -r "$T"; exit $r
