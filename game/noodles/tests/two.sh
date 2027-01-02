#!/bin/bash
# Three players make one bowl of ramen, no screen: the host pulls the noodles and lets them down into the pot, the other one fetches a big
# bowl and the long sticks, lifts a portion out and lays a boiled egg on it, the host strews spring onions. A third comes when it is all done.
# Then all three must have the same noodles, the same things on them and as many spring onions.     noodles/tests/two.sh   (about a minute, needs the port for itself)
cd "$(dirname "$0")/../.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
export OLD_TABLE=1        # the places on the table of version 0.11
T=$(mktemp -d)
END=$(($(date +%s) + ${1:-62}))
play() { timeout 100 godot --headless --max-fps 60 res://noodles/tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; known; gone carrot; gone onion; gone onion; gone meat; gone sumac_bowl; brew pot 98 water 3500; until 2; wait .5; go 4.14 0.48; on dough 0.3; wait 0.1; click; wait 0.5; to 4.72 1.0 0.48 0.3; wait 0.15; down; wait 0.15; drag 0.10 0.04 0.3; drag -0.12 -0.05 0.3; drag 0.14 0.05 0.35; drag -0.15 -0.05 0.35; drag 0.15 0.02 0.35; wait 0.35; drag 0.42 0 0.5; wait 0.12; drag -0.30 0 0.40; wait 0.22; pulls 6 1.25; wait 0.2; up; wait 1.2; go -0.15 -1.02; on pot 0.5 0 0.08 0; wait 0.3; click; wait 1.2; boiled 0.95; bundles; egg 0.80 -0.20 0.95; wait 19; go 1.00 -1.02; on scallions 0.4; wait 0.2; click; wait 0.6; go -0.30 -1.02; on noodle_bowl#0 0.5 -0.03 0.06 0.02; wait 0.3; down; wait 1.2; up; wait 0.5; see; ramen $END; soup $((END + 1)); wait 2" a &
sleep 1
play "wait 3; join 127.0.0.1; until 2; known; wait .3; go 1.00 -1.02; wait 0.3; on noodle_bowl#0 0.4; wait 0.2; click; wait 0.6; see; go -0.30 -1.02; to -0.38 1.0 -0.42 0.4; wait 0.2; click; wait 13; go 1.00 -1.02; on noodle_sticks 0.4 0 0 0.30; wait 0.2; click; wait 0.6; see; go -0.15 -1.02; on pot 0.4 0 0.08 0; wait 0.4; click; wait 1.7; on noodle_bowl#0 0.5; wait 0.4; click; wait 1.3; bundles; to 0.24 1.0 -0.66 0.4; wait 0.1; click; wait 0.6; go 0.75 -1.02; on boiled_egg 0.4 0 0 0; wait 0.2; click; wait 0.6; see; go -0.30 -1.02; on noodle_bowl#0 0.4 0.03 0.06 -0.02; wait 0.4; click; wait 0.8; see; tops; ramen $END; soup $((END + 1)); wait 1.5" b &
sleep 0.5
play "wait 46; join 127.0.0.1; until 3; wait 1; ramen $END; soup $((END + 1)); wait .3" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T"/?
[ -n "$SAY" ] && grep -hE "SEE|BUNDLE|TOP|HANDS|RAMEN" "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import json, sys
def read(f):
    text = open(f).read()
    l = [x for x in text.split("\n") if x.startswith("RAMEN")]
    if not l: sys.exit("nothing from " + f + "\n" + text[-1500:])
    return json.loads(l[-1][6:])
a, *others = [read(f) for f in sys.argv[1:]]
for one in [a] + others:                # the dry nests in the crate of the far stall are noodles too
    one["bundles"] = {k: v for k, v in one["bundles"].items() if not 39999 < int(k) < 41000}
wrong = []
def near(x, y, by):
    if isinstance(x, list): return len(x) == len(y) and all(near(p, q, by) for p, q in zip(x, y))
    if isinstance(x, (int, float)) and isinstance(y, (int, float)): return abs(x - y) <= by
    return x == y
for i, b in enumerate(others):
    for what in a:
        if set(a[what]) != set(b[what]): wrong.append("%s: %s, player %d has %s" % (what, sorted(a[what]), i + 2, sorted(b[what])))
        for k in set(a[what]) & set(b[what]):
            if not near(a[what][k], b[what][k], 0.07 if what == "bundles" else 0.035): wrong.append("%s %s: %s, player %d has %s" % (what, k, a[what][k], i + 2, b[what][k]))
bowls = [v for v in a["bundles"].values() if v[4] in (38901, 38902)]
print("noodles:", a["bundles"], "\non them:", a["tops"], "\nspring onions:", a["strewn"])
if len(a["bundles"]) != 2 or len(bowls) != 1: wrong.append("there should be some in the pot and some in one bowl")
if [v[0] for v in a["tops"].values()] != ["boiled_egg"]: wrong.append("an egg should lie on them")
if sum(a["strewn"].values()) < 5: wrong.append("no spring onions")
print("\n".join(wrong) if wrong else "All three have the same ramen.")
sys.exit(1 if wrong else 0)
P
r=$?; [ -n "$SAY" ] && cp "$T"/? "$SAY"; rm -r "$T"; exit $r
