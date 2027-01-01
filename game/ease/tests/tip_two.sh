#!/bin/bash
# Two cooks: the one who came in tips the big pot, and lets go halfway. Then the host tips the rest out. Both see it tip, and the same is left in it.
#      ease/tests/tip_two.sh      (half a minute, nothing else may run. KEEP=DIR keeps the logs)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 120 godot --headless --max-fps 60 res://evening/tests/friends_play.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
at="beside 39803 0.1 1.0; on 39803 .3 0.05 0.2 0.28; wait .5"
play a "cart save; start; calm; fill 39803 water=14000 tomato=1000; until 2; wait 1; bigpot 1; flag one; after two; bigpot 2; after three; wait 1.5; bigpot 3; $at; down; wait 4; bigpot 4; flag four; wait 2.5; up; wait 1.5; bigpot 5; flag five; until 1" &
play b "cart save; wait 2; join 127.0.0.1; until 2; after one; $at; bigpot 1; down; wait 3.3; bigpot 2; flag two; up; flag three; wait 1.5; bigpot 3; after four; bigpot 4; after five; bigpot 5" &
wait
grep -hE "SCRIPT ERROR|NEVER SEEN|rpc" "$T"/*.log | sort | uniq -c | head
ok=1
got() { grep -h "^BIGPOT $2 " "$T/$1.log" | cut -d' ' -f"$3"; }
for w in a b; do [ "$(grep -c "^BIGPOT [1-5] " "$T/$w.log")" = 5 ] || { echo "WRONG: $w didn't get to the end"; tail -5 "$T/$w.log"; rm -r "$T"; exit 1; }; done
is() { [ "$(($1))" = 1 ] || { ok=0; echo "WRONG $2: $(grep -h "^BIGPOT" "$T/a.log" | tr '\n' ';') friend: $(grep -h "^BIGPOT" "$T/b.log" | tr '\n' ';')"; }; }
abs() { echo "${1#-}"; }
is "$(got a 1 4) > 14000 && $(got b 1 4) > 14000" "full at first"
is "$(abs "$(got b 2 3)") > 40 && $(abs "$(got a 2 3)") > 40" "the friend tips it, both see it"
is "$(got a 3 3) == 0 && $(got b 3 3) == 0" "let go, it hangs again"
is "$(got a 3 4) > 300 && $(got a 3 4) < 14900 && $(got a 3 4) - $(got b 3 4) < 400 && $(got b 3 4) - $(got a 3 4) < 400" "the same is left"
is "$(abs "$(got a 4 3)") > 90 && $(abs "$(got b 4 3)") > 90" "the host tips it, both see it"
is "$(got a 5 4) < 60 && $(got b 5 4) < 60 && $(got a 5 3) == 0 && $(got b 5 3) == 0" "empty, and it hangs again"
[ -n "$KEEP" ] && mkdir -p "$KEEP" && cp "$T"/*.log "$KEEP"; rm -r "$T"; [ $ok = 1 ] && echo "fine"
