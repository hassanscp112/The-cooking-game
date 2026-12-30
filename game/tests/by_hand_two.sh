#!/bin/bash
# Three players bake without any tool: the first lays a dough in the oven with a bare hand, the second slaps another one on the tannour's wall, the third
# comes afterwards. All three have to see both, in the same places.
#   tests/by_hand_two.sh            (needs `godot` on the path; about 45 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-whole}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=${KEEP:-$(mktemp -d)}; mkdir -p "$T"
play() { timeout 100 godot --headless --max-fps 60 res://tests/tannour_try.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; lump 260 4.70 0.50; lump 260 4.70 0.95; until 2; wait 2; go 4.05 0.5; to 4.70 .89 0.50 .3; wait .3; click; wait 1.2; go 3.80 4.01; ospot .12 .05 .2 .4; wait .3; click; wait 2; meet one 2; wait 1; same one; until 3; wait 4; same two; meet two 3; wait 2" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; wait 2; go 4.05 0.95; to 4.70 .89 0.95 .3; wait .3; click; wait 1.2; go 4.18 2.03; jwall .1 .5 .4; wait .3; click; wait 2; meet one 2; wait 1; same one; until 3; wait 4; same two; meet two 3; wait 2" b &
sleep 0.5
play "wait 24; join 127.0.0.1; until 3; go 1.5 1.9; wait 4; same two; meet two 3; wait 2" c &
wait
grep -hE "SCRIPT ERROR|rpc" -A2 "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import json, re, sys
t = []
for f in sys.argv[1:]:
    t.append({m[1]: json.loads(m[2]) for l in open(f) if (m := re.search(r"SAME (\w+) (.*)", l))})
bad = []
for when, who in (("one", "ab"), ("two", "abc")):
    a = t[0].get(when)
    if a is None: bad.append("nothing from a, " + when); continue
    if len(a["wall"]) != 1: bad.append("%s: %d on the wall" % (when, len(a["wall"])))
    if len(a["oven"]) != 1: bad.append("%s: %d in the oven" % (when, len(a["oven"])))
    for n in who[1:]:
        o = t["abc".index(n)].get(when)
        if o is None: bad.append("nothing from %s, %s" % (n, when)); continue
        for what in ("wall", "oven"):
            if set(a[what]) != set(o[what]): bad.append("%s, %s: other %s: %s, not %s" % (when, n, what, sorted(o[what]), sorted(a[what])))
            for i in set(a[what]) & set(o[what]):
                if any(abs(x - y) > .012 for x, y in zip(a[what][i][:3], o[what][i][:3])): bad.append("%s, %s: %s %s is %s, not %s" % (when, n, what, i, o[what][i], a[what][i]))
print("one in the oven and one on the wall, both by hand, the same for all three" if not bad else "\n".join(bad))
sys.exit(1 if bad else 0)
P
r=$?; [ -z "$KEEP" ] && rm -r "$T"; exit $r
