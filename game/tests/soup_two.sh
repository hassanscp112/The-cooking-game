#!/bin/bash
# Two players at one pot, no screen: one pours beetroot in and ladles soup into a bowl, the other comes later, throws an onion in and
# pours cream. Then both must have the same in every vessel.      tests/soup_two.sh      (about 25 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 60 godot --headless --max-fps 60 res://tests/soup_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; ladle; go 0 -1.05; on jug#1 .3 0 .1 0; click; wait .6; on pot .3 0 .14 0; down; wait .4; drag 0 .42 .5; wait .8; drag 0 -.6 .3; up; wait .3; to -.6 1 .2 .3; click; until 2; wait .5; on ladle .3 0 .25 .237; click; wait .6; on pot .3 0 .14 0; down; wait .4; stir 2 1.5; up; wait .6; on bowl#1 .3 0 .05 0; down; wait .4; drag 0 .5 .6; wait 1.2; up; print A; wait 6; soup" a &
sleep 1
play "wait 3; join 127.0.0.1; until 2; wait .3; on onion#2 .3; click; wait .6; on pot .3 0 .14 0; click; wait .4; on jug .3 0 .1 0; click; wait .6; on pot .3 0 .14 0; down; wait .4; drag 0 .42 .5; wait .8; drag 0 -.6 .3; up; wait 5; soup; wait 6" b &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b"
python3 - "$T/a" "$T/b" <<'P'
import sys
def soup(f):
    l = [x for x in open(f) if x.startswith("SOUP")]
    if not l: sys.exit("no soup from " + f + "\n" + open(f).read()[-1500:])
    return {v.split(":")[0]: v.split(":")[1:] for v in l[0].split()[1:]}
a, b = soup(sys.argv[1]), soup(sys.argv[2])
far = 0
for k in a:
    print(k, a[k], b[k])
    pa, pb = [dict(x.split("=") for x in v[k][2:]) for v in (a, b)]
    for p in set(pa) | set(pb):
        far = max(far, abs(float(pa.get(p, 0)) - float(pb.get(p, 0))))
print("at most %.1f ml apart" % far)
pot = a["2"]
sys.exit(0 if far < 5 and any("cream" in x for x in pot) and any("beet" in x for x in pot) and any("onion" in x for x in pot) else "The two soups are different, or something never went in.")
P
r=$?; rm -r "$T"; exit $r
