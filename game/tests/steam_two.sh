#!/bin/bash
# Friends through Steam, with a pretended one (tests/steam_stand_in.gd: late, shuffled and lost packets).
#   tests/steam_two.sh together  one friend picks the kitchen in the list, one accepts an invitation while cooking alone; all press and carry, then the tables are compared
#   tests/steam_two.sh cut       a friend's line breaks and they come back by themselves; then the host says goodbye
#   tests/steam_two.sh wrong     a closed kitchen, Steam not running, and a kitchen on Steam that Wi-Fi friends reach as well
# Without a word: all three. About a minute.
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
if [ -z "$1" ]; then
	own() { unshare -rn python3 -I -c 'import fcntl, os, socket, struct, sys
fcntl.ioctl(socket.socket(socket.AF_INET, socket.SOCK_DGRAM), 0x8914, struct.pack("16sh", b"lo", 0x41))
os.execvp(sys.argv[1], sys.argv[1:])' "$@"; }
	if ! own true 2>/dev/null; then for t in together cut wrong; do "tests/$(basename "$0")" $t || exit 1; done; exit 0; fi
	own "tests/$(basename "$0")" together || exit 1                    # three players already fill a small machine
	for t in cut wrong; do own "tests/$(basename "$0")" $t & P+=($!); done
	ok=0; for p in "${P[@]}"; do wait $p || ok=1; done; exit $ok
fi
T=$(mktemp -d); mkdir "$T/lobbies"
export COOKING_STEAM=res://tests/steam_stand_in.gd COOKING_LOBBIES="$T/lobbies"
play() { COOKING_WHO=$3 timeout 80 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
bad() { echo "$1: $2"; [ -n "$KEEP" ] && cp "$T"/? "$KEEP"; grep -hE "SCRIPT ERROR" -A4 "$T"/? | head -20; grep -HE "^(NET|FRIENDS|ASKED|INVITED|SUM|T)" "$T"/? | cut -c1-400; rm -r "$T"; exit 1; }
need() { grep -qE "$2" "$T/$1" || bad "$1" "should say: $2"; }

case $1 in
together)
	play "start; untilplays 76561190000000003; invite 76561190000000003; friends i; until 3; wait 1; go 3.87 0.15; on dough .4 0 .03 0; down; wait .5; drag .1 .05 .4; drag -.1 0 .3; up; wait .5; go 0 -1.05; on bowl#0 .3 .078 .07 0; click; wait .4; to .1 1 .25 .4; click; meet put 3; wait 2; sum; net e; meet end 3; wait 1" a 1 &
	play "wait 2; joinfound Pal 1; until 3; wait 9; on bowl#0 .3 .078 .07 0; click; wait .4; to .3 1 .45 .3; click; wait .4; to 0 1 .6; meet put 3; wait 2; sum; net e; meet end 3" b 2 &
	play "start; sayyes; until 3; meet put 3; wait 2; sum; net e; meet end 3" c 3 &
	wait
	need a "FRIENDS i .*Pal 2.*Pal 3.*may invite true"; grep -q "FRIENDS i.*Pal 4" "$T/a" && bad a "Pal 4 is not online"
	need a "NET e hosting true .*cooks 3.*far2"
	need b "NET e hosting false online true .*cooks 3"
	need c "ASKED by Pal 1"; need c "NET e hosting false online true .*cooks 3"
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
	play "start; until 2; net 1; until 1; net 2; until 2; net 3; wait 8; leave; wait .5; net 4" a 1 &
	play "wait 1; joinfound Pal 1; until 2; wait 1; deaf 1; untilout; net 1; wait 7; net 2; wait 4; net 3" b 2 &
	wait
	need a "NET 1 .*cooks 2"; need a "NET 2 .*cooks 1"; need a "NET 3 .*cooks 2"; need a "NET 4 hosting false .*here false"
	need b "NET 1 .*online false"; need b "NET 2 .*online true .*cooks 2"; need b "NET 3 .*here false note 'Your friend closed the kitchen.'"
	[ -z "$(ls "$T/lobbies")" ] || bad all "a lobby was left behind"
	;;
wrong)
	play "start; until 2; wait 1; friends i; net 2; wait 5" a 1 &
	play "wait 1; join steam:109775240000000999; wait 1.5; net 1; wait 6; friends l; joinfound Pal 1; until 2; wait 1; net 2; wait 1.5" b 2 &
	COOKING_STATUS=2 play "wait 1; join steam:109775240000000999; wait 1; net 1; friends n" c 3 &
	wait
	need a "NET 2 .*cooks 2"
	need b "NET 1 .*note 'That kitchen is closed.'"; need b "NET 2 .*online true"
	need c "NET 1 .*note 'Steam isn't running.'"; need c "FRIENDS n \[\] may invite false"
	;;
esac
grep -hE "SCRIPT ERROR|checksum|Epic doesn.t know" "$T"/? && bad all "errors"
[ -n "$KEEP" ] && cp "$T"/? "$KEEP"
echo "steam_two $1: good"; rm -r "$T"
