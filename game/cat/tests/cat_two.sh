#!/bin/bash
# Three players on this machine, no screen. The second one pets the kitten and goes to the other end: it follows. The third one comes late.
# Then everybody must see the same kitten in the same place.
#   cat/tests/cat_two.sh            (needs `godot` on the path; about 25 seconds)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout 60 godot --headless --max-fps 60 res://cat/tests/film.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; clear carrot onion mushroom meat; until 2; wait 2.5; go -2.0 -1.0; wait 3; catsay; until 3; wait 11.5; catsay; wait 2" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; go -0.4 -1.1; wait .3; oncat; wait .3; click; wait 1.5; catsay; go 1.1 -1.1; until 3; wait 11; catsay; wait 2" b &
play "wait 7.5; join 127.0.0.1; until 3; wait 11; catsay; wait 2" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b" "$T/c"
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import re, sys
def cats(f):
    r = [(float(m[1]), float(m[2]), m[3], m[4], int(m[5])) for m in re.finditer(r"CAT at (\S+) (\S+) pose (\S+) .*? face (\S+) fond (\d+)", open(f).read())]
    if not r: sys.exit("no kitten in " + f + "\n" + open(f).read()[-1500:])
    return r
a, b, c = map(cats, sys.argv[1:])
for n, x in zip("abc", (a, b, c)): print(n, x)
petted, end = b[0], [x[-1] for x in (a, b, c)]
far = max(max(abs(p[0] - q[0]), abs(p[1] - q[1])) for p in end for q in end)
bad = []
if petted[3] != "happy": bad.append("the guest's stroke didn't make it happy")
if len({x[4] for x in end}) != 1 or end[0][4] in (0, 1): bad.append("they don't agree that it likes the guest best")
if far > 0.03: bad.append("they see it in different places")
if end[0][0] < 0.3: bad.append("it didn't follow the guest")
print("the kitten at most %.3f m apart" % far)
sys.exit("\n".join(bad) if bad else 0)
P
r=$?; [ -n "$KEEP" ] && cp "$T"/? "$KEEP"; rm -r "$T"; exit $r
