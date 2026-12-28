#!/bin/bash
# Three players and one tannour. The first stretches a dough, slaps it on and takes the bread off with the hook, the second takes another off by hand,
# the third comes while breads stick on the wall, one lies on the cushion and one hangs over the hook. All three have to see the same breads, as done,
# as brown, in the same places.
#   tests/tannour_two.sh            (needs `godot` on the path; about 60 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-whole}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=${KEEP:-$(mktemp -d)}; mkdir -p "$T"
play() { timeout 110 godot --headless --max-fps 60 res://tests/tannour_try.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; lump 290 4.67 0.55; lump 290 4.67 0.92; wall 1.25 .5 1; wall -1.25 .5 1; until 2; wait 2; go 4.18 1.77; on tannour_cushion .3; click; wait 1; go 4.17 0.6; to 4.67 .9 0.55 .3; wait .3; down; wait .2; circle 3 1.2; up; wait 1; go 4.18 1.92; jwall 0 .5; wait .3; down; wait .5; drag 0 -.2 .1; up; wait 1.5; meet one 2; same one; go 4.17 0.9; to 4.67 .9 0.92 .3; wait .3; click; wait 1.4; both; until 3; wait 4; same two; meet two 3; meet hook 2; wait 3; jto -.3 .45 .22 .3; swap; go 4.18 1.67; on tannour_hook .3; both; click; wait 1; go 4.18 1.92; jwall 0 .52; wait .3; both; click; wait 1.4; both; meet three 2; wait 1; same three; wait 1; go 4.17 0.7; to 4.72 .88 0.8 .3; wait .3; click; wait 4; meet last 3; same last; wait 3" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; meet one 2; same one; until 3; wait 4; same two; meet two 3; go 4.18 2.22; jwall 1.25 .52; wait .3; both; click; wait 1.4; both; meet hook 2; meet three 2; wait 1; same three; wait 1; go 4.22 0.3; to 4.72 .88 0.3 .3; click; wait 4; meet last 3; same last; wait 3" b &
sleep 0.5
play "wait 26; join 127.0.0.1; until 3; go 1.5 1.9; wait 4; same two; meet two 3; meet last 3; same last; wait 3" c &
wait
grep -hE "SCRIPT ERROR|rpc" -A2 "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import json, re, sys
t = []
for f in sys.argv[1:]:
    now = {}
    for l in open(f):
        if m := re.search(r"SAME (\w+) (.*)", l): now[m[1]] = json.loads(m[2])
    t.append(now)
bad = []
for when in ("one", "two", "three", "last"):
    a = t[0].get(when)
    if a is None: bad.append("nothing from a, " + when); continue
    for n, o in zip("bc", t[1:]):
        o = o.get(when)
        if o is None:
            if not (n == "c" and when in ("one", "three")): bad.append("nothing from %s, %s" % (n, when))
            continue
        for k in ("cushion", "hook", "doughs"):
            if a[k] != o[k]: bad.append("%s, %s: %s is %s, not %s" % (when, n, k, o[k], a[k]))
        for what, e in (("wall", [.01, .01, .01, 0]), ("breads", [.08, .12, .1, .05, .05, .05, 1, .003, .0005])):
            if set(a[what]) != set(o[what]): bad.append("%s, %s: other %s: %s, not %s" % (when, n, what, sorted(o[what]), sorted(a[what])))
            for i in set(a[what]) & set(o[what]):
                if any(abs(x - y) > z for x, y, z in zip(a[what][i], o[what][i], e)): bad.append("%s, %s: %s %s is %s, not %s" % (when, n, what, i, o[what][i], a[what][i]))
one, three = t[0].get("one") or {"wall": {}}, t[0].get("three") or {"hook": [], "wall": {}}
if len(one["wall"]) != 3: bad.append("the dough never got to the wall")
if len(three["hook"]) != 1: bad.append("the hook took nothing")
if len(three["wall"]) != 1: bad.append("the second player took nothing off")
print("a bread stretched, slapped on, taken off by hook and by hand, the same for all three" if not bad else "\n".join(bad))
sys.exit(1 if bad else 0)
P
r=$?; [ -z "$KEEP" ] && rm -r "$T"; exit $r
