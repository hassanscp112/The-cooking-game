#!/bin/bash
# Four players on this machine, no screen: the second cuts slits into a raw loaf, the first carries it and two buns into the hot oven on the peel and
# out again when they are done, the second slices the loaf. The third joins while they bake, the fourth when the loaf is sliced. All see the same.
#   dough/tests/two_loaves.sh      (needs `godot` on the path; about 130 seconds)
cd "$(dirname "$0")/../.."
export OLD_CAMP=${OLD_CAMP:-whole}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 200 godot --headless --max-fps 60 res://dough/tests/bread_try.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
S="down; wait .12; drag .10 .12 .45; up; wait .3"
play "start; wait .5; oven .9 .9; off trough; off cloth; off dough; raw 4.74 .60 420 .20 90; raw 4.68 .24 80 0; raw 4.78 .24 80 0; until 2; meet scored 2; loaves; peel; go 4.14 0.48; on 7002 .4; wait .3; click; wait 1.4; on 7000 .5; wait .3; click; wait 1.5; both; go 3.8 4.01; ospot .16 .02 0 .3; wait .5; click; wait 1.7; meet in 2; until 3; wait 55; loaves; meet hot 3; ospot .16 .04 -.02 .3; wait .3; both; click; wait 1.5; go 4.14 0.48; to 4.72 .89 0.5 .3; wait .4; both; click; wait 1.6; go 3.82 1.5; meet out 3; meet cut 3; wait 1; loaves; until 4; meet last 4; loaves; meet end 4" a &
sleep 0.5
play "wait 5; join 127.0.0.1; until 2; oven .9 .9; wait 1; go .45 -1.1; wait .4; on knife .3; wait .3; click; wait 1; both; go 4.14 0.6; on 7000 .3 -.060 .045 -.02; wait .3; $S; on 7000 .3 .0 .045 -.02; $S; on 7000 .3 .060 .045 -.02; $S; wait .4; meet scored 2; wait .3; loaves; go 3.72 1.3; meet in 2; meet hot 3; loaves; meet out 3; wait .5; loaves; go 4.14 0.48; on big .4; wait .4; both; down; wait .2; drag .13 0 .4; drag -.13 0 .4; drag .13 0 .4; drag -.13 0 .4; drag .13 0 .4; drag -.13 0 .4; up; wait 1; meet cut 3; wait 1; loaves; until 4; meet last 4; loaves; meet end 4" b &
while ! ls "$T"/meet_in_* > /dev/null 2>&1; do sleep .3; jobs %1 > /dev/null 2>&1 || break; done
play "wait .5; join 127.0.0.1; until 3; oven .9 .9; wait 2; meet hot 3; loaves; meet out 3; meet cut 3; wait 1; loaves; until 4; meet last 4; loaves; meet end 4" c &
while ! ls "$T"/meet_cut_* > /dev/null 2>&1; do sleep .3; jobs %1 > /dev/null 2>&1 || break; done
play "wait .5; join 127.0.0.1; until 4; wait 3; meet last 4; loaves; meet end 4" d &
wait
grep -hE "SCRIPT ERROR|rpc|no line in the larder" "$T/a" "$T/b" "$T/c" "$T/d"
python3 - "$T/a" "$T/b" "$T/c" "$T/d" <<'P'
import json, re, sys
texts = [open(f).read() for f in sys.argv[1:]]
ok = True
def say(what, fine, more=""):
    global ok
    ok &= bool(fine)
    print("%-58s %s %s" % (what, more, "" if fine else "  WRONG"))
a, b, c, d = ([json.loads(m[1]) for m in re.finditer(r"^LOAVES (.*)$", t, re.M)] for t in texts)
if [len(a), len(b), len(c), len(d)] != [4, 5, 3, 1]: sys.exit("not everybody got through %s\n" % [len(x) for x in (a, b, c, d)] + "".join(t[-1500:] for t in texts))
def same(x, y, keys, off):
    return all(k in x and k in y and all(abs(p - q) <= o for p, q, o in zip(x[k], y[k], off)) for k in keys)
raw = [k for k in a[0] if k.startswith("slits")]
say("three slits, for the friend too", len(raw) == 3 and max(a[0][k][0] for k in raw) == 3 and all(a[0][k] == b[0][k] for k in raw), [a[0], b[0]])
hot = [k for k in a[1] if k.startswith("loaf") or k.startswith("raw")]
say("all three bake", len(hot) == 3 and any(k.startswith("loaf") for k in hot), hot)
near = lambda k: [.002, 1, .08, .08, .03, .03] if k.startswith("loaf") else [.08, .08, 0]
say("as far for the friend and for the one who came late", all(same(a[1], w, [k], near(k)) for k in hot for w in (b[1], c[0])), [a[1], b[1], c[0]])
cut = [k for k in a[2] if k.startswith("loaf")]
say("sliced", len(cut) > 4, len(cut))
say("the same pieces for three", all(set(w) == set(a[2]) and same(a[2], w, cut, [.002, 1, .08, .08, .03, .03]) for w in (b[3], c[1])), [a[2], b[3], c[1]])
say("and for the one who came last", set(d[0]) == set(a[3]) and same(a[3], d[0], cut, [.002, 1, .08, .08, .03, .03]), [a[3], d[0]])
sys.exit(0 if ok else "They don't see the same.")
P
r=$?; [ -n "$KEEP" ] && cp "$T/a" "$T/b" "$T/c" "$T/d" "$KEEP"; rm -r "$T"; exit $r
