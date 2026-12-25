#!/bin/bash
# Three players over Epic's real service, each a guest of its own. Needs internet and the keys (tools/online/get.sh).
#   tests/epic_real.sh together   they come with the code, a dough is pressed, the lumps are compared; a wrong code is refused. Half a minute
#   tests/epic_real.sh sleep      a friend stands still for 11 s like a sleeping phone and comes back by themselves. Two minutes
cd "$(dirname "$0")/.."
[ -f online/keys.cfg ] || { echo "no keys here, see tools/online/README.md"; exit 1; }
if [ -z "$1" ]; then for t in together sleep; do "tests/$(basename "$0")" $t || exit 1; done; exit 0; fi
T=$(mktemp -d)
play() { H="$T/home_$2"; mkdir -p "$H"; exec timeout 110 env HOME="$H" XDG_DATA_HOME="$H/d" XDG_CONFIG_HOME="$H/c" XDG_CACHE_HOME="$H/k" godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
bad() { echo "$1: $2"; grep -hE "^NET|^SUM|LINE CUT|SCRIPT ERROR|\[ERROR\]" "$T"/? | cut -c1-200; rm -r "$T"; exit 1; }
need() { grep -qE "$2" "$T/$1" || bad "$1" "should say: $2"; }
code() { for i in $(seq 60); do c=$(grep -oE "^NET code .* code [0-9]{6}" "$T/a" 2>/dev/null | grep -oE "[0-9]{6}$"); [ -n "$c" ] && return; sleep .5; done; bad a "no code from Epic"; }

case $1 in
together)
	play "start; untilcode; net code; until 3; wait .5; go 3.87 0.15; on dough .4 0 .03 0; down; wait .5; drag .1 .05 .4; drag -.1 0 .3; up; wait .5; meet put 3; wait 2; sum; net e; meet end 3; wait 1" a &
	code
	play "join $c; until 3; meet put 3; wait 2; sum; net e; meet end 3" b &
	play "join 100001; wait 5; net w; join $c; until 3; meet put 3; wait 2; sum; net e; meet end 3" c &
	wait
	need a "NET e hosting true .*cooks 3.*far2"; need b "NET e .*online true .*cooks 3"; need c "NET e .*online true .*cooks 3"
	need c "NET w .*note 'No kitchen has that code.'"
	python3 - "$T/a" "$T/b" "$T/c" <<'P' || bad all "the dough is different"
import re, sys
t = [re.search(r"^SUM dough ([\d.]+) .*presses (\d+)", open(f).read(), re.M).groups() for f in sys.argv[1:]]
print("dough and presses:", t)
sys.exit(not all(abs(float(o[0]) - float(t[0][0])) < 1.5 and o[1] == t[0][1] != "0" for o in t))
P
	;;
sleep)
	play "start; untilcode; net code; until 2; wait 56; net 1; leave; wait .5" a &
	code
	play "join $c; until 2; net 0; wait 33; net 1; wait 14" b &
	until grep -q "^NET 0" "$T/b" 2>/dev/null; do jobs -r | grep -q . || bad b "never came in"; sleep .5; done
	sleep 23                                              # for the first 20 s everybody may stand still
	g=$(pgrep -x godot -f -a | grep "join $c" | cut -d" " -f1 | head -1); [ -n "$g" ] || g=$(pgrep -f "^godot .*join $c" | head -1)
	[ -n "$g" ] || bad b "not found"
	kill -STOP $g; sleep 11; kill -CONT $g
	wait
	need b "LINE CUT"; need a "NET 1 .*cooks 2 .*far1"; need b "NET 1 .*online true .*cooks 2"
	;;
esac
grep -hE "SCRIPT ERROR" "$T"/? && bad all "errors"
echo "epic_real $1: good"; rm -r "$T"
