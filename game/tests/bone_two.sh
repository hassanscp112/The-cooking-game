#!/bin/bash
# One player takes the bone out of a chicken leg, slices the meat, sweeps some of it up with the bone and tips it into the pot.
# The friend looks on (`give` is only told to who joins afterwards, so the leg has to lie there before they come), and a third player comes when it is done. Then the three tables have to be the same.
#   tests/bone_two.sh            (needs `godot` on the path; about 40 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 90 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
clear="gone carrot#0; gone carrot#0; gone onion#0; gone onion#0; gone mushroom#0; gone mushroom#0; gone mushroom#0; gone meat#0"
play "start; $clear; wait .3; give chicken -.40 -.47 20; until 2; wait 1.5; to -.668 1.06 -.6 .3; click; wait .9; to -.41 1.03 -.47 .3; wait .4; down; wait .3; drag .3 0 .6; wait 1; foods; drag .4 0 .6; up; wait .8; foods; on chicken#1 .3; wait .3; down; wait .3; drag -.2 0 1.2; up; wait .6; to -.47 1.03 -.57 .3; wait .3; click; wait 1.8; on pot .4; wait .4; click; wait 1.5; to .1 1 -.7 .3; until 3; wait 5; foods; wait 4" a &
sleep 0.5
play "wait 4; join 127.0.0.1; until 2; wait 2; opening; wait .35; opening; wait .35; opening; wait .35; opening; wait .35; opening; wait .35; opening; wait .35; opening; wait .35; opening; wait .35; opening; wait .35; opening; wait .35; opening; wait .35; opening; wait .35; opening; wait .35; opening; wait .35; opening; wait .35; opening; wait .35; wait 6; until 3; wait 5; foods; wait 3" b &
sleep 0.5
play "wait 28; join 127.0.0.1; until 3; wait 4.5; foods; wait 2" c &
wait
grep -hE "SCRIPT ERROR|rpc" -A2 "$T"/?
grep -h "OPENING" "$T/b"
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import sys
def table(f):
    out = {}
    for l in open(f):
        w = l.split()
        if l.startswith("FOOD"): out[int(w[1])] = ([w[2], w[4], w[6], w[8], w[14], w[16], w[18], w[19]], [float(x) for x in w[10:13]])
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
        if o[i][0][5] == "-1":                                # where it swims in a pot is not told, only that it does
            far = max(far, max(abs(p - q) for p, q in zip(o[i][1], t[0][i][1])))
own = [v[0] for i, v in t[0].items() if 7000 <= i < 35000]
meat = [v for v in own if v[0] == "chicken"]
bones = [v for v in own if v[0] == "chicken_bone"]
opened = any(float(l.split()[1]) > .3 for l in open(sys.argv[2]) if l.startswith("OPENING"))
print("%d foods, %d pieces of the leg (%d in the pot), %d bone (%d in the pot), %d differences, at most %.3f m apart" % (len(t[0]), len(meat), sum(v[5] != "-1" for v in meat), len(bones), sum(v[5] != "-1" for v in bones), bad, far))
sys.exit(0 if bad == 0 and len(meat) >= 5 and len(bones) == 1 and sum(v[5] != "-1" for v in own) > 4 and opened else "The tables are different, or the friend did not see it open.")
P
r=$?; [ $r -ne 0 ] && grep -hE "^(FOOD|SEE|OPENING)" "$T"/? | grep -E "chicken|SEE|OPEN"; rm -r "$T"; exit $r
