# Pizza (and what the oven does to it)

A flat dough becomes a pizza with the first thing that lands on it, whatever it is: sauce out of a ladle, strewn cheese, a piece from a hand, a knife or a board. Nothing is prepared, everything lies where it was dropped and is baked as it lies.

- `pizzas.gd` (node `Pizzas`) knows all pizzas, the shelf with the bowls, and what friends are told. `pizza.gd` is one of them: sauce and cheese as a picture of heights, every topping as a piece of its own, how it bakes. `piece.gd` cuts it, `slice.gd` is a slice, `strings.gd` the cheese between two of them, `strewn.gd` the foods one strews.
- `shelf.gd`: a small table by itself behind `end_left`, 10 cm higher. The bakers' table stays as the dough part lays it.
- The motions: `input/jobs/pizza_spread.gd` (ladle), `pizza_scatter.gd` (a handful, or a pile on a knife), `pizza_refill.gd` (back at a bowl), `pizza_cut.gd` (the knife), `oven_peel.gd` (the long peel), `oven_hot.gd` (bare hands leave it alone). `pizza_cut` asks before `cut`.
- The oven: `oven/oven.gd`, node `Oven`. `heat_at(place, facing)` 0 to 1 is all a pizza needs to know of its fire.

## For other parts
- `Dish.of(kitchen, thing)` works for a whole pizza and for a slice: `what` is "pizza". There is no plate yet, a slice goes from hand to hand.
- A dough that is a pizza: `kitchen.get_node("Pizzas").all.has(dough.id)`. Its `Dough` lies below, hidden. Leave it alone, see `Dough.taken()`.
- A new food needs nothing to go on a pizza, if it is a `Food` or lies in `cooking/larder.gd`. One that is strewn by the handful is one line in `Strewn.KINDS`.
- Numbers: 39810 the crock with the sauce, 39811 its ladle, 39850 the peel.
- Nothing may be `preload`ed in a `part.gd`: it wakes classes that ask for all parts before all parts are there.

## No crosses
The knife never cuts at a right angle over another cut: near one the line turns away, and falls into thirds, which makes six slices. More cuts beside the middle run side by side. The crust has no cut marks.

## Tests
    godot --headless --fixed-fps 60 res://tests/pizza.tscn        # sauce to slice, 37 checks. `-- _cutting` only that
    tests/pizza_two.sh                                            # three players at one pizza, about 80 seconds
    godot res://tests/pizza_try.tscn -- OUT_DIR "start; flat .155 3.45 -.25; sauce 75 60; cheese 85; heat 14 .8; shot a"    # pictures; all commands: top of pizza_try.gd and its match
