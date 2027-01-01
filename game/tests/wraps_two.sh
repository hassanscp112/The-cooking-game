#!/bin/bash
# A friend's hand on a bread that closes round its meat: the guest takes a flat bread and presses once at the tower's pan, the host fills one in the same way,
# and a third comes when both have theirs. Every fist has to be round the lower end of its wrap, also as the others see it.
#   tests/wraps_two.sh            (needs `godot` on the path; about 50 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 70 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
fill() { echo "go 4.94 -1.05; to 4.896 1.08 -1.802 .3; wait .6; click; wait 1; go $1; to 5.025 .392 .2 .3; wait .6; click; wait 2; look 1"; }
play "start; hour 12; panful 1 420 chicken; until 2; wait 2; $(fill "4.98 -.55" | sed 's/; look 1//'); until 3; wait 6; fists; wait 4" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait 8; $(fill "4.40 .60" | sed 's/; look 1//'); until 3; wait 6; fists; wait 3" b &
sleep 0.5
play "wait 24; join 127.0.0.1; until 3; wait 6; fists; wait 2" c &
wait
grep -hE "SCRIPT ERROR|push_error" "$T"/?
bad=0
for n in a b c; do
	echo "$n: $(grep -a '^FIST' "$T/$n" | tr '\n' ';')"
	[ "$(grep -ac '^FIST' "$T/$n")" = 2 ] || { echo "$n should see two wraps in hands"; bad=1; }
	awk '/^FIST/ && ($5 != "true" || $7 > 0.02) { print "not round its handle: " $0; x = 1 } END { exit x }' "$T/$n" || bad=1
done
[ $bad = 1 ] && tail -n 5 "$T"/?; rm -r "$T"; exit $bad
