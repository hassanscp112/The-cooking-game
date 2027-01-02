#!/bin/bash
# Two cooks at one cart: each shows something, and both see both signs. After some seconds they are gone.
#      ease/tests/show_two.sh      (half a minute, nothing else may run. KEEP=DIR keeps the logs)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 90 godot --headless --max-fps 60 res://evening/tests/friends_play.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
play a "cart save; start; calm; until 2; wait 1; on carrot; show; flag one; after two; wait 1; shown 1; flag three; wait 7; shown 2; flag four; until 1" &
play b "cart save; wait 2; join 127.0.0.1; until 2; after one; pgo end_right; wait .3; on onion; show; wait .5; flag two; wait .5; shown 1; after three; after four; shown 2" &
wait
grep -hE "SCRIPT ERROR|NEVER SEEN|rpc" "$T"/*.log | sort | uniq -c | head
ok=1
is() { [ "$(grep -h "^SHOWN $2 " "$T/$1.log")" = "SHOWN $2 $3" ] || { ok=0; echo "WRONG $1: '$(grep -h "^SHOWN $2 " "$T/$1.log")' and not '$3'"; }; }
is a 1 "0:thing:Carrot 1:thing:Onion"; is b 1 "0:thing:Carrot 1:thing:Onion"; is a 2 ""; is b 2 ""
[ -n "$KEEP" ] && mkdir -p "$KEEP" && cp "$T"/*.log "$KEEP"; rm -r "$T"; [ $ok = 1 ] && echo "fine"
