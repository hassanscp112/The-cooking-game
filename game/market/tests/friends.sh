#!/bin/bash
# Four cooks buy at the grocer's in the village, on this machine, no screen, with real hands. One opens a new cart and lays a head of garlic on the balance; the second comes at
# once and puts a full basket beside it; the third comes when all that lies there, and pays it with one hold; the fourth comes when it is paid, and borrows the basket by the door.
# Then two of them pay for the same pot of honey at the same moment. In the end all four must have the same shop and the same cart before them.
#   market/tests/friends.sh        (needs `godot` on the path; about a minute. KEEP=DIR keeps the logs)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 100 godot --headless --max-fps 60 res://market/tests/friends_play.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
play a "cart save; fast 2; start; calm; shop grocery; until 2; coins 60; door; need ware garlic; near ware garlic; click; need with garlic; wait .8; near counter; carry a; click; need tray 1; door; flag garlic; need cooks 4; need has oil; after gone; need ware honey; wait 1; near ware honey; click; need with honey; wait .8; near counter; click; need tray 1; wait .5; near counter -1.6; flag honey; need has honey; wait 6; market end; wait 9" &
play b "cart save; fast 2; wait 3; join 127.0.0.1; until 2; shop grocery; basket 39510; door; need ware oil; after garlic; near ware oil; click; need with oil; near ware lemon; click; need with lemon; wait .8; near counter; carry b; click; need tray 3; wait .5; near counter -1; flag full; need has oil; need mine 51; wait 1; near trug; click; need basket; door; flag gone; after honey; near counter; flag second; after third; hold; need has honey; wait 6; market end; wait 3" &
play c "cart save; fast 2; after full; join 127.0.0.1; until 3; shop grocery; need tray 3; door; wait 1; near counter; carry c; hold; need has oil; near counter 1.5; after honey; near counter .3; flag third; after second; hold; need has honey; wait 6; market end; wait 3" &
play d "cart save; fast 2; after full; wait 6; join 127.0.0.1; until 4; shop grocery; need has oil; door; near lent; click; need basket; need has honey; wait 6; market end; wait 3" &
wait
grep -hE "SCRIPT ERROR|NEVER SEEN|rpc|at: .*(market|evening)" "$T"/*.log | sort | uniq -c | head -20
python3 - "$T" <<'P'
import json, sys
def lines(n, word): return [l[len(word):].strip() for l in open("%s/%s.log" % (sys.argv[1], n), errors="replace") if l.startswith(word)]
ends = {n: (lines(n, "MARKET end") or ["{}"])[-1] for n in "abcd"}
bad = 0
host = json.loads(ends["a"])
print("host:", ends["a"])
for n in "bcd":
    e = json.loads(ends[n])
    for k in host:
        if e.get(k) != host[k]: bad += 1; print(n, "has", k, "=", e.get(k), "not", host[k])
want = dict(coins=60 - 2 - 3 - 4 - 12, inside=0, tray=[], owned=["food_garlic", "food_honey", "food_lemon", "food_oil"], payer=0)
for k in want:
    if host.get(k) != want[k]: bad += 1; print("host has", k, "=", host.get(k), "not", want[k])
print("all four alike" if not bad else "%d differences" % bad)
sys.exit(bad > 0)
P
r=$?; [ -n "$KEEP" ] && mkdir -p "$KEEP" && cp "$T"/*.log "$KEEP"; rm -r "$T"; exit $r
