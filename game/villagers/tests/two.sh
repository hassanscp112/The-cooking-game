#!/bin/bash
# Two players on this machine, no screen: the second one comes six seconds later, from another hour of another day. Are the villagers at the same place for both?
#   villagers/tests/two.sh           (needs `godot` on the path; a minute, and nothing else running beside it)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout 80 godot --headless --max-fps 60 res://villagers/tests/two.tscn -- "$T/$1" $1 > "$T/$1.log" 2>&1; }
play host & play friend & wait
grep -hE "SCRIPT ERROR|at: .*villagers" "$T"/*.log | sort | uniq -c | head
python3 - "$T" <<'P'
import sys
FAR = dict(knitter=0.3, raker=0.3, carrier=9.0, kid_lamb=2.5, kid_sprout=2.5)      # the carrier rests where it likes, but is on the same way
def book(n):
    out = {}
    for l in open(sys.argv[1] + "/" + n):
        w = l.split()
        if len(w) == 7 and w[6] == "2": out.setdefault(w[2], []).append((int(w[0]) * 24 + float(w[1]), float(w[3]), float(w[4]), w[5]))
    return out
a, b = book("host"), book("friend"); bad = 0
for who, far in FAR.items():
    apart = []
    for t, x, z, home in b.get(who, []):
        u = min(a.get(who, [(0, 0, 0, "")]), key=lambda s: abs(s[0] - t))
        if abs(u[0] - t) < 0.01: apart.append((((x - u[1]) ** 2 + (z - u[2]) ** 2) ** .5, home == u[3]))
    apart = apart[6:]                                                    # the first three seconds: the clock has just come
    ok = len(apart) > 20 and max(d for d, _ in apart) < far and all(s for _, s in apart)
    bad += not ok
    print("%s %-10s %d looks at the same moment, at most %.2f m apart" % ("ok " if ok else "BAD", who, len(apart), max([d for d, _ in apart] or [-1])))
sys.exit(bad > 0)
P
r=$?; [ -n "$KEEP" ] && cp -r "$T" "$KEEP"; rm -r "$T"; exit $r
