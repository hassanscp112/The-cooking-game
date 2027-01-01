#!/bin/bash
# Four cooks on a journey, no screen: they share the work of the first fire, one comes when it is half done, one when the roof is paid.
# Every one of them must see the same fire, cart, rain and roof.   journey/tests/four.sh       (needs `godot` on the path; about 50 seconds)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout 115 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
FULL="journey full; meet full 3"
END="roof put 8; wait 2; journey cloth; meet cloth 4; roof pull 1; wait 1; meet pulled 4; journey open; meet open 4; roof pull 3; wait .5; meet over_it 4; wait 2; meet lifts 4; crates; wait 2.5; journey end; meet over 4"
play "newcart journey; until 2; wait 1; meet go 2; gather 7; wait 1; meet some 2; until 3; wait 2; journey half; meet half 3; gather 12; wait 2.5; meet all 3; meet lit 3; wait 4; journey burns; meet burns 3; crates_of mushroom meat garlic potato parsley lemon tomato beetroot chili dill; wait 1.5; $FULL; hour 17 2; earn 80; roof bring; wait 3; roof pay 60; wait 1; roof cut; wait 1; meet paid 3; until 4; wait 1.5; journey ordered; meet ordered 4; $END; wait .5" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; meet go 2; gather 6; wait 1; meet some 2; until 3; wait 2; journey half; meet half 3; wait 3; gather 12; wait 2.5; meet all 3; sparks 2; meet lit 3; wait 4; journey burns; meet burns 3; wait 1.5; $FULL; meet paid 3; until 4; wait 1.5; journey ordered; meet ordered 4; $END" b &
sleep 11
play "wait .5; join 127.0.0.1; until 3; wait 2; journey half; meet half 3; gather 12; wait 2.5; meet all 3; sparks 9; wait 2.5; tripod; meet lit 3; wait 4; journey burns; meet burns 3; wait 1.5; $FULL; meet paid 3; until 4; wait 1.5; journey ordered; meet ordered 4; $END" c &
for i in $(seq 90); do [ "$(ls "$T" | grep -c "^meet_paid_")" -ge 3 ] && break; sleep 0.5; done
play "wait .3; join 127.0.0.1; until 4; wait 1.5; journey ordered; meet ordered 4; $END" d &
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
def same(k, a, b):
    if k != "ladle" or not (a and b): return a == b
    return all(abs(float(x) - float(y)) < 0.101 for x, y in zip(a.strip("()").split(","), b.strip("()").split(",")))      # told in steps of 10 cm: 4.9 and 5.1 are not the same step
said = {}
for when, who in (("half", "abc"), ("burns", "abc"), ("full", "abc"), ("ordered", "abcd"), ("cloth", "abcd"), ("open", "abcd"), ("end", "abcd")):
    a = said[when] = look("a", when)
    if a is None: bad += 1; continue
    for n in who[1:]:
        o = look(n, when)
        diff = "all" if o is None else {k: (a[k], o[k]) for k in a if not same(k, a[k], o[k]) and k != "rain"}      # a friend's clock runs there, it never jumps
        want(f"{when}: {n} sees what a sees", not diff)
        if diff: print("   ", {k: ([x for x in v[0] if x not in v[1]], [x for x in v[1] if x not in v[0]]) if isinstance(v[0], list) else v for k, v in diff.items()} if isinstance(diff, dict) else diff)
if all(said.values()):
    lie = said["half"]["fire"]["pieces"]
    lie = [n for n in (json.loads(lie) if isinstance(lie, str) else lie) if n]
    loose = [i + 1 for load in said["half"]["loose"] for i in load]
    # One lays 7 and the other 6, each the next one that they see missing. When both always reach for the same one in the same moment, the host lets one of them have it: 7. Never the same one: 13
    want("two lay pieces at once: %d lie in the fire, 7 to 13 can be right" % len(lie), 7 <= len(lie) <= 13)
    want("every one is there once, in the fire or in its load", sorted(lie + loose) == list(range(1, 22)))
    want("and nothing burns yet", not said["half"]["warm"] and said["half"]["wood"] == 0)
    want("nothing is left over", said["burns"]["loose"] == [])
    want("then it burns, and the pot hangs", said["burns"]["warm"] and said["burns"]["up"])
    want("the rope is cut: a folded roof and a shelf, four put them on the cart at once, each is there once", [said[w]["roof"] for w in ("ordered", "cloth", "open", "end")] == [1, 1, 1, 2] and len(said["ordered"]["parts"]) == 2 and not said["cloth"]["parts"] and said["cloth"]["stands"] == [1, 1])
    want("four pull it at once, and it goes four times as far", [round(said[w]["pulled"], 2) for w in ("cloth", "open", "end")] == [0, 0.4, 1])
    want("two crates wait on the ground, also for who comes late, and when all four lift both at once each is on the shelf once", len(said["ordered"]["ground"]) == 2 and said["cloth"]["ground"] == said["ordered"]["ground"] and not said["end"]["ground"] and len(said["end"]["crates"]) == len(set(str(q[1]) for q in said["end"]["crates"])) == len(said["ordered"]["crates"]))
    want("and there is more room", said["end"]["room"] == said["full"]["room"] + 6)
sys.exit(bad)
P
r=$?; [ $r = 0 ] && ! grep -q "SCRIPT ERROR" "$T"/[abcd] && echo "all four see the same journey" || { echo "not the same journey"; r=1; }
rm -r "$T"; exit $r
