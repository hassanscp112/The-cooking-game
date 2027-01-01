#!/bin/bash
# Two players, no screen: the guest stirs the host's brimful pot like mad, then whirls round with a full bowl. Both must have lost
# the same.      tests/slop_two.sh      (about 25 seconds, needs the port for itself)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
END=$(($(date +%s) + 34))
play() { timeout 60 godot --headless --max-fps 60 res://tests/soup_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; season pot water 2800; season bowl#1 broth 740; put bowl#1 -.32 -.55; until 2; soup $END; wait 1" a &
sleep 1
play "wait 2; join 127.0.0.1; until 2; wait .3; go 0 -1.05; on 6013 .3 0 .36 .32; click; wait .6; on pot .3 0 .14 0; down; wait .4; stir 9 3.5; up; wait .4; brews; to .3 1 .1 .4; click; wait .8; where A; on bowl#1 .5 0 .05 0; click; wait .9; see; where B; go 0 6; wait .3; whirl 20 1.6; wait .5; soup $END; wait .3" b &
wait
grep -hE "SCRIPT ERROR|rpc" "$T"/?
python3 - "$T/a" "$T/b" <<'P'
import sys
def soup(f):
    l = [x for x in open(f) if x.startswith("SOUP")]
    if not l: sys.exit("no soup from " + f + "\n" + open(f).read()[-1500:])
    return {v.split(":")[0]: dict(x.split("=") for x in v.split(":")[3:]) for v in l[0].split()[1:]}
a, b = [soup(f) for f in sys.argv[1:]]
far = max(abs(float(a[k].get(p, 0)) - float(b[k].get(p, 0))) / max(1.0, float(a[k].get(p, 0)) / 6000) for k in a for p in set(a[k]) | set(b[k]))      # the big one steams off six at a time
pot = max(w for w in (float(v.get("water", 0)) for v in a.values()) if w < 10000)      # not the big copper one by the fire
bowl = sorted(float(v.get("broth", 0)) for v in a.values())
print("pot %.0f of 9200, vessels with broth %s, at most %.1f apart" % (pot, bowl[-3:], far))
sys.exit(0 if far < 12 and 6900 < pot < 8900 and any(530 < x < 700 for x in bowl) else "Nothing spilled, too much did, or the two are different.")
P
r=$?; grep -hE "WHERE|SEE" "$T"/b; rm -r "$T"; exit $r
