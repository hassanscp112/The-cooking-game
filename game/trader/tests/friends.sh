#!/bin/bash
# Four cooks see the trader and the farmer, on this machine, no screen, with real hands. One opens a camp on the morning of the third day; the second comes while the trader is
# still on the road with its cart; both buy from its boxes, one of them with the basket from its peg; the third comes when boxes are half empty and that basket is at the camp; the
# trader goes. The next morning the fourth comes while the farmer carries boxes into the grocery, and looks on from before its door. All see both carts at the same places at the same seconds of the day, and in the end all have
# the same shelves, baskets and coins before them.
#   trader/tests/friends.sh        (needs `godot` on the path; about two minutes, nothing else beside it. KEEP=DIR keeps the logs)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 230 godot --headless --max-fps 60 res://trader/tests/friends_play.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
LAST="need day 4; need filled grocery 4; need filled butcher 2; flag full_ME; after full_a; after full_b; after full_c; after full_d; wait 3; rounds end; wait 6"
play a "cart save; fast 2; camp; start; calm; coins 100; hour 7.58 3; runs; notes; until 2; shop trader; need trader open; flag open; basket 39510; near ware free_1; click; wait .8; carry a; near counter; flag a1; after b1; hold; wait 1; flag paid; after third; hour 15.45; runs; away 2 2.5; need trader gone; flag gone; wait 10; rounds gone; after gone_c; hour 29.4; runs; need day 4; shop grocery; door; secs 150; runs; flag morning; need filled grocery 4; wait 45; secs 290; runs; ${LAST//ME/a}" &
play b "cart save; fast 2; wait 7; join 127.0.0.1; until 2; notes; shop trader; need trader coming; rounds road; need trader open; near lent; click; need basket; near ware free_2; click; wait .8; click; wait .8; carry b; flag b1; after paid; near counter; hold; wait 1; flag b2; away 3 2.5; need trader gone; wait 10; rounds gone; ${LAST//ME/b}" &
play c "cart save; fast 2; after b2; join 127.0.0.1; until 3; notes; shop trader; need trader open; wait 2; rounds half; flag third; away 4 2.5; need trader gone; wait 10; rounds gone; flag gone_c; ${LAST//ME/c}" &
play d "cart save; fast 2; after morning; join 127.0.0.1; until 4; notes; shop grocery; door; ${LAST//ME/d}" &
wait
grep -hE "SCRIPT ERROR|NEVER SEEN|rpc|at: .*(trader|market|evening)" "$T"/*.log | sort | uniq -c | head -20
python3 -I - "$T" <<'P'
import bisect, json, math, sys
T = sys.argv[1]; bad = 0
def say(ok, *w):
    global bad
    bad += not ok; print("ok " if ok else "BAD", *w)
def line(n, word):
    l = [l.split(" ", 2)[2] for l in open(f"{T}/{n}.log", errors="replace") if l.startswith("ROUNDS " + word + " ")]
    return json.loads(l[-1]) if l else {}
def notes(n): return [list(map(float, l.split())) for l in open(f"{T}/{n}/notes.txt") if len(l.split()) == 13]
host = notes("a")
key = [r[0] * 1e5 + r[1] for r in host]
for n in "bcd":
    worst = dict(trader=(0, 0), farmer=(0, 0)); seen = dict(trader=0, farmer=0); odd = 0; behind = []
    mine = notes(n); first = mine[0][0] * 1e5 + mine[0][1]
    for r in mine:
        if r[0] * 1e5 + r[1] < first + 25.0: continue           # the long picture in which the land is loaded, and after that a cart catches up on foot
        if r[0] == 4 and r[1] > 285: continue                     # there the host puts the clock on, and the others hear of it a few seconds later
        k = r[0] * 1e5 + r[1]; i = bisect.bisect(key, k)
        if i < 1 or i >= len(key) or key[i] - key[i - 1] > 1.0: continue
        a, b = host[i - 1], host[i]; f = (k - key[i - 1]) / max(key[i] - key[i - 1], 1e-6)
        for who, v, at in (("trader", 2, 3), ("farmer", 6, 7)):
            if a[v] != b[v]: continue
            odd += who == "trader" and r[v] != a[v]             # the farmer is drawn only for who is near
            if not (r[v] and a[v]): continue
            seen[who] += 1
            d = math.dist(r[at:at + 3], [p + (q - p) * f for p, q in zip(a[at:at + 3], b[at:at + 3])])
            if d > worst[who][0]: worst[who] = (round(d, 2), r[0], round(r[1]))
        if r[6] and a[6]:                                       # the farmer on foot: how many seconds ago was it there on the host's device?
            d, ago = min((math.dist(r[10:13], h[10:13]) + 0.02 * abs(k - h[0] * 1e5 - h[1]), k - h[0] * 1e5 - h[1]) for h in host[max(0, i - 90):i + 8])          # no later ones: it comes back the same way
            behind.append((r[1], round(ago, 1), round(d, 1)))
    say(worst["trader"][0] < 1.2 and worst["farmer"][0] < 0.7, n, "sees them where the host does, at most so far apart:", worst, "looks:", seen)
    if n == "d":
        say(len(behind) > 50, n, "has looked at the farmer", len(behind), "times")
        say(all(b[2] < 1.0 and abs(b[1]) < 7.0 for b in behind), n, "sees it on the same way, at most so many seconds behind:", max(b[1] for b in behind))
        say(all(abs(b[1]) < min(4.0, behind[0][1]) for b in behind[-12:]), n, "and it catches up: from", behind[0][1], "to", behind[-1][1])
    say(odd < 12, n, "sees them there and not there as the host does:", odd)
for word, who in (("gone", "bc"), ("end", "bcd")):
    h = line("a", word); say(bool(h), "host", word, json.dumps(h)[:700])
    for n in who:
        e = line(n, word)
        for k in h:
            if e.get(k) != h[k]: say(False, n, word, "has", k, "=", json.dumps(e.get(k))[:400], "not", json.dumps(h[k])[:400])
h = line("a", "end")
say(h.get("shelves", {}).get("grocery", {}).get("tomato") == 32, "the grocery is full")
print("all four alike" if not bad else "%d differences" % bad)
sys.exit(bad > 0)
P
r=$?; [ -n "$KEEP" ] && mkdir -p "$KEEP" && cp -r "$T"/* "$KEEP"; rm -r "$T"; exit $r
