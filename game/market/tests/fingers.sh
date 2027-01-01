#!/bin/bash
# Shopping with a finger on the glass, in the grocer's shop: market/tests/fingers.sh
# A tap on a thing and it is in the basket. A resting finger on the counter pays all, a tap there only lays it down. A finger that slides at once only looks around.
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { mkdir -p "$T/home_$1" "$T/$1"; HOME="$T/home_$1" timeout 100 godot --headless --fixed-fps 60 res://market/tests/friends_play.tscn -- "$T/$1" "cart save; start; phone; calm; hour 11; shop grocery; door; basket 39510; coins 60; need ware tomato; near ware tomato; $2" > "$T/$1.txt" 2>&1; }
tap="finger 1 .5 .5; wait .08; lift_finger 1; wait 1.2"
play pays "$tap; carry took; near ware garlic; $tap; near counter; carry before; finger 1 .5 .5; wait 5; lift_finger 1; wait .5; market end" &
play lays "$tap; near counter; $tap; market end; near trug; $tap; carry back" &
play looks "finger 1 .5 .5; slide 1 .75 .5 .3; lift_finger 1; wait 1; carry slid" &
play stops "$tap; near ware garlic; $tap; near counter; finger 1 .5 .5; wait .45; lift_finger 1; wait 2; market end; carry stop" &
wait
grep -h "SCRIPT ERROR\|NEVER" -A3 "$T"/*.txt | head
python3 - "$T" <<'P'
import json, sys
wrong = 0
def line(name, word): return [l.strip() for l in open(f"{sys.argv[1]}/{name}.txt", errors="replace") if l.startswith(word)]
def end(name): return json.loads(line(name, "MARKET end")[-1][len("MARKET end"):])
def check(what, ok, got=""):
    global wrong
    wrong += not ok
    print("fine " if ok else "WRONG", what, "" if ok else got)
try:
    c = line("pays", "CARRY")
    check("a tap, and it is in the basket", '["tomato"] ["-", "-"]' in c[0], c)
    check("the ring says what both cost", "Buy for 8 coins" in c[1], c)
    e = end("pays"); check("a resting finger pays both", e["coins"] == 52 and "food_garlic" in e["owned"] and "food_tomato" in e["owned"], e)
    e = end("lays"); check("a tap only lays it down", e["coins"] == 60 and e["tray"] == ["tomato"] and e["basket"] == ["tomato"], e)
    c = line("lays", "CARRY")[-1]; check("a tap on the basket, and it is back on the arm", '["tomato"]' in c, c)
    c = line("looks", "CARRY")[-1]; check("a finger that slides takes nothing", " [] [" in c, c)
    e = end("stops"); check("lifted early: it lies there, and nothing is paid", e["coins"] == 60 and len(e["tray"]) in (0, 2), e)
except Exception as x:
    check("every player got to the end", False, repr(x))
print(f"{wrong} wrong")
sys.exit(wrong > 0)
P
r=$?; [ -n "$KEEP" ] && mkdir -p "$KEEP" && cp "$T"/*.txt "$KEEP"; [ $r -ne 0 ] && tail -n 5 "$T"/*.txt | cut -c1-300; rm -r "$T"; exit $r
