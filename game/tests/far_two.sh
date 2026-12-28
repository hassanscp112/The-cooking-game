#!/bin/bash
# Friends through the internet, with a pretended one (tests/far_stand_in.gd: late, shuffled and lost packets).
#   tests/far_two.sh together   one friend comes with the code, one over Wi-Fi; all three press and carry, then the tables are compared
#   tests/far_two.sh cut        the internet breaks off for a friend, who comes back by themselves; then the host does goodbye
#   tests/far_two.sh slow       a weak phone stands still for 12 s while it builds the kitchen, and is not thrown out;
#                               then its line breaks, and it is back before the host noticed: once, not as two cooks
#   tests/far_two.sh older      two friends with another version, by code and over Wi-Fi: both sides are told, nobody gets in
#   tests/far_two.sh wrong      wrong codes, no internet, and a host without internet whom Wi-Fi friends still reach
# Without a word: all five, one after the other. Needs `godot` on the path; about 25 seconds each.
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
if [ -z "$1" ]; then for t in together cut slow older wrong; do "tests/$(basename "$0")" $t || exit 1; done; exit 0; fi
T=$(mktemp -d); mkdir "$T/signs"
export COOKING_FAR=res://tests/far_stand_in.gd COOKING_SIGNS="$T/signs"
play() { timeout 60 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
bad() { echo "$1: $2"; tail -n 25 "$T"/?; rm -r "$T"; exit 1; }
need() { grep -qE "$2" "$T/$1" || bad "$1" "should say: $2"; }

case $1 in
together)
	play "start; net s; untilcode; net o; until 3; wait .5; go 3.87 0.15; on dough .4 0 .03 0; down; wait .5; drag .1 .05 .4; drag -.1 0 .3; up; wait .5; go 0 -1.05; on bowl#0 .3 .078 .07 0; click; wait .4; to .1 1 .25 .4; click; meet put 3; wait 2; sum; net e; wait 3" a &
	sleep 0.5
	play "wait 1; joinsign; until 3; wait 9; on bowl#0 .3 .078 .07 0; click; wait .4; to .3 1 .45 .3; click; wait .4; to 0 1 .6; meet put 3; wait 2; sum; net e; wait 3" b &
	sleep 0.3
	play "wait 2.5; join 127.0.0.1; until 3; meet put 3; wait 2; sum; net e; wait 3" c &
	wait
	need a "NET s hosting true .* code  reaching true"
	need a "NET o hosting true .* code [0-9]{6} reaching false"
	need a "NET e .*near1.*far1"
	need b "NET e .*online true code [0-9]{6}.*far1"
	need c "NET e .*online true code [0-9]{6}"
	python3 - "$T/a" "$T/b" "$T/c" <<'P' || bad all "the tables are different"
import re, sys
def table(f):
    line = [l for l in open(f) if l.startswith("SUM")]
    if not line: sys.exit("no table from " + f)
    head, things = line[0].split("|")
    return float(re.search(r"dough ([\d.]+)", head)[1]), int(re.search(r"presses (\d+)", head)[1]), [tuple(map(float, x.split(","))) for x in re.findall(r"\(([^)]*)\)", things)]
t = [table(f) for f in sys.argv[1:]]
ok = True
for n, o in zip("bc", t[1:]):
    far = max(max(abs(p - q) for p, q in zip(x, y)) for x, y in zip(t[0][2], o[2]))
    print("host and %s: dough %.2f and %.2f, presses %d and %d, things at most %.3f m apart" % (n, t[0][0], o[0], t[0][1], o[1], far))
    ok = ok and abs(t[0][0] - o[0]) < 1.5 and t[0][1] == o[1] and o[1] > 0 and far < 0.03
sys.exit(not ok)
P
	;;
cut)
	play "start; untilcode; until 2; net 1; until 1; net 2; until 2; net 3; wait 8; leave; wait .5; net 4" a &
	sleep 0.5
	play "joinsign; until 2; wait 1; deaf 1; untilout; net 1; wait 7; net 2; wait 6; net 3" b &
	wait
	need a "NET 1 .*cooks 2"; need a "NET 2 .*cooks 1"; need a "NET 3 .*cooks 2"; need a "NET 4 hosting false .*here false"
	need b "NET 1 .*online false"; need b "NET 2 .*online true .*cooks 2"; need b "NET 3 .*here false note 'Your friend closed the kitchen.'"
	;;
slow)
	play "start; untilcode; until 2; wait 13; net 1; wait 6; net 2; wait 9; net 3" a &
	sleep 0.5
	play "joinsign; until 2; freeze 12; wait 1.5; net 1; wait 2; deaf 1; doze; wait 3.5; net 2; wait 9; net 3" b &
	wait
	for i in 1 2 3; do need a "NET $i .*cooks 2 .*far1"; need b "NET $i .*online true .*cooks 2"; done
	[ "$(grep -c "LINE CUT" "$T/b")" = 1 ] || bad b "the line should break once, by itself never"
	;;
older)
	play "start; untilsaid Bo; untilsaid Cy; wait 1; net 3; wait 2" a &
	sleep 0.5
	COOKING_VERSION=hands-0 HOSTNAME=Bo play "wait 1; joinsign; wait 5; net 1" b &
	COOKING_VERSION=hands-0 HOSTNAME=Cy play "wait 8; join 127.0.0.1; wait 3; net 1" c &
	wait
	need a "SAID Bo needs the same version of the game."; need a "SAID Cy needs"; need a "NET 3 hosting true .*cooks 1 .*near0.*far0"
	for f in b c; do need $f "NET 1 .*online false .*note 'Both need the same version of the game.'"; done
	;;
wrong)
	COOKING_OFFLINE=1 play "start; wait 2; net 1; until 2; wait .8; net 2; wait 3" a &
	sleep 0.5
	play "wait 1; join 123456; wait 1; net 1; join 127.0.0.1; until 2; wait 1; net 2; wait 1.5" b &
	COOKING_OFFLINE=1 play "wait 1; join 654321; wait 1; net 1" c &
	wait
	need a "NET 1 hosting true .*code  reaching false"; need a "NET 2 .*cooks 2"
	need b "NET 1 .*note 'No kitchen has that code.'"; need b "NET 2 .*online true"
	need c "NET 1 .*note 'No internet. Same Wi-Fi still works.'"
	;;
esac
grep -hE "SCRIPT ERROR|checksum|Epic doesn.t know" "$T"/? && bad all "errors"
echo "far_two $1: good"; rm -r "$T"
