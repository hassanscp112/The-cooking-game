#!/bin/bash
# What friends can do with each other at the pond, no screen, each part with a kitchen of its own:      tests/pond_friends.sh      (about 3 minutes, two or three parts at once: more is too much for one computer)
# PARTS="old slap" runs only these.
#   old    one has the old carp on the line, the other holds on round the waist: together they get it, and both sit down
#   alone  nobody helps: after 15 seconds it must still be on the line, and pull the cook along
#   slap   a swing with a fish pushes the friend away
#   carry  one takes the giant by its bow, the other by its tail, they carry it a little and put it down: it lies at the same place for both
#   kettle both pull at its kettle until it is off: both have the same clean fish and the same kettle
#   fling  a strong last pull on a big fish: it flies over the head, and the friend behind catches it with empty hands
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { [[ " ${PARTS:-old alone slap fling carry kettle} " == *" $1 "* ]] || return; mkdir -p "$T/$1"; timeout 70 ${GODOT:-godot} --headless --max-fps 60 res://tests/pond.tscn -- "$T/$1" "$3" > "$T/$1/$2" 2>&1; }
play old a "start; port; until 2; bait cooked; rod 0; jetty 0.5; wait .3; cast; near 3; fish 25; down; drag 0 .35 .12; land 30; cook; wait 1; cook; pond" &
play old b "wait 1; meet; until 2; wait 4; jetty 2.6; hold 30; cook; wait 0.4; cook; pond" &
play alone a "start; bait cooked; rod 0; jetty 0.5; wait .3; cook; cast; near 3; fish 25; down; drag 0 .35 .12; land 15; cook; pond" &
wait
play slap a "start; port; until 2; go -12.6 -2.6; wait 9; cook; pond" &
play slap b "wait 1; meet; until 2; wait 2; beside 1.2; wait .2; have catch_big; wait 1; beside 1.2; wait .3; cook; slap; cook; wait 1; cook; pond" &
play fling a "start; port; until 2; bait dough; rod 0; jetty 0.4; wait .3; cast; near 2; fish 25; lift; wait .4; pond; wait .4; pond; wait 1.5; pond" &
play fling b "wait 1; meet; until 2; wait 2; jetty 2.4; look 0 0.5; wait .3; catch 25; pond" &
wait
play carry a "start; port; giant -14.4 -1.3 1.2 0.1; until 2; wait 2; see_giant -0.9 0.9; click; wait 3; walk 0 1 1.0; wait 1; giant; click; wait 4; giant" &
play carry b "wait 1; meet; until 2; wait 2; see_giant 0.45 0.9; click; wait 3; walk 0 -1 1.0; wait 1.5; giant; wait 1; click; wait 3; giant" &
PULLS="drag 0 0.26 0.3; wait 0.3; drag 0 0.26 0.3; wait 0.3; drag 0 0.26 0.3; wait 0.3"
play kettle a "start; port; giant -14.4 -1.3 1.2 0.1; until 2; wait 2; see_giant -0.95 0.8; down; wait 4; $PULLS; cook; up; wait 6; things" &
play kettle b "wait 1; meet; until 2; wait 2; see_giant -0.95 0.8 -1; down; wait 4; $PULLS; cook; up; wait 6; things" &
wait
grep -hE "SCRIPT ERROR|rpc|res://.*gd:[0-9]" "$T"/*/* | sort | uniq -c | sort -rn | head -12
for f in "$T"/*/[ab]; do echo "== ${f#$T/}"; grep -E "^(CAUGHT|HELD ON|POND|BITE|LAND|JOB|COOK|HELD|HARD|GIANT|STEP|THING [0-9]+ (mangar|used_cauldron))" "$f" | grep -v "^STEP [0-9.]* tugs" | sed 's/ f[0-9]:.*//'; done
echo "$T"
