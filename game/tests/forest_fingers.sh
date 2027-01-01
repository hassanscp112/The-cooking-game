#!/bin/bash
# Everything in the forest with fingers on the glass instead of a mouse: tests/forest_fingers.sh
# Above all: a finger that drags over the ground looks around and never drops what you carry. Only a tap puts it down.
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { mkdir -p "$T/home_$1" "$T/$1"; HOME="$T/home_$1" timeout 100 godot --headless --fixed-fps 60 res://tests/play.tscn -- "$T/$1" "start; phone; wait 1; $2" > "$T/$1.txt" 2>&1; }
tap="finger 1 .5 .5; wait .08; lift_finger 1; wait 1"
round="finger 1 .5 .5; slide 1 .7 .5 .4; lift_finger 1; wait .5"
pull="slide 1 .5 .62 .25; slide 1 .5 .4 .3"; pull="$pull; $pull; $pull"
play sticks "stick 7 .5; finger 1 .5 .5; wait .2; slide 1 .42 .5 .3; slide 1 .6 .5 .5; lift_finger 1; wait .8; forest a; pitch -1; wait .4; $round; forest b; $tap; forest c" &
play barrow "go -5.95 7.1; to -6.35 .44 7.8 .5; $tap; wait 1; forest a; $round; forest b; $tap; forest c" &
play saw "beside 39502 .5 .6 .4; $tap; trunk 0 1 .4; finger 1 .5 .5; wait .1; $pull; $pull; $pull; lift_finger 1; wait .5; forest a" &
play axe "beside 39500 -.1 .8 .4; $tap; go 6.75 -11.6; to 6.55 .2 -12.5 .3; $tap; wait .5; to 7.6 .64 -12.0 .3; finger 1 .5 .5; wait .7; lift_finger 1; wait 1; forest a" &
wait
OLD_CAMP=1 play basket "beside 39510 .7 .5 .5; $tap; find mint 0; finger 1 .5 .5; wait 1.2; lift_finger 1; wait 1; forest a; go .2 -1.2; to .2 1.0 -.5 .4; $round; forest b; to .2 1.0 -.5 .4; $tap; wait 2; forest c; go 0 8; yaw 0; pitch -1; wait .3; $round; forest d; $tap; forest e" &
play truffle "beside 39510 .7 .5 .5; $tap; find truffle 0; finger 1 .5 .5; slide 1 .56 .5 .3; slide 1 .44 .5 .4; slide 1 .56 .5 .3; slide 1 .44 .5 .4; slide 1 .56 .5 .3; lift_finger 1; wait .6; finger 1 .5 .5; wait 1.5; lift_finger 1; wait 1; forest a" &
wait
grep -h "SCRIPT ERROR" -A3 "$T"/*.txt | head
python3 - "$T" <<'P'
import json, sys
wrong = 0
def seen(name):
    out = {}
    for l in open(f"{sys.argv[1]}/{name}.txt"):
        if l.startswith("FOREST "):
            _, k, j = l.split(" ", 2)
            out[k] = json.loads(j)
    return out
def check(what, ok, got=""):
    global wrong
    wrong += not ok
    print("fine " if ok else "WRONG", what, "" if ok else got)
def arms(o): return sum(len(a[0]) for a in o["arms"].values())
try:
    s = seen("sticks"); check("a finger swipes sticks up", arms(s["a"]) >= 4, s["a"]["arms"])
    check("looking around keeps them", arms(s["b"]) == arms(s["a"]), s["b"]["arms"])
    check("a tap lays them down, on a hill too", arms(s["c"]) == 0 and len(s["c"]["pieces"]) == arms(s["a"]), s["c"]["arms"])
    b = seen("barrow"); check("a tap takes the barrow", len(b["a"]["barrow"]["by"]) == 2, b["a"]["barrow"])
    check("looking around keeps it", len(b["b"]["barrow"]["by"]) == 2, b["b"]["barrow"])
    check("a tap lets it down", b["c"]["barrow"]["by"] == [], b["c"]["barrow"])
    w = seen("saw")["a"]; check("a finger saws a round off", w["trunks"][0][0][1] == 1, w["trunks"])
    x = seen("axe")["a"]; check("a finger hooks a log and splits it", len(x["pieces"]) == 2 and len(x["stacks"][0]) == 5, [x["pieces"], len(x["stacks"][0])])
    g = seen("basket"); n = lambda k: len(g[k]["trugs"]["39510"][1])
    check("a resting finger picks", n("a") > 0, n("a"))
    check("looking around over the table keeps it all", n("b") == n("a"), n("b"))
    check("a tap tips it out", n("c") == 0, n("c"))
    check("looking at the ground keeps the basket on your arm", g["d"]["trugs"]["39510"][0] == 1, g["d"]["trugs"])
    check("a tap sets it down", g["e"]["trugs"]["39510"][0] == 0, g["e"]["trugs"])
    check("a finger scrapes a truffle free", seen("truffle")["a"]["trugs"]["39510"][1] == ["truffle"], seen("truffle"))
except Exception as e:
    check("every player got to the end", False, repr(e))
print(f"{wrong} wrong")
P
