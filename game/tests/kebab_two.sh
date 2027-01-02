#!/bin/bash
# Two cooks make kebab, no screen: one pulls a done kebab off its iron into a bread, folds it when the other one has strewn
# sumac over the meat in it, and fans the coals, both side by side at the manqal. The other one has kneaded meat before, squashed it on to an iron, laid that over the coals and turned it, and
# serves the bread at last. A third comes when it is all done. Then all three must have the same meat everywhere.
#      tests/kebab_two.sh      (about 70 seconds, needs the port for itself)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
END=$(($(date +%s) + 69))
BREAD=0; [ -e dough/flatbread.gd ] && BREAD=1
play() { timeout 85 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
pull="" fold="" strew="" serve=""
if [ $BREAD = 1 ]; then
	pull="on 36002; wait .3; click; wait .9; on flatbread#1; wait .3; down; wait .5; drag .22 0 .35; wait .05; drag .25 0 .3; up; wait .6; pto manqal -.2 .93 -.05; click; wait .8"
	fold="on flatbread#1; wait .2; down; wait .1; drag 0 -.12 .3; wait .5; drag 0 -.4 .5; wait .3; up; wait .5"
	strew="pgo manqal -.55 -.66; on sumac_bowl; wait .3; click; wait .7; on kebab; wait .3; down; wait .6; drag .02 .04 .5; drag -.02 -.04 .5; up; wait .4; pto manqal -1.15 .92 .175; click; wait .8"
	serve="pgo manqal -.55 -.66; on flatbread#1; click; wait .9; go -.1 1.45; to -.1 .92 .47; wait .3; click; wait 1"
fi
play "start; coals settled; kebab 2 40; basin 900 0.4 0.5; mince 0 0.05 lamb 300 tail_fat 100; $([ $BREAD = 1 ] && echo "pnew flatbread manqal -.98 .925 -.03 30;") until 2; wait .5; pgo manqal -.42 -.66; wait .2; $pull; pgo manqal .45 -.66; wait 15; pgo manqal -.42 -.66; $fold; pgo manqal .45 -.66; wait 4; on fan; click; wait .8; pto manqal .2 .90 0; wait .2; down; drag 0 -.15 .15; drag 0 .15 .15; drag 0 -.15 .15; drag 0 .15 .15; drag 0 -.15 .15; drag 0 .15 .15; up; meat; meat $END; wait 2" a &
sleep 1
play "wait 3; join 127.0.0.1; until 2; wait .3; pgo block; on basin; wait .3; down; wait .35; drag 0 -.11 .5; drag 0 .12 .45; wait .3; drag 0 -.11 .5; drag 0 .12 .45; wait .3; drag 0 -.11 .5; drag 0 .12 .45; wait .3; drag 0 -.11 .5; drag 0 .12 .45; wait .3; up; wait .6; meat; on 36023; click; wait .8; on basin; wait .2; down; wait .9; drag -.17 0 .5; drag .34 0 .7; drag -.34 0 .7; drag .34 0 .7; drag -.34 0 .7; drag .34 0 .7; drag -.34 0 .7; drag .34 0 .7; up; wait .8; meat; pgo manqal -.05 -.66; pto manqal -.13 .93 -.05; wait .3; click; wait .8; $strew; pgo manqal -.05 -.66; on 36023; wait .3; down; wait .7; up; go 1.5 .2; wait 5; $serve; meat; meat $END; wait 1.5" b &
sleep 0.5
play "wait 40; join 127.0.0.1; until 3; meat $END; wait .5" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T"/?
[ -n "$KEEP" ] && cp "$T"/? "$KEEP"
python3 - $BREAD "$T/a" "$T/b" "$T/c" <<'P'
import json, sys
def read(f):
    text = open(f).read()
    l = [x for x in text.split("\n") if x.startswith("MEAT ")]
    if not l: sys.exit("nothing from " + f + "\n" + text[-1500:])
    return json.loads(l[-1][5:])
all_of = [read(f) for f in sys.argv[2:]]
MAY = dict(grams=0.6, shape=1.5, brown=0.05, done=0.08, squeezed=9999, salt=0.05, dust=0.02, mixed=0.03, worked=0.03, fine=0.03, high=0.6, wide=0.8, shut=0.02, rolled=0.02, open=0.004, x=0.02, z=0.02, hot=0.03)
a, bad = all_of[0], []
for name, b in zip("bc", all_of[1:]):
    if set(a) != set(b): bad.append("%s has other things: %s" % (name, set(a) ^ set(b)))
    for k in set(a) & set(b):
        for v in set(a[k]) | set(b[k]):
            x, y = a[k].get(v, -99), b[k].get(v, -99)
            if abs(x - y) > MAY.get(v, 0): bad.append("%s: %s %s is %.3f, the host has %.3f" % (name, k, v, y, x))
for k in sorted(a): print(k, {v: round(x, 2) for v, x in a[k].items()})
print("\n".join(bad) or "all three have the same")
irons = [v for k, v in a.items() if k.startswith("skewer") and v.get("grams", 0) > 120 and v["slot"] >= 0]
if len(irons) < 2: bad.append("no new skewer lies on the coals")
if sys.argv[1] == "1":
    breads = [v for k, v in a.items() if k.startswith("bread")]
    meat = [v for k, v in a.items() if k.startswith("kebab")]
    if not (breads and breads[0]["holds"] and breads[0]["shut"] == 1 and breads[0]["rolled"] == 1): bad.append("the bread isn't folded round the meat")
    if not (breads and breads[0]["z"] > 0.2): bad.append("nobody served the bread")
    if not (meat and meat[0]["dust"] > 0): bad.append("no sumac on the meat")
print("\n".join(bad))
sys.exit(1 if bad else 0)
P
r=$?; rm -r "$T"; exit $r
