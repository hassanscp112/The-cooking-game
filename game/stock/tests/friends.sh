#!/bin/bash
# Three cooks on a journey, on this machine, no screen: what one pours out of the mortar's bowls, takes from the eggs or tips out of the charcoal basket is gone for all of them,
# the box fills the bowls for all, and who comes late finds everything as it is.
#   stock/tests/friends.sh        (needs `godot` on the path; about one minute, nothing else beside it. KEEP=DIR keeps the logs)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 200 godot --headless --max-fps 60 res://stock/tests/friends_play.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
play a "cart save; fast 2; journey; start; calm; flag up; until 2; kit mortar; kit pan; kit manqal; need stations; wait 2; pours cumin 60; eggs 3; flag a1; after b1; wait 2; levels one; flag one_a; after one_b; empties .3; box; wait 1; flag low; after b2; wait 2; levels two; until 3; after c1; wait 2; levels three; flag three_a; after three_b; after three_c; wait 2" &
play b "cart save; fast 2; after up; join 127.0.0.1; until 2; need stations; after a1; pours chickpea 40; strews 12; flag b1; wait 2; levels one; flag one_b; after low; box; wait 1; sweeps; flag b2; wait 2; levels two; after c1; wait 2; levels three; flag three_b; after three_c; wait 2" &
play c "cart save; fast 2; after b2; join 127.0.0.1; until 3; need stations; wait 2; pours saffron 20; flag c1; wait 2; levels three; flag three_c; after three_b; wait 2" &
wait
grep -hE "SCRIPT ERROR|NEVER SEEN|rpc|SWEPT" "$T"/*.log | sort | uniq -c | head -20
python3 -I - "$T" <<'P'
import json, sys
T = sys.argv[1]; bad = 0
def say(ok, *w):
    global bad
    bad += not ok; print("ok " if ok else "BAD", *w)
def line(n, word):
    l = [l.split(" ", 2)[2] for l in open(f"{T}/{n}.log", errors="replace") if l.startswith("LEVELS " + word + " ")]
    return json.loads(l[-1]) if l else {}
for word, who in (("one", "b"), ("two", "b"), ("three", "bc")):
    h = line("a", word)
    say(len(h) > 20, "host", word, json.dumps(h)[:1400])
    for n in who:
        e = line(n, word); off = {k: (h.get(k), e.get(k)) for k in set(h) | set(e) if abs(float(h.get(k, -99)) - float(e.get(k, -99))) > 1.0}
        say(not off, n, word, "has the same", off)
one, two, three = line("a", "one"), line("a", "two"), line("a", "three")
say(abs(one.get("spice_bowl 307", 0) - (60 - 60 * .12)) < .3 and abs(one.get("deep_bowl 317", 0) - (320 - 40 * 1.7)) < 1 and one.get("egg") == 9, "what two of them took is gone")
say(any(k.startswith("charcoal") and abs(v - 33) < .2 for k, v in one.items()), "so is the charcoal")
say(all(two.get(k, 0) > v * .97 for k, v in {"spice_bowl 307": 60, "deep_bowl 317": 320, "spice_bowl 306": 60}.items()), "the box filled all")
say(abs(three.get("spice_bowl 310", 0) - 3.6) < .1, "and the late one's saffron counts for all")
print("all well" if not bad else f"{bad} wrong")
P
[ -n "$KEEP" ] && mkdir -p "$KEEP" && cp -r "$T"/* "$KEEP"; rm -rf "$T"
