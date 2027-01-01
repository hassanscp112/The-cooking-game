#!/bin/bash
# Three players on this machine, no screen: the first folds a sheet of dough twice and slices half of it, the second sees that and slices the
# rest, the third comes then and sees the ribbons; the second shakes them up, and in the end all three see the same bundles of noodles.
#   dough/tests/two_noodles.sh      (needs `godot` on the path; about 50 seconds)
cd "$(dirname "$0")/../.."
export OLD_CAMP=${OLD_CAMP:-whole}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 90 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
FOLD="on 7000 .3; down; wait .4; drag 0 -.30 .6; drag 0 .20 .35; drag 0 .30 .4; up; wait 1.0"
SLICE="drag .15 0 .5; drag -.15 0 .5; drag .15 0 .5; drag -.15 0 .5"
SHAKE="drag .12 0.05 .3; drag -.12 0.05 .3; drag .12 -0.05 .3; drag -.12 -0.05 .3"
play "start; wait .5; off trough; sheet 4.84 .89 .48 420 .16; until 2; wait 1.3; go 4.14 0.48; $FOLD; $FOLD; doughs; go -.7 -1.1; on knife .3; click; wait .9; go 4.14 0.48; on 7000 .3; wait .3; down; wait .2; $SLICE; drag .10 0 .4; ribbons; up; wait 2; ribbons; doughs; to 9 1.2 -.42 .3; go 3.82 1.5; until 3; wait 17; ribbons; wait 1.5" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; go 3.62 -0.3; wait 7.1; doughs; wait 7.0; ribbons; wait 1.6; ribbons; doughs; until 3; wait 4; go 4.14 0.48; to 4.84 .89 0.54 .3; wait .3; down; wait .2; $SHAKE; $SHAKE; $SHAKE; up; wait 2.5; ribbons; wait 5" b &
sleep 21
play "wait .5; join 127.0.0.1; until 3; wait 2; ribbons; doughs; wait 15; ribbons; wait .5" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b" "$T/c"
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import re, sys
texts = [open(f).read() for f in sys.argv[1:]]
ok = True
def say(what, fine, more=""):
    global ok
    ok &= bool(fine)
    print("%-52s %s %s" % (what, more, "" if fine else "  WRONG"))
def cuts(t): return [dict(id=m[1], of=int(m[2]), cuts=int(m[3]), g=float(m[4])) for m in re.finditer(r"^RIBBONS (\d+) of (\d+) cuts (\d+) loose [\d.]+ g ([\d.]+)", t, re.M)]
def nest(t): return [dict(id=m[1], count=int(m[2]), g=float(m[3])) for m in re.finditer(r"^BUNDLE (\d+) count (\d+) long [\d.]+ g ([\d.]+)", t, re.M)]
def dough(t): return [dict(g=float(m[1]), r=float(m[2])) for m in re.finditer(r"^DOUGH 7000 .*? g (\d+) r ([\d.]+)", t, re.M)]
a, b, c = map(cuts, texts)
if len(a) < 2 or not b or not c: sys.exit("no strips\n" + "".join(t[-1200:] for t in texts))
x, y, z = map(dough, texts)
say("both see the sheet folded twice", x and y and abs(x[0]["r"] - y[0]["r"]) < .004 and x[0]["r"] < .11, [x[:1], y[:1]])
say("the friend sees as many strips when the knife is out", b[-1] == a[1] and a[1]["of"] == 0 and a[1]["cuts"] > 5, [a[1], b[-1]])
say("and the same rest of the sheet", abs(x[1]["g"] - y[-1]["g"]) < 1 and abs(x[1]["r"] - y[-1]["r"]) < .004 and abs(x[1]["g"] + a[1]["g"] - 420) < 3, [x[1], y[-1]])
say("so does the third one, who came late", c[0] == a[1] and abs(z[0]["g"] - x[1]["g"]) < 1, [c[0], z[0]])
p, q, r = map(nest, texts)
say("the friend shook them up: one bundle, the same for all", len(p) == 1 and p == q == r and p[0]["count"] == a[1]["cuts"] and abs(p[0]["g"] - a[1]["g"]) < .2, [p, q, r])
sys.exit(0 if ok else "They don't see the same.")
P
r=$?; [ -n "$KEEP" ] && cp "$T/a" "$T/b" "$T/c" "$KEEP"; rm -r "$T"; exit $r
