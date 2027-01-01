#!/bin/bash
# Three players at the shawarma. One shaves the lying roll and presses slices on it, the second shaves the tower and takes a handful out of its pan,
# and the first fills a flatbread and strews pickles on it. The third comes late. Then all three have to have the same rolls, the same meat in the pans, the same handful and
# the same bread. The lying roll makes room for a whole animal before the third one comes, goes back, and makes room again.
#   tests/shawarma_two.sh            (needs `godot` on the path; about 60 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 75 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
SHAVE="drag .5 0 .8; drag -.5 0 .3; drag .5 .04 .8; drag -.5 0 .3; drag .5 0 .8"
play "start; go -5.13 5.16; until 2; wait 3; spit .5; on 35500 .4 0 0 .05; wait .2; click; wait .8; to -4.45 .75 4.65 .4; wait .2; down; wait .2; $SHAVE; up; wait 1; to -4.45 .75 4.65 .4; down; wait .2; $SHAVE; up; wait 1; to -4.80 .3 4.72 .4; wait .2; click; wait 1.2; go 0.95 -1.05; on flatbread .4; wait .2; click; wait .8; go -5.13 5.16; to -4.70 .36 4.88 .4; wait .4; click; wait 1.6; go 1.52 3.40; on pickle_bowl .4; wait .3; click; wait .8; to 2.3 .62 3.9 .3; wait .2; down; wait 2.2; up; wait .6; aside 1; until 3; wait 9; shaved; wait 5" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait 1; go 4.30 5.92; wait 2; on 35501 .4 0 0 .05; wait .2; click; wait .8; to 4.82 1.28 6.06 .4; wait .2; down; wait .2; drag 0 .55 .9; drag .04 -.55 .3; drag 0 .55 .9; drag -.08 -.55 .3; drag 0 .55 .9; up; wait .8; to 4.95 .42 5.65 .4; wait .2; click; wait 1.2; to 4.72 .38 6.03 .4; wait .3; click; wait 1; to 4.95 1.1 5.55 .4; until 3; wait 4; aside 0; wait 2; aside 1; wait 3; shaved; wait 4" b &
sleep 0.5
play "wait 32; join 127.0.0.1; until 3; wait 9; shaved; wait 3" c &
wait
grep -hE "SCRIPT ERROR|rpc|push_error|already, now" "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import sys
def table(f):
    rolls, hands = {}, {}
    for l in open(f):
        w = l.split()
        if l.startswith("SHAVED"):
            rolls[int(w[1])] = dict(slices=int(w[3]), cuts=int(w[5]), grams=int(w[7]), pan=int(w[9]), pieces=int(w[11]), at=[float(w[15]), float(w[16])])
        elif l.startswith("HANDFUL"):
            hands[int(w[1])] = (int(w[3]), int(w[5]), [float(x) for x in w[7:10]])
        elif l.startswith("WRAP"):
            hands[int(w[1])] = (int(w[3]), int(w[5]), [float(w[7]), float(w[9]), int(w[11]) + int(w[13])])
    if not rolls: sys.exit("no rolls from " + f + "\n" + open(f).read()[-1500:])
    return rolls, hands
t = [table(f) for f in sys.argv[1:]]
bad = 0
for n, (rolls, hands) in zip("abc", t):
    print(n, rolls, hands)
    for i in rolls:
        a, b = t[0][0][i], rolls[i]
        if a["slices"] != b["slices"] or a["pieces"] != b["pieces"] or a["cuts"] != b["cuts"] or abs(a["grams"] - b["grams"]) > 60 or abs(a["pan"] - b["pan"]) > 6 or abs(a["at"][0] - b["at"][0]) + abs(a["at"][1] - b["at"][1]) > .03:
            bad += 1; print("roll", i, "is different at", n)
    if set(hands) != set(t[0][1]):
        bad += 1; print("other handfuls at", n)
    for i in set(hands) & set(t[0][1]):
        if hands[i][0] != t[0][1][i][0] or max(abs(p - q) for p, q in zip(hands[i][2], t[0][1][i][2])) > .04:
            bad += 1; print("handful", i, "is different at", n)
r = t[0][0]
if abs(r[0]["at"][0] + 9.00) > .03:      # over the bench for the animals, see core/places.gd
    bad += 1; print("the lying roll should be beside the spit")
if not any(h[2][2] > 5 for h in t[0][1].values()):
    bad += 1; print("there should be pickles on the bread")
if r[0]["pieces"] < 8 or r[1]["pieces"] < 4 or len(t[0][1]) < 2:
    bad += 1; print("there should be shaved meat in both pans, one handful and one bread")
sys.exit("The three are different." if bad else 0)
P
r=$?; [ $r -ne 0 ] && tail -n 5 "$T"/?; rm -r "$T"; exit $r
