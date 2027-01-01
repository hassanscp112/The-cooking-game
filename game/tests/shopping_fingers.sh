#!/bin/bash
# Shopping in the pantry with a finger on the glass: tests/shopping_fingers.sh
# A tap takes one, a resting finger fills a basket, sliding over the crates brings some of each, and a finger that slides at once only looks around.
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { mkdir -p "$T/home_$1" "$T/$1"; HOME="$T/home_$1" timeout 100 godot --headless --fixed-fps 60 res://tests/play.tscn -- "$T/$1" "start; phone; wait 1; go -3.72 -0.34; to -4.614 1.07 -.34 .4; $2" > "$T/$1.txt" 2>&1; }
tap="finger 1 .5 .5; wait .08; lift_finger 1; wait 1"
play tap "$tap; see; forest a" &
play rest "finger 1 .5 .5; wait 1.3; lift_finger 1; wait 1; see; forest a; go 0 -1.1; on board .4 .05 .035 -.05; $tap; wait 2; forest b" &
play slide "finger 1 .5 .5; wait .8; slide 1 .36 .5 .4; wait .6; slide 1 .64 .5 .7; wait .6; lift_finger 1; wait 1; forest a" &
play look "finger 1 .5 .5; slide 1 .7 .5 .3; lift_finger 1; wait 1; see; forest a" &
wait
grep -h "SCRIPT ERROR" -A3 "$T"/*.txt | head
python3 - "$T" <<'P'
import json, sys
wrong = 0
def seen(name):
    return {l.split(" ", 2)[1]: [t[1] for t in json.loads(l.split(" ", 2)[2])["trugs"].values()] for l in open(f"{sys.argv[1]}/{name}.txt") if l.startswith("FOREST ")}
def held(name): return [l.split(" held ")[1].split(" cargo")[0].strip() for l in open(f"{sys.argv[1]}/{name}.txt") if l.startswith("SEE")]
def check(what, ok, got=""):
    global wrong
    wrong += not ok
    print("fine " if ok else "WRONG", what, "" if ok else got)
try:
    check("a tap is one in the hand", "tomato" in held("tap")[0] and not any(seen("tap")["a"]), [held("tap"), seen("tap")])
    r = seen("rest"); n = sum(r["a"], [])
    check("a resting finger fills a basket", len(n) >= 4 and set(n) == {"tomato"}, r)
    check("a tap on the board tips all of it out", not any(r["b"]), r)
    s = sum(seen("slide")["a"], []); check("sliding brings some of each", len(set(s)) >= 3, s)
    check("a finger that slides at once takes no basket", not any(seen("look")["a"]), seen("look"))
except Exception as e:
    check("every player got to the end", False, repr(e))
print(f"{wrong} wrong")
sys.exit(wrong > 0)
P
r=$?; [ $r -ne 0 ] && tail -n 5 "$T"/*.txt; rm -r "$T"; exit $r
