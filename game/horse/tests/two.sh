#!/bin/bash
# Three players on this machine, no screen: a traveler comes with a horse, one friend is there early and feeds our horse, one comes in the middle of it.
#   horse/tests/two.sh       (needs `godot` on the path; under a minute. Run it alone: another game on this machine would be the host)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout 55 godot --headless --max-fps 60 res://horse/tests/two.tscn -- "$T/$1" $2 > "$T/$1.log" 2>&1; }
play a host & play b "friend 1 feeds" & play c "friend 9" &
wait
grep -hE "SCRIPT ERROR|rpc|at: .*horse" "$T"/*.log | sort | uniq -c | head
python3 - "$T" <<'P'
import sys
def book(n):
    out = {}
    for l in open(sys.argv[1] + "/" + n):
        w = l.split()
        if len(w) > 7 and w[1] in ("ours", "theirs", "1"): out[int(w[0]), w[1]] = (w[2], [float(x) for x in w[3:6]], w[6], w[7])
    return out
def story(b, n, k):
    s = []
    for (t, m), v in sorted(b.items()):
        if m == n and (not s or s[-1] != v[k]): s.append(v[k])
    return s
a = book("a"); bad = 0
print("host: the traveler's horse", story(a, "theirs", 0), story(a, "theirs", 2), "rope", story(a, "theirs", 3), "| ours", story(a, "ours", 0), story(a, "ours", 2))
if story(a, "theirs", 0) != ["coming", "here", "leaving"] or story(a, "ours", 2) != ["carrots3", "carrots2"] or "happy" not in story(a, "ours", 0): bad += 1
for name in "bc":
    b = book(name); both = sorted(set(a) & set(b))
    ts = [t for t, m in both if m == "theirs"]
    ts = [t for t in ts if t > min(t for t, m in b if m == "theirs") + 6 or name == "b"]
    gap = lambda t, m: ((a[t, m][1][0] - b[t, m][1][0]) ** 2 + (a[t, m][1][1] - b[t, m][1][1]) ** 2) ** .5
    # Who comes in just then sees the traveler some seconds later, and the horse with them: so look where the host's horse was when its traveler stood at the same place.
    way = [t for t, m in a if m == "theirs" and a[t, m][0] == "coming" and (t, "1") in a]
    off = lambda t, u, m: ((a[u, m][1][0] - b[t, m][1][0]) ** 2 + (a[u, m][1][1] - b[t, m][1][1]) ** 2) ** .5
    lost = 0
    for t in ts:
        if b[t, "theirs"][0] == "coming" and (t, "1") in b:
            u = min(way, key=lambda u: off(t, u, "1"))
            if off(t, u, "1") < 1: lost = max(lost, off(t, u, "theirs") - off(t, u, "1"))
    far = sorted(gap(t, "theirs") for t in ts if b[t, "theirs"][2] == a[t, "theirs"][2])
    end = [b[max(t for t, m in both if m == "ours"), "ours"][2], a[max(t for t, m in both if m == "ours"), "ours"][2]]
    ok = far and far[len(far) // 2] < .6 and lost < 1 and end[0] == end[1] and "dun" in story(b, "theirs", 2)
    bad += not ok
    print(name, "the traveler's horse: %d looks, middle %.2f m apart, worst %.2f m, %.2f m more than its traveler, saw" % (len(far), far[len(far) // 2] if far else -1, far[-1] if far else -1, lost), story(b, "theirs", 0), "| ours", story(b, "ours", 0), "carrots left", end, "" if ok else "  DIFFERENT")
sys.exit(bad > 0)
P
r=$?; [ -n "$KEEP" ] && cp -r "$T" "$KEEP"; rm -r "$T"; exit $r
