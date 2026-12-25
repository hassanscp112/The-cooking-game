#!/bin/bash
# Three players on this machine, no screen. The second one pets a cat by the fire, the kittens play, one goes up on the log. The third one comes late.
# Then everybody must see the same cats in the same places.
#   cats/tests/cats_two.sh            (needs `godot` on the path; about 40 seconds)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout 100 godot --headless --max-fps 60 res://cats/tests/film.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; meet two 2; freeze 1; place Smoke 1.0 8.1 0 sit; place Pepper -2.6 7.4 0 loaf; meet placed 2; meet petted 2; cats; game; does Pepper log; wait 15; meet three 3; does Cumin roam; wait 1; meet late 3; wait 12; freeze 1; wait 6; meet end 3; cats; wait 1" a &
sleep 0.5
play "wait 1; join 127.0.0.1; meet two 2; meet placed 2; wait 1; go 1.0 7.35; wait .3; oncamp Smoke; wait .3; click; wait 1.5; meet petted 2; cats; meet three 3; meet late 3; meet end 3; cats; wait 1" b &
play "wait 16; join 127.0.0.1; meet three 3; wait 1; meet late 3; meet end 3; cats; wait 1" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b" "$T/c" | sort | uniq -c
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import re, sys
def cats(f):
    r = [(m[1], m[3], float(m[4]), float(m[5]), float(m[6]), m[7]) for m in re.finditer(r"CATS (\S+) (\S*) (\S+) at \((\S+), (\S+), (\S+)\) .* face (\S+)", open(f).read())]
    if len(r) < 6: sys.exit("no cats in " + f + "\n" + open(f).read()[-1500:])
    return r
a, b, c = map(cats, sys.argv[1:])
bad = []
if next(x for x in b if x[0] == "Smoke")[5] != "happy": bad.append("the guest's stroke didn't make Smoke happy")
end = [{x[0]: x for x in r[-6:]} for r in (a, b, c)]
for n in end[0]:
    far = max(max(abs(p[n][i] - q[n][i]) for i in (2, 3, 4)) for p in end for q in end)
    print("%-8s %.3f m apart, %s" % (n, far, " ".join(p[n][1] for p in end)))
    if far > 0.03: bad.append("they see %s in different places" % n)
    if len({p[n][1] for p in end}) > 1: bad.append("they see %s in different poses" % n)
if end[0]["Pepper"][3] < 0.3: bad.append("Pepper isn't up on the log")
sys.exit("\n".join(bad) if bad else 0)
P
r=$?; [ -n "$KEEP" ] && cp "$T"/? "$KEEP"; rm -r "$T"; exit $r
