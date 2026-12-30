#!/bin/bash
# Two players at the hanging pot, no screen: one pushes it and stirs, both must see it swing and come to rest, and the ladle leaning in it.
#   tests/pot_two.sh      (about 25 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 50 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; go 0 3.24; until 2; wait 1.5; to .1 .93 3.87; wait .5; down; wait .5; drag 0 -.25 .5; swing; up; wait .4; swing; wait .5; swing; wait 1; on ladle .3 0 .4 .35; click; wait .8; to 0 .85 4.16; wait .3; down; wait .5; circle .06 1 1.2; swing; up; wait .5; click; wait 9; swing; to 0 1.24 4.16 .3; wait .3; down; wait .8; drag 0 -.5 .8; wait .6; up; wait 3; swing; say" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; go 0 5.1; wait 3.0; swing; wait .4; swing; wait .5; swing; wait 4.1; swing; wait 11; swing; wait 6.5; swing; say" b &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b"
echo "the one who pushes"; grep SWING "$T/a"; grep " ladle " "$T/a"; echo "the other"; grep SWING "$T/b"; grep " ladle " "$T/b"
python3 - "$T/a" "$T/b" <<'P'
import re, sys
def lift(f): return [float(re.search(r'lift ([-\d.]+)', l)[1]) for l in open(f) if l.startswith('SWING')][-1]
def swings(f): return [tuple(map(float, re.search(r"SWING \(([-\d.]+), ([-\d.]+)\)", l).groups())) for l in open(f) if l.startswith("SWING")]
def ladle(f): return [list(map(float, re.search(r"\(([^)]*)\)", l)[1].split(","))) for l in open(f) if re.match(r"\d+ ladle ", l)][0]
a, b = swings(sys.argv[1]), swings(sys.argv[2])
far = lambda s: max((x * x + z * z) ** .5 for x, z in s[:3])
apart = max(abs(p - q) for p, q in zip(ladle(sys.argv[1]), ladle(sys.argv[2])))
print("hoisted by %.3f and %.3f m" % (lift(sys.argv[1]), lift(sys.argv[2])))
print("pushed %.3f and %.3f m, at the end %.3f and %.3f m, ladles %.3f m apart" % (far(a), far(b), far(a[-1:]), far(b[-1:]), apart))
sys.exit(0 if far(a) > .05 and far(b) > .05 and far(a[-1:]) < .02 and far(b[-1:]) < .02 and apart < .03 and lift(sys.argv[1]) > .1 and abs(lift(sys.argv[1]) - lift(sys.argv[2])) < .001 else "They do not see the same.")
P
r=$?; rm -r "$T"; exit $r
