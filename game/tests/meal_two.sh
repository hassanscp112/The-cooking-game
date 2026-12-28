#!/bin/bash
# One soup from three cooks, all by hand, no screen. The first one has a mouse: a tomato and a marrow bone off the wagon into the pot, then salt.
# The second one has only a finger: a scoop of lentils out of its sack, and garlic. They cook, the first one stirs, the second one tastes with
# the spoon. The third one comes late, throws a potato in and fills a bowl. Then all three must have the same soup, the same pieces,
# and the same opinion of it.      tests/meal_two.sh      (about 80 seconds, needs the port for itself)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
END=$(($(date +%s) + 72))
play() { timeout 100 godot --headless --max-fps 60 res://tests/soup_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
POT="go 0 -1.05; on pot .3 0 .14 0"
tap() { echo "touch_on 1 $1 $2; wait .08; lift_finger 1"; }
# mouse
play "start; heat pot 98; until 2; wait 1;
	go -3.89 -0.34; on tomato .3 0 .03 0; click; wait .6; $POT; click; wait 1; go -3.89 -0.34; on bone .3; click; wait .6; $POT; click; wait 1;
	on salt_cellar .3 0 .03 0; click; wait .7; on pot .3 0 .14 0; both salts; down; wait 9.5; up; wait .3; to .1 1 -.58 .3; click; wait .8; both 1; go -1.1 -1.05;
	until 3; gone_on tomato .9; gone_on bone .9; wait 9; swirl pot 5; soup $END; dish pot; faces end; wait 2" a &
sleep 1
# finger
play "wait 2; join 127.0.0.1; until 2; phone; wait .5;
	go -3.89 -1.17; on sack_scoop .3 0 .03 0; $(tap sack_scoop "0 .03 0"); wait 1; on lentil_sack .3 0 .15 0; $(tap lentil_sack "0 .15 0"); wait 1.4; both 2; go .15 1.1; on pot .3 0 .14 0; $(tap pot "0 .12 0"); wait 2.6; both 3;
	go -3.89 -1.17; on sack_scoop .1 0 .03 0; to -4.64 .5 -1.52 .3; finger_at 1 -4.64 .5 -1.52; wait .08; lift_finger 1; wait .8;
	go -3.89 -0.12; on garlic .3; $(tap garlic "0 .02 0"); wait .8; both 4; go .15 1.1; on pot .3 0 .14 0; $(tap pot "0 .14 0"); wait 1.2; both 5;
	until 3; wait 14; go -.05 -1.05; on tasting_spoon .3; both spoon; $(tap tasting_spoon "0 0 0"); wait 1; both tastes; on pot .3 0 .12 0; $(tap pot "0 .12 0"); wait 2.4; faces tasted; soup $END; dish pot; wait 1" b &
sleep 0.5
# late
play "wait 34; join 127.0.0.1; until 3; wait 1; go -4.54 1.43; on potato .3; click; wait .7; both 6; go .15 1.1; on pot .3 0 .14 0; click; wait 1.2; both 7; soup $END; dish pot; wait .5" c &
wait
grep -hE -A1 "SCRIPT ERROR|rpc" "$T"/? | sort | uniq -c | sort -rn | head -12
for f in a b c; do echo "== $f"; grep -E "^HANDS|^FACES|^SAY|^DISH" "$T/$f" | cut -c1-260; done
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import sys, re
def soup(f):
    l = [x for x in open(f) if x.startswith("SOUP")]
    if not l: sys.exit("no soup from " + f + "\n" + open(f).read()[-1500:])
    return {v.split(":")[0]: dict([("heat", v.split(":")[2])] + [x.split("=") for x in v.split(":")[3:]]) for v in l[0].split()[1:]}
def says(f): return [re.sub(r"\d+ g, .*", "", x) for x in open(f) if x.startswith("SAY dish")]
all3 = [soup(f) for f in sys.argv[1:]]
a = all3[0]; far = 0; bad = 0
for other in all3[1:]:
    for k in a:
        for x, y in (a[k], other[k]), (other[k], a[k]):            # a last millilitre may be gone at one table and not yet at the other
            for p in set(x) - set(y):
                if not p.startswith("in_") and float(x[p]) < 6: y[p] = "0"
        if set(a[k]) != set(other[k]): bad = 1; print("not the same things in vessel %s: %s" % (k, sorted(set(a[k]) ^ set(other[k])))); continue
        far = max([far] + [abs(float(a[k][p]) - float(other[k][p])) / max(1.0, float(a[k][p]) / 6000) for p in a[k] if p != "heat"])      # the big one steams off six at a time
pot = max(a.values(), key=lambda v: float(v.get("%lentils", 0)))
print("in the pot:", " ".join("%s %s," % x for x in pot.items()))
print("at most %.1f apart (millilitres, pieces, or hundredths of done)" % far)
for w in ["tomato", "bone", "garlic", "%lentils", "~salt"]:
    if float(pot.get(w, 0)) <= 0: bad = 1; print("no", w, "in the pot")
words = {s.split()[4] for f in sys.argv[1:] for s in says(f)}
if len(words) != 1: bad = 1; print("they don't agree:", words)
if "good" not in words: bad = 1; print("and it should be good")
if not re.search(r'FACES tasted spoon \["\w+:', open(sys.argv[2]).read()): bad = 1; print("the finger did not taste")
print("fine" if not bad and far < 15 else "They do not have the same.")
sys.exit(bad or far >= 15)
P
r=$?; [ "$KEEP" ] && cp "$T"/? "$KEEP"/; rm -r "$T"; exit $r
