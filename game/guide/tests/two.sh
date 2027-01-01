#!/bin/bash
# Two cooks, no screen: one can cook, the friend is shown how. The friend reads what comes next from the same pot, and why a traveler didn't like the
# soup, although only the host knows that. Nobody else reads anything.   guide/tests/two.sh
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 110 godot --headless --max-fps 60 res://guide/tests/two.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
# (on the board lies a carrot already, as in every test)
play a "fast 2; newcart; guide 0; wait 1; flag open; until 2; wait 2; after empty; water 3000; flag full; after next; comes wanderer; flag served; salty; says - 20; after done; wait 1" &
play b "fast 2; guide 1; after open; join 127.0.0.1; until 2; says fetch 60; flag empty; after full; says cut 40; guide 1 soup; flag next; after served; says salty 80; flag done; wait 1" &
wait
grep -hE "SCRIPT ERROR|^fine|^WRONG|the pot" -A1 "$T"/*.log | grep -vE "^--|^pace"
! grep -qE "WRONG|SCRIPT ERROR" "$T"/*.log && [ "$(grep -hc "^fine" "$T"/b.log)" = 3 ] && [ "$(grep -hc "^fine" "$T"/a.log)" = 1 ]
r=$?; [ $r = 0 ] && echo "both read what is theirs" || { echo "not as it should be"; tail -n 5 "$T"/a.log "$T"/b.log; }
[ -n "$KEEP" ] && cp "$T"/*.log "$KEEP" ; rm -r "$T"; exit $r
