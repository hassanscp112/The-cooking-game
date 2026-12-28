#!/bin/bash
# Two players on this machine, no screen: one mixes flour and water, the other cuts the dough, pulls a bit off, presses it back and lays the
# cloth over it. In the end both see the same doughs.
#   dough/tests/two_flour.sh      (needs `godot` on the path; about 30 seconds)
cd "$(dirname "$0")/../.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 75 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; wait .5; go 4.14 0.15; wait 1.5; heap trough flour 400; heap trough water 240; wait .5; on trough .3; down; circle 8 7; up; wait 1.5; doughs; say; wait 13.5; doughs; say; wait 2" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; go 4.14 0.85; wait 1.5; heap trough flour 400; heap trough water 240; wait 9.8; doughs; say; go -.7 -1.1; on knife .3; click; wait .9; go 4.14 0.85; wait .4; on 39001 .3; click; wait 1.0; to 4.37 .89 0.45 .3; click; wait .9; on cloth .3; click; wait .9; on trough .3; click; wait 1.5; on 39006 .3; click; wait .9; on 39001 .3; click; wait 2.2; doughs; say" b &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b"
python3 - "$T/a" "$T/b" <<'P'
import re, sys
def seen(f):
    out, now = [], None
    for l in open(f):
        m = re.match(r"DOUGH (\d+) at \(([-\d.]+), ([-\d.]+), ([-\d.]+)\) g (\d+) r ([\d.]+) tall ([\d.]+) kneaded ([\d.]+)", l)
        c = re.search(r"cover (\d)", l)
        if m:
            if now is None: now = {}; out.append(now)
            now[int(m[1])] = [float(k) for k in m.groups()[1:]] + [int(c[1])]
        elif now is not None: now = None
    if len(out) != 2: sys.exit("not two lists from " + f + "\n" + open(f).read()[-2500:])
    return out
a, b = seen(sys.argv[1]), seen(sys.argv[2])
ok = True
for what, x, y in zip(["after mixing", "after cutting, covering and leaven"], a, b):
    same = x.keys() == y.keys()
    worst = max((abs(p - q) for k in x if k in y for p, q in zip(x[k][:3] + x[k][4:7], y[k][:3] + y[k][4:7])), default=9)
    grams = max((abs(x[k][3] - y[k][3]) for k in x if k in y), default=9)
    fine = same and worst < .025 and grams < 6 and all(x[k][7] == y[k][7] for k in x if k in y)
    ok &= fine
    print("%-36s %d and %d doughs, farthest apart %.3f, %d grams %s" % (what, len(x), len(y), worst, grams, "" if fine else "  WRONG\n  %s\n  %s" % (x, y)))
fine = bool(a[1].keys() - a[0].keys()) and any(v[7] for v in a[1].values())
ok &= fine
print("%-40s %s" % ("the knife made one more, one is covered", "" if fine else "WRONG"))
sys.exit(0 if ok else "They don't see the same.")
P
r=$?; [ -n "$KEEP" ] && cp "$T/a" "$T/b" "$KEEP"; rm -r "$T"; exit $r
