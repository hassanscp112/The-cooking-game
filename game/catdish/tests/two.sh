#!/bin/bash
# Three players on this machine, no screen. The host throws meat, carrots, mushrooms and a bone into the cats' dish and pours soup on it, the second one
# puts a chicken bone in by hand. The third one comes late, while the cats are eating. Everybody must see the same food in there, and the cats at it, and nothing in the end.
#   catdish/tests/two.sh            (needs `godot` on the path; about 50 seconds)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout 110 godot --headless --max-fps 60 res://catdish/tests/film.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; freeze 1; whole meat 1 carrot 3 mushroom 4 bone 1; soup 600; give chicken_bone 3.0 1.7; wait 1; meet open 1; meet two 2; meet full 2; dish; meet hand 2; wait .5; dish; freeze 0; hungry; wait 7; dish; meet three 3; wait .6; freeze 1; meet late 3; wait .3; dish; meet seen 3; freeze 0; hungry; wait 25; hungry; wait 15; freeze 1; wait 4; meet end 3; dish; cats; wait 1" a &
sleep 0.5
play "once open 1; join 127.0.0.1; meet two 2; wait 1; meet full 2; dish; go 3.26 1.17; on chicken_bone; wait .3; click; wait .9; ondish; wait .3; click; wait 1.2; meet hand 2; wait .5; dish; wait 7; dish; meet three 3; meet late 3; wait .3; dish; meet seen 3; meet end 3; dish; cats; wait 1" b &
play "once hand 2; wait 6; join 127.0.0.1; meet three 3; meet late 3; wait .3; dish; meet seen 3; meet end 3; dish; cats; wait 1" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b" "$T/c" | sort | uniq -c
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import re, sys
def dish(f): return [(int(m[1]), int(m[2]), m[3]) for m in re.finditer(r"DISH (\d+) things, (\d+) ml, .*?: (\[.*\])", open(f).read())]
a, b, c = map(dish, sys.argv[1:])
bad = []
def same(what, *some):
    print("%-22s" % what, *("%d things %d ml   " % x[:2] for x in some))
    if max(x[0] for x in some) - min(x[0] for x in some) > 1 or max(x[1] for x in some) - min(x[1] for x in some) > 45: bad.append(what + ": they don't see the same in the dish")
if min(len(a), len(b)) < 5 or len(c) < 2: sys.exit("not all of them got to the end")
same("the host filled it", a[0], b[0]); same("the second added one", a[1], b[1]); same("they eat", a[3], b[3], c[0]); same("the end", a[4], b[4], c[1])
if a[1][0] != a[0][0] + 1: bad.append("the second one's bone isn't in there")
if a[4][0] or a[4][1]: bad.append("something is left")
for x in (b[3], c[0]):
    if x[2].count("eat") < 3: bad.append("a friend doesn't see them eat")
print("\n".join(bad) if bad else "fine")
sys.exit(1 if bad else 0)
P
r=$?; [ -n "$KEEP" ] && cp "$T"/? "$KEEP"; rm -r "$T"; exit $r
