#!/bin/bash
# Four players on this machine, no screen: one opens the kitchen, one comes along, two come late, in the middle of it. Do all see the same travelers?
#   travelers/tests/two.sh           (needs `godot` on the path; a minute and a half)
#   travelers/tests/two.sh orders    the same with slips, judging and coins
#   QUICK=1 LONG=240 ...            not three times as fast as the game: as late as a friend's news really is
#   travelers/tests/two.sh fish      three of them share a grilled carp
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout ${LONG:-80} godot --headless --max-fps 60 res://travelers/tests/two.tscn -- "$T/$1" $2 > "$T/$1.log" 2>&1; }
play a ${1:-host} & play b "friend 1 $1" & play c "friend 8 $1" & play d "friend 13 $1" &
wait
grep -hE "SCRIPT ERROR|rpc|at: .*travelers" "$T"/*.log | sort | uniq -c | head
grep -H "alone" "$T"/*.log | sed "s|.*/||"
python3 - "$T" <<'P'
import sys
def book(n):
    out = {}
    for l in open(sys.argv[1] + "/" + n):
        w = l.split()
        if len(w) == 9: out[int(w[0]), w[1]] = (w[2], [float(x) for x in w[3:8]], w[8])
    return out
def story(b, n, k):
    s = []
    for (t, m), v in sorted(b.items()):
        if m == n and (not s or s[-1] != v[k]): s.append(v[k])
    return s
a = book("a"); bad = 0
for name in "bcd":
    b = book(name); both = sorted(set(a) & set(b))
    if not both: print(name, "saw nothing"); bad += 1; continue
    for who in sorted({m for _, m in both}):
        came = min(t for t, m in b if m.isdigit())                 # before that it is alone in its own kitchen
        ts = [t for t, m in both if m == who and t > came + 16]                 # the soup is told anew every three seconds
        if not ts: continue
        far = sorted(((abs(a[t, who][1][0] - b[t, who][1][0]) ** 2 + abs(a[t, who][1][1] - b[t, who][1][1]) ** 2) ** .5, t) for t in ts)
        if not who.isdigit():
            print(name, who, "at the end %.3f m apart, fuller or emptier by %.2f at most" % (sum((x - y) ** 2 for x, y in zip(a[ts[-1], who][1][:3], b[ts[-1], who][1][:3])) ** .5, sorted(abs(a[t, who][1][3] - b[t, who][1][3]) for t in ts)[-1 - len(ts) // 20]))
            continue
        same = sum(a[t, who][0] == b[t, who][0] for t in ts) / len(ts)
        faces = [[f for i, f in enumerate(s) if i == 0 or s[i - 1] != f] for s in ([f for f in story(x, who, 2) if f != "-"] for x in (a, b))]      # a blank moment may fall between two looks
        seen = faces[0][-len(faces[1]):] == faces[1] if faces[1] else not any(v[2] != "-" for (t, m), v in a.items() if m == who and t > came + 3)      # who comes late may have missed them all
        ok = seen and same > 0.75 and far[len(far) // 2][0] < 1.0      # who joins needs three seconds here to lay out the kitchen, so whoever is walking just then stays so far behind until it is served
        bad += not ok
        print(name, "traveler", who, "%d looks, same doing %.0f%%, middle %.2f m apart, worst %.2f m, faces %s%s" % (len(ts), 100 * same, far[len(far) // 2][0], far[-1][0], " ".join(faces[1]), "" if ok else "   DIFFERENT, host saw " + " ".join(faces[0])))
    last = max(t for t, _ in b) - 4; left = [sorted(m for t, m in x if t == last and m.startswith("loaf")) for x in (a, b)]
    if left[0] != left[1]: bad += 1
    print(name, "loaves left for the host and here:", left)
for name in "abcd":                                                # does anybody go through anybody? Roughly: the middles of two who belong not together
    b = book(name); at = {}
    for (t, m), v in b.items():
        if m.isdigit(): at.setdefault(t, []).append((m, v[0], v[1][0], v[1][1]))
    near = min(((((p[2] - q[2]) ** 2 + (p[3] - q[3]) ** 2) ** .5, t - min(at), p[:2], q[:2]) for t, l in at.items() for i, p in enumerate(l) for q in l[:i]
        if not {p[1], q[1]} & {"together", "leaving", "waiting", "eating", "done", "resting", "staying", "settling"}), default=None)
    print(name, "two who walk or stand, the nearest: %.2f m after %.1f s, %s and %s" % (near[0], near[1] / 4, near[2], near[3]) if near else "nobody near anybody")
print("host:", " ".join(story(a, "1", 0)), "|", " ".join(story(a, "2", 0)), "|", " ".join(story(a, "3", 0)))
sys.exit(bad > 0)
P
r=$?; [ -n "$KEEP" ] && cp -r "$T" "$KEEP"; rm -r "$T"; exit $r
