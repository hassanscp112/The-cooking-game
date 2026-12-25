#!/bin/bash
# Three cooks cut different things at the same moment, each with a knife of their own: two side by side at the two boards, one at the butcher's block.
# Then each sweeps up what they cut, and the two at the counter tip it into the pot. Nobody may get the pieces, or the knife, of somebody else.
#   tests/knives_three.sh [FOLDER]       (needs `godot` on the path; about 35 seconds. With a folder the output stays there)
cd "$(dirname "$0")/.."
T=${1:-$(mktemp -d)}; mkdir -p "$T"; rm -f "$T"/*
play() { timeout 90 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
# cook KNIFE FOOD(number) SPOT WAY: walks there, takes the knife, waits for the others and cuts
play "start; clear; ${BOARD:-} new carrot -.40 1.06 -.45 90; new potato -1.12 1.06 -.47 90; new onion 4.62 .96 -.98 0; wait .6; things; until 3; meet away 3;
	go -.40 -1.12; wait .8; go -.40 -1.12; wait .3; on 11 .3; wait .2; click; wait 1; where took; on 7001 .3 0 .02 -.07; wait .3; meet cut 3; see; down; wait .3; see; drag -.55 0 2.4; see; up; wait .6; foods; meet swept 3;
	to -.40 1.034 -.45 .3; wait .3; click; wait 1.6; see; on pot .4; wait .4; click; wait 2; see; meet end 3; wait 1.5; foods; where end; tools; wait 2" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 3; meet away 3;
	go -1.12 -1.12; wait .8; go -1.12 -1.12; wait .3; on 6004 .3; wait .2; click; wait 1; where took; on 7002 .3 0 .02 0; wait .3; meet cut 3; see; down; wait .3; see; drag -.40 0 2.4; see; up; wait .6; foods; meet swept 3;
	to -1.12 1.034 -.47 .3; wait .3; click; wait 1.6; see; on pot .4; wait .4; click; wait 2; see; meet end 3; wait 1.5; foods; where end; tools; wait 1" b &
sleep 0.5
play "wait 2; join 127.0.0.1; until 3; wait 1;
	go -.76 -1.12; on 6003 .3; wait .2; click; wait 1; where took; go 3.92 -.98; meet away 3; on 7003 .4 0 .03 0; wait .3; meet cut 3; see; down; wait .3; see; drag -.40 0 2.4; see; up; wait .6; foods; meet swept 3;
	on 7003 .3; wait .3; click; wait 1.6; see; meet end 3; wait 1.5; foods; where end; tools; wait 1" c &
wait
grep -hE "SCRIPT ERROR|rpc" -A2 "$T"/?
