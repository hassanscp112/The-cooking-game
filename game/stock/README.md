# What the camp still has

Food runs out in the journey (`Stock.counts`), and more comes from a shop, a trader, the forest or the pond. In the endless mode every crate and jar is always full. What a new food needs for it: the head of `stock.gd` and `market/README.md`.

## Unloading
With a basket on the arm look at the crates and press R once. With a bag, a flask or a bowl in the hand press R, or click on its jar. Nobody has to carry things one by one.

- `input/jobs/a_stock_unload.gd` is the motion. Vegetables go by handfuls of five into their crates, in an arc out of the hand. For lentils, oil and pepper the cook takes the bag out of the basket, steps to the jar, tips it, and folds the empty bag.
- It stops when one walks away or presses again. What has no room stays in the basket: a crate that is full, and a bag whose jar has room for less than half of it (`HALF`), so nobody pours away what was paid.
- The host decides and counts. `sends_home(basket, kind)` is a handful on its way (`under_way()`, a save counts it as arrived), `opens(bag)` pours, `folds` takes the empty bag away. Every player sees and hears it.
- `belongs_in(kind)` finds the crate or jar. A new food needs nothing for it, if it has a crate in the pantry or a jar with `dry` or `refills` on its card.
- A closed bag from a shop has no `grains` and no `heap` of its own on its card (`market.gd`, `_cards`), otherwise it can be poured out like an open sack and holds more than was paid.

## The shopping list
`shopping_list.gd`, a child of `evening/order_fan.gd`: in the village Tab shows what is under a third of a full crate or jar (`LOW`), at most ten lines, shop by shop, the emptiest first. What already lies in a basket or a hand gets a full dot and turns pale. What nobody sells is never on it.

## Check it
    godot --headless --fixed-fps 60 --path . res://stock/tests/list.tscn
    godot --headless --fixed-fps 60 --path . res://stock/tests/stock.tscn
    godot --headless --fixed-fps 60 --path . res://stock/tests/unload.tscn -- _basket _a_bag_in_the_hand _what_is_full_stays      # also _an_empty_crate _walks_away _is_saved _endless. OUT=dir takes pictures
    ride/tests/two.sh food        # two players unload, both have the same in their crates afterwards
