#!/bin/bash
# Four cooks on a journey buy at the grocer's in the village, on this machine, no screen, with real hands. One opens a new cart and lays a pot of honey on the balance; the second
# comes at once and puts a basket beside it, with two kilos of tomatoes and one of lemons, after one kilo went back; the third comes when all that lies there, and pays it with one
# hold; the fourth comes when it is paid, and borrows the basket by the door. Then three of them take tomatoes off the same heap at once, and two pay for the same flask of oil at
# the same moment. In the end all four must have the same shelves, the same cart and the same crates before them, and nothing is there twice.
#   market/tests/friends.sh        (needs `godot` on the path; about a minute and a half. KEEP=DIR keeps the logs)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 140 godot --headless --max-fps 60 res://market/tests/friends_play.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
play a "cart save; fast 2; journey; start; calm; kit baskets; hour 10; shop grocery; until 2; coins 60; door; need ware honey; near ware honey; click; need with honey; wait .8; near counter; carry a; click; need tray 1; door; flag honey; need cooks 4; need has lemon; after gone; near ware oil; click; need with oil; wait .8; near counter; click; need tray 1; wait .5; near counter -1.6; flag oil; need has oil; after many; need home honey 620; need home oil 380; flag home; wait 6; market end; wait 9" &
play b "cart save; fast 2; wait 3; join 127.0.0.1; until 2; shop grocery; basket 39510; door; need ware tomato; after honey; near ware tomato; click; need with tomato 4; wait .8; click; need with tomato 8; wait .8; click; need with tomato 12; wait .8; back; wait .5; carry b; near ware lemon; click; need with lemon 5; wait .8; near counter; carry b; click; need tray 3; wait .5; near counter -1; flag full; need has lemon; need mine 52; wait 1; near trug; click; need basket; door; flag gone; after oil; near counter; flag second; after third; hold; need has oil; flag paid; near ware tomato; flag b; after c; after d; aim ware tomato; click; wait 2; carry many; flag many; after home; wait 6; market end; wait 9" &
play c "cart save; fast 2; after full; join 127.0.0.1; until 3; shop grocery; need tray 3; door; wait 1; near counter; carry c; hold; need has lemon; basket 39511; near counter 1.5; after oil; near counter .3; flag third; after second; hold; need has oil; after paid; near ware tomato; flag c; after b; after d; aim ware tomato; click; wait 2; carry many; after home; wait 6; market end; wait 9" &
play d "cart save; fast 2; after full; wait 6; join 127.0.0.1; until 4; shop grocery; need has lemon; door; near lent; click; need basket; after paid; near ware tomato; flag d; after b; after c; aim ware tomato; click; wait 2; carry many; after home; wait 6; market end; wait 9" &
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
want = dict(coins=60 - 4 - 2 - 2 - 3, inside=0, tray={}, owned=["baskets", "food_honey", "food_lemon", "food_oil", "food_tomato"], payer=0)
if host.get("stock", {}).get("tomato") != 32 - 8 - 3 * 4: bad += 1; print("tomatoes on the shelf:", host.get("stock", {}).get("tomato"))
for k in want:
    if host.get(k) != want[k]: bad += 1; print("host has", k, "=", host.get(k), "not", want[k])
print("all four alike" if not bad else "%d differences" % bad)
sys.exit(bad > 0)
P
r=$?; [ -n "$KEEP" ] && mkdir -p "$KEEP" && cp "$T"/*.log "$KEEP"; rm -r "$T"; exit $r
