#!/bin/bash
# Two players on this machine, no screen: the second one comes six seconds later, from another hour of another day. Are the villagers at the same place for both?
#   villagers/tests/two.sh           (HOUR=14 begins at another hour, before 18: going home depends on where each player looks. MORE=150 goes on so many seconds longer; needs `godot` on the path; a minute, and nothing else running beside it)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout $((80 + ${MORE:-0})) godot --headless --max-fps 60 res://villagers/tests/two.tscn -- "$T/$1" $1 > "$T/$1.log" 2>&1; }
play host & play friend & wait
grep -hE "SCRIPT ERROR|at: .*villagers" "$T"/*.log | sort | uniq -c | head
python3 - "$T" <<'P'
import sys
FAR = dict(knitter=0.3, raker=0.3, carrier=1.0, kid_lamb=1.0, kid_sprout=1.0)      # metres. Whoever walks or runs: less than half a second of its way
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
        h = a.get(who, [])
        i = next((i for i in range(1, len(h)) if h[i][0] >= t), 0)
        if not i: continue
        k = (t - h[i - 1][0]) / (h[i][0] - h[i - 1][0])                     # where it was for the host at that very moment, between two looks
        ux, uz = (h[i - 1][j] + (h[i][j] - h[i - 1][j]) * k for j in (1, 2))
        apart.append((((x - ux) ** 2 + (z - uz) ** 2) ** .5, home in (h[i - 1][3], h[i][3])))
    apart = apart[20:]                                                   # the first ten seconds: the clock has just come, and whoever runs catches up
    ok = len(apart) > 20 and max(d for d, _ in apart) < far and all(s for _, s in apart)
    bad += not ok
    print("%s %-10s %d looks at the same moment, at most %.2f m apart" % ("ok " if ok else "BAD", who, len(apart), max([d for d, _ in apart] or [-1])))
for n, w in (("the first player", a), ("the second one", b)):               # neither of them runs away from the other
    k = {t: (x, z) for t, x, z, _ in w.get("kid_lamb", [])[20:]}
    far = max([((x - k[t][0]) ** 2 + (z - k[t][1]) ** 2) ** .5 for t, x, z, _ in w.get("kid_sprout", []) if t in k] or [99])
    bad += far > 4.0
    print("%s the children stay together for %s, at most %.2f m" % ("ok " if far <= 4.0 else "BAD", n, far))
sys.exit(bad > 0)
P
r=$?; [ -n "$KEEP" ] && cp -r "$T" "$KEEP"; rm -r "$T"; exit $r
