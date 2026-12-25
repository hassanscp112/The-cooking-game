#!/bin/bash
# What friends can do with each other at the pond, no screen, each part with a kitchen of its own:      tests/pond_friends.sh      (about 60 seconds)
# PARTS="old slap" runs only these.
#   old    one has the old carp on the line, the other holds on round the waist: together they get it, and both sit down
#   alone  nobody helps: it must not come in, and pull the cook along
#   slap   a swing with a fish pushes the friend away
#   fling  a strong last pull on a big fish: it flies over the head, and the friend behind catches it with empty hands
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { [[ " ${PARTS:-old alone slap fling} " == *" $1 "* ]] || return; mkdir -p "$T/$1"; timeout 70 ${GODOT:-godot} --headless --max-fps 60 res://tests/pond.tscn -- "$T/$1" "$3" > "$T/$1/$2" 2>&1; }
play old a "start; port; until 2; bait cooked; rod 0; jetty 0.5; wait .3; cast; near 3; fish 25; down; drag 0 .35 .12; land 30; cook; wait 1; cook; pond" &
play old b "wait 1; meet; until 2; wait 4; jetty 2.6; hold 30; cook; wait 0.4; cook; pond" &
play alone a "start; bait cooked; rod 0; jetty 0.5; wait .3; cook; cast; near 3; fish 25; down; drag 0 .35 .12; land 15; cook; pond" &
play slap a "start; port; until 2; go -10 -3; wait 9; cook; pond" &
play slap b "wait 1; meet; until 2; wait 2; beside 1.2; wait .2; have catch_big; wait 1; beside 1.2; wait .3; cook; slap; cook; wait 1; cook; pond" &
play fling a "start; port; until 2; bait dough; rod 0; jetty 0.4; wait .3; cast; near 2; fish 25; lift; wait .4; pond; wait .4; pond; wait 1.5; pond" &
play fling b "wait 1; meet; until 2; wait 2; jetty 2.4; look 0 0.5; wait .3; catch 25; pond" &
wait
grep -hE "SCRIPT ERROR|rpc|res://.*gd:[0-9]" "$T"/*/* | sort | uniq -c | sort -rn | head -12
for f in "$T"/*/[ab]; do echo "== ${f#$T/}"; grep -E "^(CAUGHT|HELD ON|POND|BITE|LAND|JOB|COOK|HELD|HARD|STEP)" "$f" | sed 's/ f[0-9]:.*//'; done
echo "$T"
