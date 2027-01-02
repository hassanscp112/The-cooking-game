#!/bin/bash
# Two players at one pot, no screen: one pours cream in, drops beetroot in and ladles soup into a bowl, the other comes later, throws an onion in and
# pours cream. Both cut something up and cook it. The first fetches a bucket of water from the stream and pours some of it into the
# big pot, and ladles some of the cut pieces into a bowl. The other empties the jug on the ground and dips it into the big pot, and empties half of that again. The first pours lentils into the pot. Both season it, and the host lets something drink from it. A third looks in at the end. Then all three must have the same
# in every vessel and the same pieces, equally done and swimming in the same one.      tests/soup_two.sh      (about 80 seconds, needs the port for itself. KEEP=DIR: keeps what they said when it goes wrong)
# The second comes when the first has put the jug down: before that the first would hand it to them, for that is where they stand.
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
export OLD_TABLE=1             # this is about liquids, not about where things stand now
T=$(mktemp -d)
END=$(($(date +%s) + 76))      # everybody says at this moment what is in their pots. Who is late has boiled it longer
play() { timeout 115 godot --headless --max-fps 60 res://tests/soup_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; broth; season jug#1 water 3000; ladle; go 0 -1.05; on jug#1 .3 0 .1 0; click; wait .6; on pot .3 0 .14 0; down; wait .4; drag 0 .42 .5; wait .8; drag 0 -.6 .3; up; wait .3; to -.2 1 .45 .3; click; wait .5; meet poured 2; until 2; wait .5; drop mushroom 6; drop beetroot 4; season pot ~sweet 12; heap pot lentils 150 1; wait .3; on ladle .3 0 .25 .237; click; wait .6; on pot .3 0 .14 0; down; wait .4; stir 2 1.5; up; wait .6; on bowl#1 .3 0 .05 0; down; wait .4; drag 0 .5 .6; wait 2.2; up; print A; to -.35 .93 -.3 .3; click; wait .5; go -1.45 -9.35; on bucket .5 0 .1 0; wait .2; click; wait .9; where BUCKET; to -1.95 .3 -10.1 .5; wait .2; click; wait 3; go 0 3.0; wait .4; on cauldron .5 0 .3 0; wait .3; down; wait .5; drag 0 .28 .5; wait .5; drag 0 -.6 .3; up; soak pot 400; soup $END; wait 1.5" a &
sleep 1
play "meet poured 2; join 127.0.0.1; until 2; wait 1.5; on onion#1 .3; click; wait .6; on pot .3 0 .14 0; click; wait .4; on jug .3 0 .1 0; click; wait .6; on pot .3 0 .14 0; down; wait .4; drag 0 .42 .5; wait .8; drag 0 -.6 .3; up; wait .5; wait 3; drop meat 4; season pot ~salt 40; go 2.6 1.4; wait .3; to 3.2 .05 1.9 .3; wait .2; down; wait 3.4; up; brews; go -.7 3.2; wait .4; on cauldron .3 0 .3 0; wait .2; click; wait 3.4; brews; go -2.6 1.4; wait .3; to -3.2 .05 1.9 .3; wait .2; down; wait 1.5; up; soup $END; wait .5" b &
sleep 0.5
play "wait 39; join 127.0.0.1; until 3; wait 1; soup $END; wait .3" c &
wait
grep -H LATE "$T"/?
grep -hE -B1 "SCRIPT ERROR|rpc" "$T"/? | sort | uniq -c | sort -rn | head -12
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
        if set(a[k]) != set(other[k]): sys.exit("not the same things in vessel %s: %s" % (k, sorted(set(a[k]) ^ set(other[k]))))
        for p in a[k]:
            if p == "heat": continue
            d = abs(float(a[k][p]) - float(other[k][p])) / max(1.0, float(a[k][p]) / 6000)                  # the big one steams off six at a time
            if d > 6: print("  %s in %s: %s, and %s with %s" % (p, k, a[k][p], other[k][p], "the second" if other is b else "the third"))
            far = max(far, d)
pot = max(a.values(), key=lambda v: float(v.get("beetroot", 0)) if float(v.get("broth", 0)) > 3000 else 0)      # not the jug, not the big one
print("in the pot:", " ".join("%s %s," % x for x in pot.items()))
print("at most %.1f apart (millilitres, pieces, or hundredths of done)" % far)
all_in = all(any(k.startswith(n) for k in pot) for n in ("cream", "beetroot", "%lentils", "%lentils.w", "onion", "meat14", "mushroom7", "~salt", "~sweet"))
big = a["39803"]                  # over the cooks' fire. The travelers' one has a number of its own
print("in the big pot:", " ".join("%s %s," % x for x in big.items()))
bowl = [k[3:] for v in a.values() if float(v.get("broth", 0)) < 1000 for k in v if k.startswith("in_")]
print("ladled into a bowl:", bowl, "and broth:", [v["broth"] for v in a.values() if 5 < float(v.get("broth", 0)) < 1000])
full = [v for v in a.values() if 60 < float(v.get("broth", 0)) < 500 and v is not pot]      # one ladle in the bowl. Whether a piece came along is luck
all_in = all_in and len(full) > 0 and float(big.get("water", 0)) > 200
jug = [x.split() for x in open(sys.argv[2]) if x.startswith("BREW") and " jug " in x]
jug = [float(x[3]) for x in jug if x[1] == jug[0][1]]
print("the other's jug, emptied and dipped into the big pot:", jug)
all_in = all_in and len(jug) == 2 and jug[0] < 5 and jug[1] > 2000
names = ("cream", "beetroot", "%lentils", "%lentils.w", "onion", "meat14", "mushroom7", "~salt", "~sweet")
if not all_in: print(next((x.strip() for x in open(sys.argv[1]) if x.startswith("WHERE BUCKET")), ""), "(should have the bucket by then)")
if not all_in: print("missing:", [n for n in names if not any(k.startswith(n) for k in pot)], "full bowls", len(full), "water in the big one", big.get("water", 0))
sys.exit(0 if far < 15 and all_in else "The soups are different, or something never went in.")
P
r=$?; [ $r = 0 ] || [ -z "$KEEP" ] || cp -r "$T" "$KEEP"; rm -r "$T"; exit $r
