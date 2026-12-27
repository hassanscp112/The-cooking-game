#!/bin/bash
# Four players at one pan. The first lets mushrooms fall in, the first and the second crack an egg each over them, the third turns one of
# them over with the turner, the oil catches fire, a fourth player comes while it burns, the second puts the lid on it and takes it off
# again, a lump of butter goes in, and at the end the first tips everything out onto the board. Every table has to show the same.
#   tests/pan_four.sh            (needs `godot` on the path; about a minute)
cd "$(dirname "$0")/.."
export OLD_TABLE=1        # this is about what lies in the pan, not about where things stand now
T=${1:-$(mktemp -d)}
play() { timeout 110 godot --headless --max-fps 60 res://tests/pan_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 3; wait 1; go .05 -1.05; mark go; heat .62; oil 60; some mushroom 3; wait 2; crack -.03 .02; wait 1; mark egg; wait 18; state fried; mark fried; after turned; wait 3.5; state turned; after seen; mark burn; fire; until 4; wait 4; state burns; mark lid; after covered; wait 4; state covered; mark off; after open; wait .5; go .10 -1.05; take dihn; over .6; see; click; wait 5; state butter; mark butter; wait 1; go -.05 -1.05; wait .5; take frypan; wait .5; to -.40 1.03 -.47 .6; see; down; wait .2; drag 0 .55 1; wait 1.8; up; wait 1.2; mark out; wait 1.5; state out; wait 1" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 3; after go; heat .62; go .95 -1.05; after egg; crack .04 -.02 broken; after fried; state fried; after burn; wait .2; after lid; state burns; go -.3 -1.05; wait 1.6; take lid; go .95 -1.05; wait .3; over .6; see; click; wait 1.2; mark covered; after off; state covered; over .5; click; wait .8; see; go -.6 -1.05; wait .3; to -.36 1.0 .10 .5; click; wait 1; mark open; after butter; state butter; after out; wait 1.5; state out; wait 1" b &
sleep 0.5
play "wait 1.5; join 127.0.0.1; until 3; after go; heat .62; go .50 -1.05; after fried; state fried; take pan_turner; at fried_egg; see; click; wait 1.4; mark turned; wait 3.5; state turned; mark seen; go 1.6 -1.7; after lid; state burns; after off; state covered; after butter; state butter; after out; wait 1.5; state out; wait 1" c &
sleep 0.5
play "after burn; wait 1; join 127.0.0.1; until 4; after lid; state burns; after off; state covered; after butter; state butter; after out; wait 1.5; state out; wait 1" d &
wait
grep -hE "SCRIPT ERROR|rpc|RPC" -A2 "$T"/[abcd] | head -20; grep -h "^SEE" "$T"/[abcd]
python3 - "$T" <<'P'
import sys
T = sys.argv[1]
near = {"heat": .08, "fat": 2.5, "done": .35, "x": .02, "y": .03, "z": .02}
all_ = {}
for w in "abcd":
    for l in open(T + "/" + w):
        q = l.split()
        if q and q[0] == "STATE":
            all_.setdefault(q[1], {}).setdefault(w, {})[q[2]] = dict(zip(q[3::2], map(float, q[4::2])))
bad = 0
for at, tables in all_.items():
    a = tables.get("a")
    if a is None: print("the first one said nothing about", at); bad += 1; continue
    for w, t in tables.items():
        if set(t) != set(a): bad += 1; print("WRONG", at, w, "other things:", sorted(set(t) ^ set(a)))
        for k in set(t) & set(a):
            for n in a[k]:
                if abs(a[k][n] - t[k].get(n, 1e9)) > (.05 if k.endswith("dihn") and k.startswith("in") else near.get(n, 0)): bad += 1; print("WRONG", at, w, k, n, a[k][n], t[k].get(n))
    print("%-8s %d tables, %s" % (at, len(tables), "; ".join("%s %s" % (k, " ".join("%s=%g" % x for x in v.items())) for k, v in sorted(a.items()) if not k.startswith("store"))))
need = {"fried": 3, "turned": 2, "burns": 4, "covered": 4, "butter": 4, "out": 4}
for k, n in need.items():
    if len(all_.get(k, {})) != n: bad += 1; print("WRONG", k, "was told by", sorted(all_.get(k, {})))
if not bad:
    burns, cov = all_["burns"]["d"]["pan"], all_["covered"]["d"]["pan"]
    if not burns["burns"] or cov["burns"] or not cov["lid"]: bad += 1; print("WRONG the fire", burns, cov)
    out = all_["out"]["d"]
    if sum(1 for k in out if k.startswith("in_")) > 1 or sum(1 for v in out.values() if -.62 < v.get("x", 9) < -.18 and -.78 < v["z"] < -.16) < 3: bad += 1; print("WRONG not tipped out onto the board")
print("%d wrong" % bad)
sys.exit(1 if bad else 0)
P
r=$?; [ $# -eq 0 ] && rm -r "$T"; exit $r
