#!/bin/bash
# Two players at one pot with a bowl, and a glass in the bowl, no screen: one takes the glass, the friend then the bowl. Both must see the pot stay.
#   tests/out_of_pot_two.sh      (about 30 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 55 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
W="7000 7001 7002"
play "start; go 1.6 1.6; new pot 1.6 0.02 2.35 0; new bowl 1.6 0.1 2.33 0; new glass 1.6 0.25 2.39 0; until 2; meet in 2; wait 2; how lie $W; on 7002; wait 0.3; click; wait 1.5; how one $W; wait 6; how both $W; say" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; meet in 2; go 1.6 3.1; wait 5; how one $W; on 7001; wait 0.3; click; wait 1.5; how both $W; wait 3; say" b &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b" | sort | uniq -c
grep HOW "$T/a"; echo "the friend"; grep HOW "$T/b"
python3 - "$T/a" "$T/b" <<'P'
import re, sys
bad = []
for f in sys.argv[1:]:
    saw = {(m[0], m[1]): (tuple(map(float, m[2].split(","))), int(m[3]), int(m[4])) for m in re.findall(r"HOW (\w+) \| (\d+) \(([^)]*)\) \| in hands of (\d+) \| inside (\d+)", open(f).read())}
    for when, held in ("one", {"7002"}), ("both", {"7001", "7002"}):
        for id in "7000", "7001", "7002":
            at, hands, inside = saw.get((when, id), ((9, 9, 9), -1, -1))
            if hands != int(id in held) or inside or (at[1] > 0.5) != (id in held):
                bad.append((f[-1], when, id, at, hands, inside))
print("WRONG" if bad else "fine, each took only what it took", *bad)
sys.exit(bool(bad))
P
r=$?; rm -r "$T"; exit $r
