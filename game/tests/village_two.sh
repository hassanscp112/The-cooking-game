#!/bin/bash
# Two cooks in the first village, on this machine, no screen: both run there through the East gate, buy together in the real grocery, and run home. Does each see the other where the
# other is, does the gate open for both, do both have the same money and crates in the end?
#   tests/village_two.sh WAYS.json        (WAYS.json comes from tests/village_walk.tscn; about two minutes, nothing else running beside it. KEEP=DIR keeps the logs)
W=$(realpath "$1"); cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 160 godot --headless --max-fps 60 res://tests/village_two.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
play a "cart save; ways $W; journey; start; calm; kit baskets; hour 10; until 2; coins 20; shop grocery; wait 1; run grocery at the counter; flag there; after both; who; need ware honey; near ware honey; click; need with honey; wait .8; near counter; click; need tray 1; near counter 1; flag weighed; after paid; need has honey; wait 1; market end; run back grocery at the counter; flag home; after home2; wait 1; market home; who; wait 2" &
play b "cart save; ways $W; wait 2.5; join 127.0.0.1; until 2; shop grocery; wait 2.5; run grocery at the counter; flag both; after there; who; after weighed; need tray 1; near counter; hold; need has honey; flag paid; wait 1; market end; wait 1; run back grocery at the counter; flag home2; after home; wait 1; market home; who; wait 1" &
wait
grep -hE "SCRIPT ERROR|NEVER SEEN|rpc|LINE CUT" "$T"/*.log | sort | uniq -c | head -20
grep -HE "^(RUN|WHO|NEAR|HELD)" "$T"/*.log | sed "s|$T/||"
python3 - "$T" <<'P'
import json, math, sys
T = sys.argv[1]; bad = 0
def say(ok, *w):
    global bad
    bad += not ok; print("ok " if ok else "BAD", *w)
def track(n):
    own, other = [], []
    for l in open(f"{T}/{n}/track.txt"):
        t, peer, local, x, z, y, gate, seen = map(float, l.split())
        (own if local else other).append((t, x, z, y, gate, seen))
    return own, other
A, B = track("a"), track("b")
def at(L, t):                                                    # where it was at this moment, between two notes
    import bisect
    i = min(max(bisect.bisect([l[0] for l in L], t), 1), len(L) - 1); a, b = L[i - 1], L[i]; k = min(max((t - a[0]) / max(b[0] - a[0], 1e-6), 0), 1)
    return [p + (q - p) * k for p, q in zip(a[1:4], b[1:4])]
for who, own, seen in (("the friend, as the host sees it", B[0], A[1]), ("the host, as the friend sees it", A[0], B[1])):
    d = []
    for t, x, z, y, *_ in seen[40::3]:
        if own[0][0] < t < own[-1][0]:
            q = at(own, t)
            if any(math.dist(at(own, t - k * .1)[:2], at(own, t - k * .1 - .1)[:2]) > .9 for k in range(-1, 9)): continue      # the check itself has just put it elsewhere
            d.append((((x - q[0]) ** 2 + (z - q[1]) ** 2) ** .5, min(abs(y - at(own, t - k * .05)[2]) for k in range(12)), x))      # on a steep bank a step behind is also lower
    say(len(d) > 200 and max(k[0] for k in d) < 1.6, "%s: at most %.2f m behind (%d looks)" % (who, max(k[0] for k in d), len(d)))
    say(max(k[1] for k in d) < .35, "   and its head at most %.2f m too high or low" % max(k[1] for k in d))
    say(max(k[2] for k in d) > 90, "   seen as far as x %.0f" % max(k[2] for k in d))
    say(all(l[5] for l in seen), "   and never hidden")
for n, (own, _) in (("host", A), ("friend", B)):
    ways = [(a, b) for a, b in zip(own, own[1:]) if (a[1] - 23.5) * (b[1] - 23.5) <= 0 and a[1] != b[1]]
    say(len(ways) >= 2 and min(a[4] for a, _ in ways) > .8, "%s: past the gate's line %d times, it was at least %.2f open" % (n, len(ways), min([a[4] for a, _ in ways] or [0])))
def said(n, word): return ([l[len(word):].strip() for l in open(f"{T}/{n}.log", errors="replace") if l.startswith(word)] or ["{}"])[-1]
for word in ("MARKET end", "MARKET home"):
    a, b = json.loads(said("a", word)), json.loads(said("b", word))
    diff = {k: (a.get(k), b.get(k)) for k in set(a) | set(b) if a.get(k) != b.get(k)}
    say(a and not diff, word.lower(), "alike for both" if not diff else diff)
a = json.loads(said("a", "MARKET home"))
say(0 < a.get("coins", 20) < 20 and "food_honey" in a.get("owned", []), "honey is bought, %s of 20 coins are left" % a.get("coins"))
sys.exit(bad > 0)
P
r=$?; [ -n "$KEEP" ] && mkdir -p "$KEEP" && cp -r "$T"/* "$KEEP"; rm -r "$T"; exit $r
