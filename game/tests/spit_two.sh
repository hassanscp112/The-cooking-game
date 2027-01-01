#!/bin/bash
# Three players and one sheep. The first lays it on the spit and turns it, the second takes the cleaver from the bench and cuts ribs over the fire,
# the third comes while it still turns, and then the first lifts the rest off. All three have to see the same parts, as done and as brown.
#   tests/spit_two.sh            (needs `godot` on the path; about 60 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=${KEEP:-$(mktemp -d)}; mkdir -p "$T"
play() { timeout 100 godot --headless --max-fps 60 res://tests/spit_try.tscn -- "$T" "$1" 2>&1 | while IFS= read -r l; do echo "$(( ($(date +%s%N) - T0) / 1000000 )) $l"; done > "$T/$2"; }
T0=$(date +%s%N)
play "start; until 2; wait 2; fast 6; go -6.32 3.20; on lamb_saddle .4; wait .3; click; wait 1.3; go -5.13 5.16; to -4.45 .8 4.65 .4; wait .3; click; wait 1.2; now hung; spit 1.2; until 3; wait 5; now first; limbs; wait 4; spit 0; wait 1; on lamb_saddle .4; wait .3; job; click; wait 1.2; go -5.52 4.35; to -6.15 .76 4.85 .4; wait .3; click; wait 1.2; now off; wait 4; now last; limbs; wait 3" a &
sleep 0.5
play "fast 6; wait 1; join 127.0.0.1; until 2; go -5.62 4.46; wait 1; go -5.9 5.6; wait 10; go -5.62 4.46; at_slit; wait .3; job; click; wait 1; go -5.13 5.16; on lamb_ribs .4; wait .3; job; click; wait 2; now cut; go -5.9 5.6; limbs; until 3; wait 5; now first; limbs; wait 13.5; now last; limbs; wait 2" b &
sleep 0.5
play "fast 6; wait 24; join 127.0.0.1; until 3; go -3.4 3.5; wait 5; now first; limbs; wait 13.5; now last; limbs; wait 2" c &
wait
grep -hE "SCRIPT ERROR|rpc" -A2 "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import re, sys
def tables(f):
    out, now = {}, None
    for l in open(f):
        if m := re.search(r"NOW (\w+)|MARK now (\w+)|now (\w+)", l): now = next(g for g in m.groups() if g); continue
        if now not in ("first", "last"): continue
        if m := re.search(r"LIMB (\d+) (\w+) of (\d+) at (\S+) (\S+) (\S+) done (\S+) brown (\S+) says (\S+) ml (\S+) on (\S+) held (\w+)", l):
            out.setdefault(now, {})[int(m[1])] = ([m[2], m[3], m[11]], [float(x) for x in m.group(4, 5, 6)], [float(x) for x in m.group(7, 8, 9)], float(m[10]))
        if m := re.search(r"ANIMAL (\d+) (.*?) \(.*?\) (.*)", l): out.setdefault(now, {})[int(m[1])] = ([m[2], m[3]], [0], [0], 0)
    return out
t = [tables(f) for f in sys.argv[1:]]
bad = []
new = set(t[0].get("last", {})) - set(t[0].get("first", {}))
for when in ("first", "last"):
    a = t[0].get(when, {})
    if len(a) < 10: bad.append("only %d parts at a, %s" % (len(a), when))
    for n, o in zip("bc", t[1:]):
        o = o.get(when, {})
        odd = set(o) ^ set(a)
        if when == "first": odd -= new & set(o)                      # a fresh sheep came to the cart after the first one looked, 2 s before the third did
        if odd: bad.append("%s, other parts at %s: %s" % (when, n, sorted(odd)))
        for i in set(o) & set(a):
            p, q = a[i], o[i]
            far = 0.05 if when == "last" else 0.35                    # it still turns the first time, and nobody looks at the same moment
            less = 0.05 if when == "last" else 0.12                   # and it roasts: two seconds between two looks are twelve at `fast 6`
            if p[0] != q[0] or abs(p[3] - q[3]) > .5 or max(abs(x - y) for x, y in zip(p[1], q[1])) > far or max(abs(x - y) for x, y in zip(p[2], q[2])) > less:
                bad.append("%s, %s sees %d as %s, not %s" % (when, n, i, q, p))
last = t[0].get("last", {})
if not any(x[0][-1] == "-1" for x in last.values() if len(x[0]) == 3): bad.append("nothing was cut off")
if last and max(x[2][0] for x in last.values()) < .3: bad.append("nothing is done")
print("%d parts, the same for all three" % (len(last) - 1) if not bad else "\n".join(bad))
sys.exit(1 if bad else 0)
P
r=$?; [ -z "$KEEP" ] && rm -r "$T"; exit $r
