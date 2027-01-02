# Pizza (and what the oven does to it)

A flat dough becomes a pizza with the first thing that lands on it, whatever it is: sauce out of a ladle, strewn cheese, a piece from a hand, a knife or a board. Nothing is prepared, everything lies where it was dropped and is baked as it lies.

- `pizzas.gd` (node `Pizzas`) knows all pizzas, the shelf with the bowls, and what friends are told. `pizza.gd` is one of them: sauce and cheese as a picture of heights, every topping as a piece of its own, how it bakes. `piece.gd` cuts it, `slice.gd` is a slice, `strings.gd` the cheese between two of them, `strewn.gd` the foods one strews.
- `shelf.gd`: the step behind the bakers' bench, 10 cm higher, a table by itself. Nothing tall stands on the bench before it, and every bowl has a hand's width to the next: what one takes off goes back at the first try (`TABLES=end_left,pizza_shelf godot .. tests/put_back.tscn`). Places: `_set_table()`, and the rings they wore into the wood in `tools/stations/bakers_bench.py`.
- The motions: `input/jobs/pizza_spread.gd` (ladle), `pizza_scatter.gd` (a handful, or a pile on a knife), `pizza_refill.gd` (back at a bowl; on a journey the tubs run out, twelve handfuls each, `stock/README.md`), `pizza_ladle.gd` (a click on the crock takes its ladle out, full), `pizza_cut.gd` (the knife, or `pizza_wheel.gd`, the rolling cutter), `oven_peel.gd` (the long peel), `oven_hot.gd` (bare hands leave it alone). `pizza_cut` asks before `cut`.
- The oven: `oven/oven.gd`, node `Oven`. `heat_at(place, facing)` 0 to 1 is all a pizza needs to know of its fire.

## Pressing is enough
Every motion goes on calmly by itself while the button is down (`HandJob.alone`), and faster when the hand moves: one press pours about 105 ml of sauce and the ladle's back spreads it in a spiral (`Pizzas.glide`), a handful of cheese falls over all of it in about six seconds, the peel turns a pizza in the oven, and the cutter makes one cut after the other, 60 degrees further each time, until there are six slices. The check: `tests/pizza.tscn -- _all_alone`.

## How it looks
- `base.gdshader`: dough, sauce and molten cheese. The rim is a tube, and its skin is laid round it (`tube`: UV2.y goes on beyond 1 down its outer side), so nothing is stretched. Blisters stand up, are golden first and then brown. Fat stands in the thin cheese.
- What is wet mirrors the gap between the trees: `mirrors()` in `pizza.gdshaderinc`. It is mixed into the paint and not into the light, so at night it doesn't glow.
- A strewn piece of cheese is three thin strands (`Shreds.few()`), 42 triangles.
- `piece.gd` works out the same shape once more for the slices. Whoever changes a vertex() in a shader here (also `wilts()`) changes it there too.
- Fresh from the oven it steams until `warm` is under 0.3.
- Pictures of all stages: `tests/pizza_try.tscn`, `flat .155; sauce 95 60; cheese 85; strewn basil 2.5; heat 13 .95; bcam -0.1 .16 -.36 -.1 0.01 -.10 34; shot a`.

## For other parts
- `Dish.of(kitchen, thing)` works for a whole pizza and for a slice: `what` is "pizza". There is no plate yet, a slice goes from hand to hand.
- A dough that is a pizza: `kitchen.get_node("Pizzas").all.has(dough.id)`. Its `Dough` lies below, hidden. Leave it alone, see `Dough.taken()`.
- A new food needs nothing to go on a pizza, if it is a `Food` or lies in `cooking/larder.gd`. One that is strewn by the handful is one line in `Strewn.KINDS`, and a bowl of it stands on the shelf then, unless it is something rare (`fame/`).
- Numbers: 39810 the crock with the sauce, 39811 its ladle, 39812 the cutter, 39850 the peel.
- Nothing may be `preload`ed in a `part.gd`: it wakes classes that ask for all parts before all parts are there.

## No crosses
The knife never cuts at a right angle over another cut: near one the line turns away, and falls into thirds, which makes six slices. More cuts beside the middle run side by side. The crust has no cut marks.

## Tests
    godot --headless --fixed-fps 60 res://tests/pizza.tscn        # sauce to slice, 37 checks. `-- _cutting` only that
    tests/pizza_two.sh                                            # three players at one pizza, about 80 seconds
    godot res://tests/pizza_try.tscn -- OUT_DIR "start; flat .155 3.45 -.25; sauce 75 60; cheese 85; heat 14 .8; shot a"    # pictures; all commands: top of pizza_try.gd and its match
