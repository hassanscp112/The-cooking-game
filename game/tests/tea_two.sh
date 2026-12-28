#!/bin/bash
# Two players at the tea corner, no screen: the host strews leaves into the small pot and fetches it, the other strews sugar into two glasses.
# The host pours three of them, the other carries the kettle and thins one. A third comes when it is all done. Then all three must have the
# same in every vessel, and the same sugar on the bottoms.      tests/tea_two.sh      (about 40 seconds, needs the port for itself)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
END=$(($(date +%s) + 50))
play() { timeout 60 godot --headless --max-fps 60 res://tests/soup_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; brew quri 93 water 360; until 2; wait .5; go -2.05 -.25; wait .3; on tea_tin .4 0 .03 0; click; wait .6; on quri .4 0 .08 0; down; wait 2.6; up; wait .6; to -1.62 1.0 -.475 .4; click; wait 6; on quri .4 0 .05 0; click; wait .6; on glass#1 .4 0 .05 0; down; wait .8; drag 0 -.3 .4; wait .5; drag .17 0 .25; wait .9; drag .17 0 .25; wait .9; up; wait .8; tea; to -1.60 1.068 -.29 .5; soup $END; tea; wait 2" a &
sleep 1
play "wait 3; join 127.0.0.1; until 2; wait .3; go -2.05 .28; wait .3; on sugar_bowl .4 0 .03 0; click; wait .6; on glass#3 .4 0 .05 0; down; wait 1.3; drag .17 0 .25; wait 1.0; up; wait .6; tea; soup $END; tea; wait 1.5" b &
sleep 0.5
play "wait 29; join 127.0.0.1; until 3; soup $END; tea; wait .3" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import re, sys
def read(f):
    text = open(f).read()
    l = [x for x in text.split("\n") if x.startswith("SOUP")]
    t = [x for x in text.split("\n") if x.startswith("TEA")]
    if not l or not t: sys.exit("nothing from " + f + "\n" + text[-1500:])
    soup = {v.split(":")[0]: {x.split("=")[0]: float(x.split("=")[1]) for x in v.split(":")[3:]} for v in l[-1].split()[1:]}
    sugar = {int(a): float(b) for a, b in re.findall(r"(\d+): ([\d.]+)", t[-1].split("sugar")[1])}
    return soup, sugar
all_of = [read(f) for f in sys.argv[1:]]
(a, sa) = all_of[0]
far = near = 0
for (b, sb) in all_of[1:]:
    for k in a:
        for p in set(a[k]) | set(b.get(k, {})):
            far = max(far, abs(a[k].get(p, 0) - b.get(k, {}).get(p, 0)) / max(1.0, a[k].get(p, 0) / 1000))      # the big pots steam off six at a time
    for k in set(sa) | set(sb):
        near = max(near, abs(sa.get(k, 0) - sb.get(k, 0)))
tea = [v for v in a.values() if v.get("tea", 0) > 5]
print("vessels with tea in them:", tea)
print("sugar on the bottom:", sa)
print("at most %.1f ml and %.2f g apart" % (far, near))
sweet = sum(v.get("~sweet", 0) for v in a.values()) / 0.5 + sum(sa.values())
print("sugar in all: %.1f g" % sweet)
sys.exit(0 if far < 9 and near < 0.6 and len(tea) >= 3 and sweet > 4 else "The tea corners are different, or something never went in.")
P
r=$?; rm -r "$T"; exit $r
