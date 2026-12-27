#!/bin/bash
# Four cooks on a journey, no screen: they share the work of the first fire, one comes when it is half done, one when the roof is ordered.
# Every one of them must see the same fire, cart, rain and roof.   journey/tests/four.sh       (needs `godot` on the path; about 50 seconds)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout 110 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
FULL="journey full; meet full 3"
play "newcart journey; until 2; wait 1; journey do load stones id place; wait 1.5; journey do lay load; meet laid 2; wait 1.5; journey do push 1.0; wait .5; meet ring 2; meet wood 2; until 3; wait 1.5; journey half; meet half 3; meet lit 3; wait 3; journey burns; meet burns 3; foods garlic potato parsley lemon tomato beetroot chili; wait 1.5; $FULL; hour 17 2; earn 80; roof bring; wait 3; journey rain; roof pay 60; wait 2.5; meet paid 3; until 4; wait 1.5; journey ordered; meet ordered 4; hour 7.4 3; meet morning 4; wait 2; journey cloth; meet cloth 4; meet pulled 4; wait 2; journey end; meet over 4; wait .5" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; meet laid 2; meet ring 2; wait .3; journey do load kindling id place; wait 1.5; journey do lay load; wait 1.8; meet wood 2; until 3; wait 1.5; journey half; meet half 3; sparks 2; meet lit 3; wait 3; journey burns; meet burns 3; wait 1.5; $FULL; meet paid 3; until 4; wait 1.5; journey ordered; meet ordered 4; meet morning 4; wait 2; journey cloth; meet cloth 4; journey do cover .5; wait .3; meet pulled 4; wait 2; journey end; meet over 4" b &
sleep 11
play "wait .5; join 127.0.0.1; until 3; wait 1.5; journey half; meet half 3; sparks 9; wait .3; breath 12; wait .3; journey do poles 1.0; meet lit 3; wait 3; journey burns; meet burns 3; wait 1.5; $FULL; meet paid 3; until 4; wait 1.5; journey ordered; meet ordered 4; meet morning 4; wait 2; journey cloth; meet cloth 4; journey do cover .5; wait .3; meet pulled 4; wait 2; journey end; meet over 4" c &
for i in $(seq 90); do [ "$(ls "$T" | grep -c "^meet_paid_")" -ge 3 ] && break; sleep 0.5; done
play "wait .3; join 127.0.0.1; until 4; wait 1.5; journey ordered; meet ordered 4; meet morning 4; wait 2; journey cloth; meet cloth 4; meet pulled 4; wait 2; journey end; meet over 4" d &
wait
grep -hE -A5 "SCRIPT ERROR|rpc" "$T"/[abcd] | cut -c1-200 | head -30
python3 - "$T" <<'P'
import json, sys
T, bad = sys.argv[1], 0
def look(n, when):
    for l in open(T + "/" + n):
        if l.startswith("JOURNEY " + when + " "): return json.loads(l.split(" ", 2)[2])
    print("nothing from", n, when); return None
def want(what, ok):
    global bad
    print("fine  " if ok else "WRONG ", what); bad += not ok
said = {}
for when, who in (("half", "abc"), ("burns", "abc"), ("full", "abc"), ("ordered", "abcd"), ("cloth", "abcd"), ("end", "abcd")):
    a = said[when] = look("a", when)
    if a is None: bad += 1; continue
    for n in who[1:]:
        o = look(n, when)
        diff = "all" if o is None else {k: (a[k], o[k]) for k in a if a[k] != o[k] and k != "rain"}      # a friend's clock runs there, it never jumps
        want(f"{when}: {n} sees what a sees", not diff)
        if diff: print("   ", {k: ([x for x in v[0] if x not in v[1]], [x for x in v[1] if x not in v[0]]) if isinstance(v[0], list) else v for k, v in diff.items()} if isinstance(diff, dict) else diff)
if all(said.values()):
    want("half way there is a ring with wood, and no fire", said["half"]["fire"]["stones"] == 2 and said["half"]["fire"]["kindled"] and not said["half"]["warm"] and said["half"]["wood"] == 8 and not said["half"]["loads"])
    want("then it burns, and the pot hangs", said["burns"]["warm"] and said["burns"]["up"])
    want("the roof is ordered, under its cloth, and up", [said[w]["roof"] for w in ("ordered", "cloth", "end")] == [1, 2, 3])
    want("and there is more room", said["end"]["room"] == said["full"]["room"] + 6)
sys.exit(bad)
P
r=$?; [ $r = 0 ] && ! grep -q "SCRIPT ERROR" "$T"/[abcd] && echo "all four see the same journey" || { echo "not the same journey"; r=1; }
rm -r "$T"; exit $r
