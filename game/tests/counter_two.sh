#!/bin/bash
# Friends see things being moved on the cart's table (moves/on_cart.gd). One cook sets the pan down on the pot, so that they change places, the other
# one puts the eggs where the flat bread is. While the first holds the salt tray over the tea glasses a third cook comes in. Then the glasses make
# room; the third lifts the jar with the irons and leaves the game with it: it has to stand at its old place again.
#   tests/counter_two.sh            (needs `godot` on the path; about 50 seconds; nothing else may run)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 150 godot --headless --max-fps 60 --audio-driver Dummy res://tests/stations_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; wait 3; meet begin 2; take pan; look 0 -.22; meet air 2; wait .3; places air; meet air2 2; set; wait 1; meet change 2; places change; meet change2 2; meet near 2; wait .8; places near; meet near2 2; take tray; before -1.2 -1.12 180; look -1.35 .36; mark come; until 3; meet late 3; wait 2; places late; meet late2 3; set; wait 1; meet set 3; wait .5; places set; meet set2 3; meet jar 3; wait .5; places jar; meet jar2 3; until 2; wait 1.2; places gone; meet end 2" a &
sleep 0.5
play "wait 4.5; join 127.0.0.1; until 2; meet begin 2; meet air 2; wait .3; places air; meet air2 2; wait 1; meet change 2; places change; meet change2 2; take eggs; look .97 .10; set; meet near 2; wait .8; places near; meet near2 2; until 3; meet late 3; wait 2; places late; meet late2 3; meet set 3; wait .5; places set; meet set2 3; meet jar 3; wait .5; places jar; meet jar2 3; until 2; wait 1.2; places gone; meet end 2" b &
sleep 0.5
play "after come; join 127.0.0.1; until 3; meet late 3; wait 2; places late; meet late2 3; meet set 3; wait .5; places set; meet set2 3; take irons; look 1.1 .28; meet jar 3; wait .5; places jar; meet jar2 3; leave; wait .5" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T"/? | sort | uniq -c; grep -hE "^(LIFTED|SET|NO SIDE)" "$T"/?
python3 - "$T/a" "$T/b" "$T/c" <<'P'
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
t = [tables(f) for f in sys.argv[1:]]
bad = 0
def wrong(*a):
    global bad
    bad += 1
    if bad < 12: print("WRONG", *a)
SWIMS = ("bigladle",)      # it sways in its pot
for k, n in (("air", 2), ("change", 2), ("near", 2), ("late", 3), ("set", 3), ("jar", 3), ("gone", 2)):
    have = [x[k] for x in t if k in x]
    if len(have) < n: wrong("missing", k, len(have)); continue
    for name, o in zip("bc", have[1:]):
        for i in [i for i in set(o) ^ set(have[0]) if i[0] == "on table" or not i[0].startswith("on ")]: wrong(k, "only one of a and", name, "has", i)
        for i in set(o) & set(have[0]):
            if i[0].startswith("on ") and i[0] != "on table": continue       # where on the table is enough
            if i[1].split()[-1:] and i[1].split()[-1] in SWIMS: continue
            d = max(abs(p - q) for p, q in zip(have[0][i], o[i]))
            if d > (.02 if i[0] == "blocks" else .012): wrong(k, name, "differs", i, "%.3f" % d, have[0][i], o[i])
    print("%s: %d stations and pieces, %d things on the table" % (k, sum(i[0] == "station" for i in have[0]), sum(i[0] == "on table" for i in have[0])))
def at(k, s): return t[0].get(k, {}).get(("station", s), [0] * 5)
def far(p, q): return ((p[0] - q[0]) ** 2 + (p[2] - q[2]) ** 2) ** .5
if at("air", "pan")[4] != 2 or at("air", "pan")[1] < 1.05: wrong("the pan is not in the air", at("air", "pan"))
if far(at("change", "pan"), at("air", "pot")) > .1 or at("change", "pan")[4]: wrong("the pan is not where the pot was", at("change", "pan"), at("air", "pot"))
if far(at("change", "pot"), at("air", "pot")) < .25: wrong("the pot is still there", at("change", "pot"))
if far(at("change", "eggs"), at("near", "eggs")) < .1: wrong("the eggs did not move")
if at("late", "tray")[4] != 2 or far(at("near", "tray"), at("set", "tray")) < .8: wrong("the tray did not move", at("late", "tray"), at("set", "tray"))
if at("jar", "irons")[4] != 2: wrong("nobody holds the jar", at("jar", "irons"))
if far(at("set", "irons"), at("gone", "irons")) > .001 or at("gone", "irons")[4]: wrong("the jar is not back", at("set", "irons"), at("gone", "irons"))
sys.exit(1 if bad else 0)
P
r=$?; [ $r -ne 0 ] && tail -n 12 "$T"/?; if [ -n "$KEEP" ]; then cp "$T"/? "$KEEP"; fi; rm -r "$T"; exit $r
