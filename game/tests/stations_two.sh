#!/bin/bash
# Friends see stations being carried (moves/). One cook lifts the rice table with all that stands on it, the other sees it in their hands
# and then where it is set down; the second one moves the flour table. While the first carries the manqal a third cook comes in, who has to find
# everything where it is now. The third lifts the mortar's stump and leaves the game with it in their hands: it has to stand at its old place again.
#   tests/stations_two.sh            (needs `godot` on the path; about 60 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
W=${1:-rice}                          # which one is carried first: `tests/stations_two.sh stoves` takes the hearth with its pots and pans
play() { timeout 150 godot --headless --max-fps 60 --audio-driver Dummy res://tests/stations_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; wait 3; meet begin 2; lift $W; before -3.4 -3.3 200; wait 1; meet air 2; places air; meet air2 2; set; wait .6; meet down 2; places down; meet down2 2; wait 3; meet flour 2; wait .6; places flour; meet flour2 2; lift manqal; before 0.6 1.75 200; wait .8; mark come; until 3; meet late 3; wait 2; places late; meet late2 3; set; wait .8; meet set 3; wait .5; places set; meet set2 3; meet stump 3; wait .6; places stump; meet stump2 3; until 2; wait 1.2; places gone; meet end 2" a &
sleep 0.5
play "wait 4.5; join 127.0.0.1; until 2; meet begin 2; meet air 2; wait .3; places air; meet air2 2; meet down 2; wait .5; places down; meet down2 2; lift flour; before 3.2 -9.2 -90; wait .5; set; meet flour 2; wait .5; places flour; meet flour2 2; until 3; meet late 3; wait 2; places late; meet late2 3; meet set 3; wait .5; places set; meet set2 3; meet stump 3; wait .6; places stump; meet stump2 3; until 2; wait 1.2; places gone; meet end 2" b &
sleep 0.5
play "after come; join 127.0.0.1; until 3; meet late 3; wait 2; places late; meet late2 3; meet set 3; wait .5; places set; meet set2 3; lift mortar; before 3.0 -1.9 -30; wait .8; meet stump 3; wait .6; places stump; meet stump2 3; leave; wait .5" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T"/? | sort | uniq -c; grep -hE "^(LIFTED|SET|NO SIDE)" "$T"/?
python3 - "$W" "$T/a" "$T/b" "$T/c" <<'P'
import sys
def tables(f):
    out, now = {}, None
    for l in open(f):
        w = l.split()
        if len(w) == 3 and l.startswith("T") and w[2] == "cooks": now = out[w[1]] = {}
        elif now is None: continue
        elif w and w[0] == "STATION": now[("station", w[1])] = [float(x) for x in w[2:]]
        elif w and w[0] == "ON": now[("on " + w[1], w[2] + " " + w[3])] = [float(x) for x in w[4:]]
        elif w and w[0] == "BLOCKS": now[("blocks", "")] = [float(x) for x in w[1:]]
        elif w and w[0] == "END": now = None
    return out
t = [tables(f) for f in sys.argv[2:]]
W = sys.argv[1]
bad = 0
def wrong(*a):
    global bad
    bad += 1
    if bad < 12: print("WRONG", *a)
SWIMS = ("bigladle",)      # it sways in its pot
for k, n in (("air", 2), ("down", 2), ("flour", 2), ("late", 3), ("set", 3), ("stump", 3), ("gone", 2)):
    have = [x[k] for x in t if k in x]
    if len(have) < n: wrong("missing", k, len(have)); continue
    for name, o in zip("bc", have[1:]):
        for i in set(o) ^ set(have[0]): wrong(k, "only one of a and", name, "has", i)
        for i in set(o) & set(have[0]):
            if i[1].split()[-1:] and i[1].split()[-1] in SWIMS: continue
            d = max(abs(p - q) for p, q in zip(have[0][i], o[i]))
            if d > (.02 if i[0] == "blocks" else .012): wrong(k, name, "differs", i, "%.3f" % d, have[0][i], o[i])
    print("%s: %d stations, %d things on them" % (k, sum(i[0] == "station" for i in have[0]), sum(i[0].startswith("on") for i in have[0])))
def at(k, s): return t[0].get(k, {}).get(("station", s), [0] * 5)
def far(p, q): return ((p[0] - q[0]) ** 2 + (p[2] - q[2]) ** 2) ** .5
if at("air", W)[4] != 2 or at("air", W)[1] < .05: wrong("the rice table is not in the air", at("air", W))
if far(at("down", W), at("late", W)) > .001 or at("down", W)[4]: wrong("the rice table is not set down")
if far(at("down", "flour"), at("flour", "flour")) < .5: wrong("the flour table did not move")
if far(at("flour", "manqal"), at("set", "manqal")) < .3: wrong("the manqal did not move")
if at("stump", "mortar")[4] != 2: wrong("nobody holds the stump", at("stump", "mortar"))
if far(at("set", "mortar"), at("gone", "mortar")) > .001 or at("gone", "mortar")[4]: wrong("the stump is not back", at("set", "mortar"), at("gone", "mortar"))
sys.exit(1 if bad else 0)
P
r=$?; [ $r -ne 0 ] && tail -n 12 "$T"/?; if [ -n "$KEEP" ]; then cp "$T"/? "$KEEP"; fi; rm -r "$T"; exit $r
