#!/bin/bash
# The host sits alone behind the slate, so the world waits. A friend comes in all the same, and then it goes on.
#      ease/tests/waits_two.sh      (about 30 seconds, nothing else may run)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout 60 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; wait 1; page pause; wait 1; until 2; wait 1; paused; wait 4; paused; wait 2" a &
sleep 1.5
play "wait 3; join 127.0.0.1; until 2; wait 1; paused; page pause; wait .5; paused; wait 5" b &
wait
grep -hE "SCRIPT ERROR|CUT" "$T/a" "$T/b"
n=$(grep -h "^PAUSED" "$T/a" "$T/b" | grep -c "PAUSED false with 2")
[ "$n" = 4 ] && echo "fine" || { echo "WRONG: $n of 4"; grep -h "^PAUSED" "$T/a" "$T/b"; }
rm -r "$T"; [ "$n" = 4 ]
