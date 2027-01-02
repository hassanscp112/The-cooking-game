#!/bin/bash
# Three players: the first boils a chicken in the pot, the second lays a duck in the oven, the third comes when both are half done.
# All three have to see the same parts in the same place, as soft, as done and as brown.
#   tests/whole_two.sh            (needs `godot` on the path; about 50 seconds. Alone: it needs the port)
cd "$(dirname "$0")/.."
T=${KEEP:-$(mktemp -d)}; mkdir -p "$T"
play() { timeout 90 godot --headless --max-fps 60 res://tests/whole_try.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; fire 0.7 0.7 0.8; until 2; wait 2; inpot hen pot 5000; boil pot 60; wait 6; bakeon 70; wait 2; tell first; until 3; wait 10; tell last; wait 3" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait 6; inoven duck 0.15 0.05; wait 6; tell first; until 3; wait 10; tell last; wait 2" b &
sleep 0.5
play "wait 22; join 127.0.0.1; until 3; wait 10; tell last; wait 1" c &
wait
grep -hE "SCRIPT ERROR|rpc" -A2 "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import re, sys
t = []
for f in sys.argv[1:]:
    t.append({m[1]: ((m[2], m[3]), [float(x) for x in m[4].split()], [float(x) for x in m.group(5, 6, 7)])
        for m in re.finditer(r"PART last (\d+) (\w+) in (\w+) at (\S+ \S+ \S+) soft (\S+) done (\S+) brown (\S+)", open(f).read())})
a, bad = t[0], []
if {x[0][1] for x in a.values()} != {"pot", "oven"}: bad.append("not in both: %s" % a)
if any(x[2][1] < .3 for x in a.values()): bad.append("nothing is done: %s" % a)
for n, o in zip("bc", t[1:]):
    if set(o) != set(a): bad.append("other parts at %s: %s" % (n, sorted(set(o) ^ set(a))))
    for i in set(o) & set(a):
        far = .08 if a[i][0][1] == "pot" else .01                      # everybody works out alone how it bobs in the soup
        if o[i][0] != a[i][0] or max(abs(x - y) for x, y in zip(a[i][1], o[i][1])) > far or max(abs(x - y) for x, y in zip(a[i][2], o[i][2])) > .06:
            bad.append("%s sees %s as %s, not %s" % (n, i, o[i], a[i]))
print("%d parts, the same for all three" % len(a) if not bad else "\n".join(bad))
sys.exit(1 if bad else 0)
P
r=$?; [ -z "$KEEP" ] && rm -r "$T"; exit $r
