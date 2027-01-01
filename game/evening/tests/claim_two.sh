#!/bin/bash
# Two cooks at one cart: each puts the own sign on a slip, and both see both, as does one who comes later. Somebody who goes takes the sign along.
#      evening/tests/claim_two.sh      (half a minute, nothing else may run. KEEP=DIR keeps the logs)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 90 godot --headless --max-fps 60 res://evening/tests/friends_play.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
play a "cart save; fast 3; start; calm; until 2; order wanderer double; order lantern margherita; need sits 2; flag laid; wait 1; take 1; wait 4; signs 1; need cooks 3; wait 4; signs 2; until 2; wait 1; signs 3; wait 9" &
play b "cart save; fast 3; wait 2; join 127.0.0.1; until 2; after laid; wait .5; take 2; wait 4; signs 1; flag both; need cooks 3; wait 4; signs 2; after seen; wait 1" &
play c "cart save; fast 3; after both; join 127.0.0.1; until 3; wait 4; signs 2; flag seen; until 2; wait 1; signs 3" &
wait
grep -hE "SCRIPT ERROR|NEVER SEEN|rpc" "$T"/*.log | sort | uniq -c | head
ok=1
is() { [ "$(grep -h "^SIGNS $2 " "$T/$1.log")" = "SIGNS $2 $3" ] || { ok=0; echo "WRONG $1: '$(grep -h "^SIGNS $2 " "$T/$1.log")' and not '$3'"; }; }
is a 1 "0 1"; is b 1 "0 1"; is a 2 "0 1"; is b 2 "0 1"; is c 2 "0 1"; is a 3 "0 -"; is c 3 "0 -"
[ -n "$KEEP" ] && mkdir -p "$KEEP" && cp "$T"/*.log "$KEEP"; rm -r "$T"; [ $ok = 1 ] && echo "fine"
