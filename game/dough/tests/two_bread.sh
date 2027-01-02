#!/bin/bash
# Three players on this machine, no screen: the first whirls a sheet of dough on two fists and lays it on hot iron, the second watches and then
# turns the bread over, the third comes when it is nearly done. In the end all three see the same bread.
#   dough/tests/two_bread.sh      (needs `godot` on the path; about 45 seconds)
cd "$(dirname "$0")/../.."
export OLD_CAMP=${OLD_CAMP:-whole}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
export OLD_TABLE=1        # the places on the table of version 0.11
T=$(mktemp -d)
play() { timeout 120 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
HOT="coals settled; iron 0.85"
play "start; wait .5; lay 36101 0.2 1.0 0.3; sheet 4.84 .89 .48 210 .095; meet made 1; until 2; meet in 2; wait 1; go 4.14 0.48; to 4.84 .92 0.48 .3; click; wait .9; to 9 1.45 -.42 .5; wait .1; down; wait .4; circle 6 .75; circle 6 .75; circle 6 .75; meet whirl 2; doughs; circle 6 .75; circle 6 .75; circle 6 .75; up; wait 2; meet lies 2; doughs; wait 3; $HOT; go .80 -1.12; to 1.0 1.215 -.485 .4; click; meet iron 2; wait 6.6; baked; meet turned 2; baked; until 3; wait 6; baked; wait 2.0" a &
sleep 0.5
play "once made 1; join 127.0.0.1; until 2; lay 36101 0.2 1.0 0.3; wait .4; go 1.27 -1.12; meet in 2; meet whirl 2; doughs; meet lies 2; doughs; wait 2.4; $HOT; meet iron 2; wait 6.6; baked; to 1.02 1.122 -.44 .4; wait .3; down; wait .2; drag 0 -.05 .25; drag 0 -.16 .5; up; wait 2.9; meet turned 2; baked; until 3; wait 6; baked; wait 1" b &
play "once turned 2; join 127.0.0.1; until 3; wait 6; baked; wait .5" c &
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
def dough(t): return [dict(r=float(m[1]), whirl=float(m[2]), fists=float(m[3])) for m in re.finditer(r"^DOUGH 7\d+ .*? r ([\d.]+) .*? whirl ([-\d.]+) fists ([\d.]+)", t, re.M)]
def bread(t): return [dict(id=m[1], turned=float(m[2]), done=float(m[3]), brown=float(m[4]), black=float(m[5])) for m in re.finditer(r"^BREAD (\d+) .*? turned ([\d.]+) turning [-\d.]+ \(([\d.]+), ([\d.]+), ([\d.]+)\)", t, re.M)]
a, b = dough(texts[0]), dough(texts[1])
if len(a) != 2 or len(b) != 2: sys.exit("no sheets\n" + texts[0][-1500:] + texts[1][-1500:])
say("the friend sees it whirl on two fists", abs(b[0]["whirl"]) > 3 and b[0]["fists"] > 0, [a[0], b[0]])
say("and then lie in one hand again, as wide", b[1]["fists"] == 0 and abs(a[1]["r"] - b[1]["r"]) < .003 and a[1]["r"] > .11, [a[1], b[1]])
x, y, z = map(bread, texts)
if len(x) != 3 or len(y) != 3 or len(z) != 1: sys.exit("no breads %s %s %s\n" % (x, y, z) + texts[2][-1500:])
def same(p, q): return p["id"] == q["id"] and p["turned"] == q["turned"] and all(abs(p[k] - q[k]) < .16 for k in ["done", "brown", "black"])
say("the same bread on the iron", same(x[0], y[0]) and x[0]["turned"] == 0, [x[0], y[0]])
say("the friend turned it, both see it", same(x[1], y[1]) and x[1]["turned"] == 1, [x[1], y[1]])
say("the third one, who came late, sees it too", same(x[2], z[0]) and same(y[2], z[0]), [x[2], y[2], z[0]])
sys.exit(0 if ok else "They don't see the same.")
P
r=$?; [ -n "$KEEP" ] && cp "$T/a" "$T/b" "$T/c" "$KEEP"; rm -r "$T"; exit $r
