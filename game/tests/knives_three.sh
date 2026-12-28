#!/bin/bash
# Three cooks cut different things at the same moment, each with a knife of their own: two side by side at the two boards, one at the butcher's block.
# The two at the counter push what they cut on into the pot next to them. Nobody may get the pieces, or the knife, of somebody else.
#   tests/knives_three.sh [FOLDER]       (needs `godot` on the path; about 35 seconds. With a folder the output stays there)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=${1:-$(mktemp -d)}; mkdir -p "$T"; rm -f "$T"/*
play() { timeout 90 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
# cook KNIFE FOOD(number) SPOT WAY: walks there, takes the knife, waits for the others and cuts
play "start; clear; new carrot -.40 1.06 -.45 90; new potato -1.12 1.06 -.47 90; new onion 4.62 .96 -.98 0; wait .6; things; until 3; meet away 3;
	go -.40 -1.12; wait .8; go -.40 -1.12; wait .3; on 11 .3; wait .2; click; wait 1; where took; on 7000 .3 0 .02 -.07; wait .3; meet cut 3; see; down; wait .3; see; drag -.55 0 2.4; see; foods; drag -.25 -.25 .5; up; wait 2.5; see; meet end 3; wait 1.5; foods; where end; tools; wait 2" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 3; meet away 3;
	go -1.12 -1.12; wait .8; go -1.12 -1.12; wait .3; on 6004 .3; wait .2; click; wait 1; where took; on 7001 .3 0 .02 0; wait .3; meet cut 3; see; down; wait .3; see; drag -.40 0 2.4; see; foods; drag -.25 -.25 .5; up; wait 2.5; see; meet end 3; wait 1.5; foods; where end; tools; wait 1" b &
sleep 0.5
play "wait 2; join 127.0.0.1; until 3; wait 1;
	go -.76 -1.12; on 6003 .3; wait .2; click; wait 1; where took; go 3.92 -.98; meet away 3; on 7002 .4 0 .03 0; wait .3; meet cut 3; see; down; wait .3; see; drag -.40 0 2.4; see; up; wait 1; see; meet end 3; wait 1.5; foods; where end; tools; wait 1" c &
wait
grep -hE "SCRIPT ERROR|rpc" -A2 "$T"/?
python3 -I - "$T" <<'P'
import re, sys
bad = 0
def check(what, ok, more=""):
    global bad
    bad += not ok
    print("%s %s  %s" % ("fine  " if ok else "WRONG ", what, more))
def table(who):                                            # what lies there at the very end: number -> [kind, cuts, cubic millimetres, in which pot, place]
    out = {}
    text = open(sys.argv[1] + "/" + who).read().split("WHERE end")[0]
    for l in text[text.rindex("SEE "):].splitlines():
        w = l.split()
        if l.startswith("FOOD ") and 7000 <= int(w[1]) < 35000:
            out[int(w[1])] = [w[2], int(w[4]), int(w[8]), int(w[16]), [float(x) for x in w[10:13]]]
    return out
t = {w: table(w) for w in "abc"}
for w in t:
    took = [l for l in open(sys.argv[1] + "/" + w) if l.startswith("WHERE took")][0]
    check(w + " has a knife", "knife" in took.split("| me" if "| me" in took else "me ")[1].split("|")[0])
for w in "bc":
    check(w + " sees the same pieces", set(t[w]) == set(t["a"]) and all(t[w][i][:4] == t["a"][i][:4] for i in t["a"]), sorted(i for i in set(t[w]) | set(t["a"]) if t[w].get(i, [0])[:4] != t["a"].get(i, [0])[:4]))
far = max([abs(p - q) for w in "bc" for i in t["a"] if i in t[w] and t["a"][i][3] < 0 for p, q in zip(t[w][i][4], t["a"][i][4])] or [0])
check("and at the same places", far < 0.03, "%.3f m" % far)
for kind, least in (("carrot", 6), ("potato", 4), ("onion", 3)):
    all = [v for v in t["a"].values() if v[0] == kind]
    check(kind + " in pieces", len(all) >= least, "%d, in pots %s" % (len(all), sorted(v[3] for v in all)))
for kind, pot in (("carrot", 1), ("potato", 6012)):
    all = [v[3] for v in t["a"].values() if v[0] == kind]
    check(kind + " went into the pot next to it", all.count(pot) >= len(all) * 0.7, all.count(pot))
sys.exit(1 if bad else 0)
P
r=$?; [ -n "$1" ] || rm -r "$T"; exit $r
