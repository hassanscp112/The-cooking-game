#!/bin/bash
# One player takes the cleaver from the rest and takes an animal apart: one leg off in its joint, another cut through further out. The
# friend changes tools at the same rest meanwhile, and a third player comes when it is done. Then the three tables have to be the same.
#   tests/tools_two.sh            (needs `godot` on the path; about 25 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 60 godot --headless --max-fps 60 res://tests/beast_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; beast; until 2; wait 2; on 6001 .3; click; wait .9; on limb#1 .3 0 .04 .05; wait .5; see; click; wait 1.4; on limb#0 .3 0 .04 .2; wait .5; see; click; wait 1.4; until 3; wait 1.5; to -.25 1 .1 .4; click; wait 2.5; foods; tools; wait 3" a &
sleep 0.5
play "beast; wait 1; join 127.0.0.1; until 2; go -.95 -1.05; wait 4.5; on 11 .3; wait .3; click; wait 1; on 6002 .3; wait .3; see; click; wait 1; see; to -.70 1.03 -.45 .3; wait .3; click; wait 1; see; until 3; wait 4; foods; tools; wait 3" b &
sleep 0.5
play "beast; wait 15; join 127.0.0.1; until 3; wait 3.5; foods; tools; wait 2" c &
wait
grep -hE "SCRIPT ERROR|rpc" -A2 "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import sys
def table(f):
    out = {}
    for l in open(f):
        w = l.split()
        if l.startswith("FOOD"): out[int(w[1])] = ([w[2], w[4], w[6], w[8]], [float(x) for x in w[10:13]])
        if l.startswith("TOOL"): out[int(w[1])] = ([w[2]] + w[6:], [float(x) for x in w[3:6]])
    return out
t = [table(f) for f in sys.argv[1:]]
bad = 0
far = 0.0
for n, o in zip("bc", t[1:]):
    if set(o) != set(t[0]):
        bad += 1; print("other things at", n, sorted(set(o) ^ set(t[0])))
    for i in set(o) & set(t[0]):
        if o[i][0] != t[0][i][0]:
            bad += 1; print("different at", n, i, t[0][i], o[i])
        far = max(far, max(abs(p - q) for p, q in zip(o[i][1], t[0][i][1])))
limbs = [v for v in t[0].values() if v[0][0] == "limb"]
off = [v for i, v in t[0].items() if i in range(6951, 6955) and v[0][-1] == "off"]
print("%d things, %d parts of the animal, %d differences, at most %.3f m apart" % (len(t[0]), len(limbs), bad, far))
sys.exit(0 if bad == 0 and len(limbs) == 10 and far < 0.03 else "The tables are different.")
P
r=$?; [ $r -ne 0 ] && grep -E "^(TOOL|SEE)|limb" "$T"/?; rm -r "$T"; exit $r
