#!/bin/bash
# Two players at one pot, no screen: potato, carrot and meat that have cooked far too long fall apart where the first one stirs, an egg
# stays whole and another becomes ribbons, cream splits, the broth has boiled white, black flakes come off the bottom. The other one looks on and stirs, too.
# A third comes at the end. Then all three must have the same.      tests/stew_two.sh      (about 60 seconds, needs the port for itself)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
END=$(($(date +%s) + 54))
play() { timeout 95 godot --headless --max-fps 60 res://tests/soup_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; soak pot 99999; season pot water 1500; season pot broth 1400; season pot cream 300; heat pot 97; until 2; wait .5; egg pot 0.05 0.03; drop potato 3; drop carrot 3; drop meat 4; wait 5; gone_on potato 1.7; gone_on carrot 1.9; gone_on meat 1.8; gone_on soft_egg 1.0; egg pot -.05 0; wait .5; swirl pot 6; season pot ~sour 60; season pot ~creamy 700; stuck pot .95; swirl pot 5; soup $END; wait 1.5" a &
sleep 1
play "wait 3; join 127.0.0.1; until 2; wait 16; egg pot 0.0 -0.03; soup $END; wait .5" b &
sleep 0.5
play "wait 30; join 127.0.0.1; until 3; wait 1; soup $END; wait .3" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import sys
def soup(f):
    l = [x for x in open(f) if x.startswith("SOUP")]
    if not l: sys.exit("no soup from " + f + "\n" + open(f).read()[-1500:])
    return {v.split(":")[0]: dict([("heat", v.split(":")[2])] + [x.split("=") for x in v.split(":")[3:]]) for v in l[0].split()[1:]}
a, b, c = [soup(f) for f in sys.argv[1:]]
far = 0
for other in b, c:
    for k in a:
        for x, y in (a[k], other[k]), (other[k], a[k]):                # a last millilitre may be gone at one table and not yet at the other
            for p in set(x) - set(y):
                if not p.startswith("in_") and float(x[p]) < 6: y[p] = "0"
        if set(a[k]) != set(other[k]): sys.exit("not the same things in vessel %s: %s" % (k, sorted(set(a[k]) ^ set(other[k]))))
        far = max([far] + [abs(float(a[k][p]) - float(other[k][p])) / max(1.0, float(a[k][p]) / 6000) for p in a[k] if p != "heat"])      # the big one steams off six at a time
pot = max(a.values(), key=lambda v: float(v.get("%potato", 0)))
print("in the pot:", " ".join("%s %s," % x for x in pot.items()))
print("at most %.1f apart (millilitres, pieces, or hundredths of done)" % far)
all_in = all(any(k.startswith(n) for k in pot) for n in ("~creamy", "%egg_white", "%cream", "%potato", "%carrot", "%burnt", "in_soft_egg", "in_potato"))
sys.exit(0 if far < 15 and all_in else "The soups are different, or something never went in.")
P
r=$?; rm -r "$T"; exit $r
