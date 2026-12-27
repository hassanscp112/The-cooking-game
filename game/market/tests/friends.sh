#!/bin/bash
# Four cooks buy in the shop of boards, on this machine, no screen, with real hands. One opens a new cart and puts garlic into the hands; the second comes at once, fills
# the basket and puts it onto the balance; the third comes when it stands there and pays all with one press; the fourth comes when it is paid. Then two of them pay for the same
# pot of honey at the same moment. In the end all four must have the same shop and the same cart before them.
#   market/tests/friends.sh        (needs `godot` on the path; about a minute. KEEP=DIR keeps the logs)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 100 godot --headless --max-fps 60 res://market/tests/friends_play.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
play a "cart save; fast 2; start; calm; shop grocery; until 2; coins 60; in right; need ware garlic; aim ware garlic; click; wait .8; need tray 2; in side; aim trug low; click; wait 1; need tray 3; flag full; need cooks 4; need has oil; in left; need ware honey; wait 1; aim ware honey; click; wait 1; after gone; in side; aim tray; wait .3; click; wait 1; need tray 1; flag honey; need has honey; wait 4; market end; wait 9" &
play b "cart save; fast 2; wait 3; join 127.0.0.1; until 2; shop grocery; in left; basket 39510; need ware oil; wait .5; aim ware oil; click; wait 1; in left; in right; need ware lemon; aim ware lemon; click; wait 1; in middle; aim tray; click; wait 1; need tray 3; need has oil; need mine 51; wait 1; aim trug; click; wait 1; go 3 -15; flag gone; after honey; in back; aim purse; flag second; after third; click; wait 3; need has honey; wait 4; market end; wait 3" &
play c "cart save; fast 2; after full; join 127.0.0.1; until 3; shop grocery; in back; need tray 3; wait 1; aim purse; click; need has oil; wait 2; go 3 -16; after honey; in middle; aim purse; flag third; after second; click; wait 3; need has honey; wait 4; market end; wait 3" &
play d "cart save; fast 2; after full; wait 6; join 127.0.0.1; until 4; shop grocery; need has oil; go -2 -15; need has honey; wait 4; market end; wait 3" &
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
