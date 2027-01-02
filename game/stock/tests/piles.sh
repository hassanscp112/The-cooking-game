#!/bin/bash
# Three cooks on a journey, on this machine, no screen: a friend takes the leg, a hen, a bread and a stack of meat, lays some of it back, uses up the rest, and pours out a basket for dolma.
# All of them have the same afterwards, also who comes late.
#   stock/tests/piles.sh        (needs `godot` on the path; about three minutes, nothing else beside it. KEEP=DIR keeps the logs)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 400 godot --headless --max-fps 60 res://stock/tests/piles_play.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
play a "cart save; fast 2; journey; start; calm; flag up; until 2; kit rice; kit flour; kit oven; kit sheep; kit roast; kit shawarma; need piles; wait 2; counts one; flag a1; after one_b; after b1; wait 2; counts two; flag two_a; after two_b; after cut; splits 0 5; splits 2 4; flag cut_too; after b2; wait 2; counts three; flag three_a; after three_b; fills dolma_basket; flag full; after b3; wait 2; buys sheep 1; buys lamb_leg 1; buys hen 1; buys pizza_basket 1; wait 34; counts four; flag four_a; after four_b; flag late; until 3; after c1; wait 2; counts five; flag five_a; after five_b; after five_c; wait 2" &
play b "cart save; fast 2; after up; join 127.0.0.1; until 2; need piles; after a1; wait 1; counts one; flag one_b; grabs hen; goes; flag b1; after two_a; counts two; flag two_b; lays; grabs hen; goes; uses; grabs lamb_leg; goes; uses; grabs flatbread; goes; uses; grabs slices 2; goes; flag cut; splits 0 5; splits 2 4; after cut_too; lays_on 0; grabs slices 3; goes; flag b2; after three_a; counts three; flag three_b; after full; fills dolma_basket; empties_it dolma_basket; flag b3; after four_a; counts four; flag four_b; after c1; wait 2; counts five; flag five_b; after five_c; wait 2" &
play c "cart save; fast 2; after late; join 127.0.0.1; until 3; need piles_late; wait 3; grabs slices 1; goes; uses; flag c1; wait 2; counts five; flag five_c; after five_b; wait 2" &
wait
grep -hE "SCRIPT ERROR|NEVER SEEN|rpc|GRABBED|LAID|POURED" "$T"/*.log | sort | uniq -c | head -30
python3 -I - "$T" <<'P'
import json, sys
T = sys.argv[1]; bad = 0
def say(ok, *w):
    global bad
    bad += not ok; print("ok " if ok else "BAD", *w)
def line(n, word):
    l = [l.split(" ", 2)[2] for l in open(f"{T}/{n}.log", errors="replace") if l.startswith("COUNTS " + word + " ")]
    return json.loads(l[-1]) if l else {}
for word, who in (("one", "b"), ("two", "b"), ("three", "b"), ("four", "b"), ("five", "bc")):
    h = line("a", word)
    say(bool(h), "host", word, json.dumps(h)[:900])
    for n in who:
        e = line(n, word); off = {k: (h.get(k), e.get(k)) for k in set(h) | set(e) if h.get(k) != e.get(k)}
        say(not off, n, word, "has the same", off)
one, two, three, four, five = (line("a", w) for w in ("one", "two", "three", "four", "five"))
p = lambda o, k: o.get("piles", {}).get(k)
say(p(two, "hen") == p(one, "hen") - 1 and two["held"] == 1, "a hen in a friend's hand is not on the cart")
say(p(three, "hen") == p(one, "hen") - 1 and p(three, "lamb_leg") == 0 and p(three, "flatbread") == p(one, "flatbread") - 1, "one hen, the leg and a bread are used up, and nobody brought others")
say(three["stumps"] == [9, 16, 0, 0] and three["stacks"] == one["stacks"] - 1, "four slices lie on the five now, and another stack is in a hand")
say(p(four, "sheep") == p(one, "sheep") and p(four, "lamb_leg") == 1 and p(four, "hen") == p(one, "hen") and four["leg"] == 1, "what was bought lies there")
say(five["stumps"] == [9, 0, 0, 0], "and what the late one takes is gone for all")
say(four["lie"] == one["lie"], "nobody brings a hen before one's eyes, but after half a minute it is there")
print("all well" if not bad else f"{bad} wrong")
P
[ -n "$KEEP" ] && mkdir -p "$KEEP" && cp -r "$T"/* "$KEEP"; rm -rf "$T"
