#!/bin/bash
# Two players on this machine: they throw an onion to each other, and one shoves the other.
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 40 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; wait .5; on onion .3; click; wait .5; go -4 1.9; friend .3; wait .8; where start; click; wait 1.2; where thrown; friend .2; wait 2; where caught; wait 1.4; where shoved; hop; wait .2; where hop; wait 1.6" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; go -0.8 1.9; wait .3; friend .3; wait 2.4; where got; friend .1; click; wait .8; where back; go -2.6 1.9; friend .2; wait .1; where near; click; wait .1; where push; wait .5; where after; wait .9; where hop; wait .1; where hop; wait .1; where hop; wait .5" b &
wait
grep -hE "SCRIPT ERROR|rpc|ERROR: " "$T/a" "$T/b" | grep -v 'still in use'
echo A; grep -h WHERE "$T/a"; echo B; grep -h WHERE "$T/b"
rm -r "$T"
