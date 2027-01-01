#!/bin/bash
# A friend presses "Tidy the table": lid and bowl fly home for both, no fire burns higher, no clock goes back, and nobody catches what flies by.
#      ease/tests/tidy_two.sh      (about 30 seconds, nothing else may run)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout 70 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; low; until 2; wait 3; lay lid 0.6 0.5 -2.6; lay bowl#1 0.1 0.5 -2.6; wait 3; tidied before; wait 7; tidied after; wait 2" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; go 0 -1.6; wait 7.5; tidied before; tidied; wait .5; tidied; wait 4; tidied after; wait 1" b &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b"
for p in a b; do grep -h "TIDIED" "$T/$p" | sed "s/^/$p /"; done
python3 - "$T/a" "$T/b" <<'P'
import re, sys
ok = True
for f in sys.argv[1:]:
    t = {m[1]: [float(m[i]) for i in range(2, 9)] for m in re.finditer(r"TIDIED (\w+) lid ([\d.]+) bowl ([\d.]+) day (\d+) hour ([\d.]+) flame ([\d.]+) held (\d) things (\d+)", open(f).read())}
    b, a = t.get("before"), t.get("after")
    ok = ok and bool(a and b) and min(b[:2]) > 1.0 and max(a[:2]) < 0.06 and a[2] == 3 and 18.9 < a[3] < 20.5 and a[4] < 0.45 and a[5] == 0 and a[6] == b[6]
print("fine" if ok else "WRONG: it isn't tidy for both, or something else has changed")
sys.exit(0 if ok else 1)
P
r=$?; rm -r "$T"; exit $r
