#!/bin/bash
# Two players at the big pot, no screen: one stirs, the other comes to help, both let go. Both must see the same ladle and the same soup, and each other's hands on it.
#   tests/bigpot_two.sh      (about 28 seconds; SLOW=25 before it on a machine that needs 20 seconds until the menu is there)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
N=$(($(date +%s) + ${SLOW:-3}))
play() { timeout $((47 + ${SLOW:-3})) godot --headless --max-fps 60 res://tests/bigpot_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
early() { echo "at $((N + 11)).0; ladle one; at $((N + 11)).5; ladle one"; }
later() { echo "at $((N + 16)).0; ladle two; at $((N + 16)).5; ladle two; at $((N + 17)).0; ladle two; at $((N + 19)).5; ladle free; at $((N + 22)).0; ladle rest"; }
play "start; go -4.27 2.04; until 2; to -3.42 0.72 2.52; at $((N + 8)).0; down; keep 9.5; $(early); $(later)" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; go -3.05 3.42; to -3.42 0.72 2.52; $(early); at $((N + 13)).0; down; keep 4.5; $(later)" b &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b"
paste -d'|' <(grep "^LADLE" "$T/a") <(grep "^LADLE" "$T/b") | sed 's/LADLE/ /g'
python3 - "$T/a" "$T/b" <<'P'
import sys
def read(f): return [[l.split()[1]] + [float(x) for x in l.split()[2:]] for l in open(f) if l.startswith("LADLE")]
a, b = read(sys.argv[1]), read(sys.argv[2])
bad = []
if len(a) != 7 or len(b) != 7: bad.append("one of them did not get through")
else:
    for p, q in zip(a, b):
        apart = ((p[1] - q[1]) ** 2 + (p[2] - q[2]) ** 2) ** .5
        if apart > (.16 if p[0] != "rest" else .03): bad.append("%s: the ladles are %.2f m apart" % (p[0], apart))
        if abs(p[4] - q[4]) > .6: bad.append("%s: the soup turns %.2f and %.2f" % (p[0], p[4], q[4]))
        if p[3] != q[3] or p[3] != {"one": 1, "two": 2, "free": 0, "rest": 0}[p[0]]: bad.append("%s: %d and %d cooks at it" % (p[0], p[3], q[3]))
        if max(p[5], q[5]) > .05: bad.append("%s: a friend's hand is %.2f m beside the shaft" % (p[0], max(p[5], q[5])))
    if abs(a[2][4]) < 1.2: bad.append("the soup does not turn")
print("\n".join(bad) or "fine: both see the same ladle, the same soup and each other's hands on it")
sys.exit(1 if bad else 0)
P
r=$?; [ $r = 0 ] || tail -n 5 "$T/a" "$T/b"; rm -r "$T"; exit $r
