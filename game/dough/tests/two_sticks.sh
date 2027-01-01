#!/bin/bash
# Three players on this machine, no screen: the first winds a rope of dough round a stick, browns it over the camp fire and plants it there;
# meanwhile the second pinches dumplings into the soup, then goes and turns the planted stick; the third comes last. All three see the same.
#   dough/tests/two_sticks.sh      (needs `godot` on the path; about 60 seconds)
cd "$(dirname "$0")/../.."
export OLD_CAMP=${OLD_CAMP:-whole}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 100 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
WIND="on 7000 .3 0.17 .01 0; wait .4; down; wait .35; drag .12 0 .4; drag .12 0 .4; drag .12 0 .4; up; wait .8"
play "start; wait .5; off trough; rope 4.84 .89 .44 95 .42 90; bit -.33 1.02 -.52 150; brew pot 96 broth 2300; until 2; wait 1.3; go 4.14 0.48; on bread_stick .3 0 0 .05; wait .2; click; wait .9; $WIND; sticks; go 0.12 3.05; wait .3; to 0.0 .30 4.16 .4; wait .3; down; drag .2 0 .5; drag .2 0 .5; drag .2 0 .5; drag .2 0 .5; drag .2 0 .5; drag .2 0 .5; up; wait .3; to .5 .1 3.45 .4; wait .3; click; wait 1.2; sticks; go -.5 1.6; until 3; wait 24.4; sticks; wait 1.5" a &
sleep 0.5
play "wait 5; join 127.0.0.1; until 2; go -.05 -1.1; wait .4; to -.33 1.02 -.52 .3; wait .3; click; wait .9; to 0 1.12 -.22 .4; wait .6; down; wait 1.6; up; wait 1.0; to -.55 1.0 -.55 .3; click; wait 9; sticks; until 3; wait 8; go 0.12 3.05; on 39010 .4 0 0 -.10; wait .4; sticks; both; down; drag .12 0 .4; drag .12 0 .4; drag .12 0 .4; up; wait 14.4; sticks; wait 1.5" b &
sleep 26
play "wait .5; join 127.0.0.1; until 3; wait 2; sticks; wait 20; sticks; wait .5" c &
wait
grep -hE "SCRIPT ERROR|rpc|no line in the larder" "$T/a" "$T/b" "$T/c"
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import json, re, sys
texts = [open(f).read() for f in sys.argv[1:]]
ok = True
def say(what, fine, more=""):
    global ok
    ok &= bool(fine)
    print("%-58s %s %s" % (what, more, "" if fine else "  WRONG"))
a, b, c = ([json.loads(m[1]) for m in re.finditer(r"^STICKS (.*)$", t, re.M)] for t in texts)
if [len(a), len(b), len(c)] != [3, 3, 2]: sys.exit("not everybody got through\n" + "".join(t[-1500:] for t in texts))
S, D = "stick 39010", "dumplings"
say("the rope is round the stick, for the friend too", S in a[0] and S in b[0] and a[0][S][:2] == b[0][S][:2] and not any(k.startswith("dough") for k in b[0]), [a[0].get(S), b[0].get(S)])
say("it stands by the fire for both", a[1][S][5] == 1 and b[0][S][5] == 1)
say("the one who came late sees it stand there, half baked", S in c[0] and c[0][S][5] == 1 and c[0][S][3] > 0.05, c[0].get(S))
say("the dumplings the friend pinched are the same for all", D in b[0] and b[0][D][0] >= 3 and b[0][D][:2] == a[1].get(D, [])[:2] == c[0].get(D, [])[:2], [x[-1].get(D) for x in (a, b, c)])
x, y, z = (w[-1].get(S) for w in (a, b, c))
say("in the end the bread is as brown for all three", x and y and z and all(abs(p - q) < .07 for w in (y, z) for p, q in zip(x, w)), [x, y, z])
say("the friend turned it where it stands", abs(b[1][S][7] - b[2][S][7]) > .5 and all(abs(w[-1][S][7] - b[2][S][7]) < .05 for w in (a, c)), [b[1][S][7], b[2][S][7]])
x, y, z = (w[-1].get(D) for w in (a, b, c))
say("and the dumplings as done, and up at the top", x and y and z and x[2] == y[2] == z[2] == x[0] and max(x[3], y[3], z[3]) - min(x[3], y[3], z[3]) < .07, [x, y, z])
sys.exit(0 if ok else "They don't see the same.")
P
r=$?; [ -n "$KEEP" ] && cp "$T/a" "$T/b" "$T/c" "$KEEP"; rm -r "$T"; exit $r
