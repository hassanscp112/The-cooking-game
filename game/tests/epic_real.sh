#!/bin/bash
# Three players over Epic's real service, each a guest of its own. Needs internet and the keys (tools/online/get.sh).
#   tests/epic_real.sh together   they come with the code, a dough is pressed, the lumps are compared; a wrong code is refused. Half a minute
#   tests/epic_real.sh sleep      a friend stands still for 11 s like a sleeping phone and comes back by themselves. Two minutes
#   tests/epic_real.sh early      a friend on a phone with an empty shader cache types the code the moment the menu is there: everything is drawn, needs xvfb.
#                                 Two and a half minutes without a graphics card, so only when asked for by name
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
[ -f online/keys.cfg ] || { echo "no keys here, see tools/online/README.md"; exit 1; }
if [ -z "$1" ]; then for t in together sleep; do "tests/$(basename "$0")" $t || exit 1; done; exit 0; fi
T=$(mktemp -d)
own() { H="$T/home_$1"; mkdir -p "$H"; exec timeout ${LONG:-110} env HOME="$H" XDG_DATA_HOME="$H/d" XDG_CONFIG_HOME="$H/c" XDG_CACHE_HOME="$H/k" "${@:2}" > "$T/$1" 2>&1; }
play() { own "$2" godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1"; }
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
early)
	export LONG=${EARLY:-600}
	play "start; untilcode; net code; until 2; meet in 2; go 3.87 0.15; on dough .4 0 .03 0; down; wait .5; drag .1 .05 .4; drag -.1 0 .3; up; wait .5; meet put 2; wait 2; sum; net e; meet end 2" a &
	code
	PHONE=1 own b xvfb-run -a -s "-screen 0 1280x720x24" godot --resolution 640x360 res://tests/epic_early.tscn -- "$T" "early; join $c; until 2; painted; meet in 2; meet put 2; wait 2; sum; net e; meet end 2" &
	wait
	grep -h "^STEP" "$T/b"
	need b "^EARLY [1-9]"; need a "presses [1-9]"; need b "presses [1-9]"; need b "STEP in the kitchen .*this cart 0"; need b "NET e .*online true .*cooks 2"; need a "NET e hosting true .*cooks 2.*far1"
	grep -q "LINE CUT" "$T/b" && bad b "the line was cut"
	[ "$(grep -ohE "presses [0-9]+" "$T/a" "$T/b" | sort -u | wc -l)" = 1 ] || bad all "the dough is different"
	;;
esac
grep -hE "SCRIPT ERROR" "$T"/? && bad all "errors"
echo "epic_real $1: good"; rm -r "$T"
