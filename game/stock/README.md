# What the camp still has

Food runs out in the journey (`Stock.counts`), and more comes from a shop, a trader, the forest or the pond. In the endless mode every crate and jar is always full. What a new food needs for it: the head of `stock.gd` and `market/README.md`.

## Unloading
With a basket on the arm look at the crates and press R once. With a bag, a flask or a bowl in the hand press R, or click on its jar. Nobody has to carry things one by one.

- `input/jobs/a_stock_unload.gd` is the motion. Vegetables go by handfuls of five into their crates, in an arc out of the hand. For lentils, oil and pepper the cook takes the bag out of the basket, steps to the jar, tips it, and folds the empty bag.
- It stops when one walks away or presses again. What has no room stays in the basket: a crate that is full, and a bag whose jar has room for less than half of it (`HALF`), so nobody pours away what was paid.
- The host decides and counts. `sends_home(basket, kind)` is a handful on its way (`under_way()`, a save counts it as arrived), `opens(bag)` pours, `folds` takes the empty bag away. Every player sees and hears it.
- `belongs_in(kind)` finds the crate or jar. A new food needs nothing for it, if it has a crate in the pantry or a jar with `dry` or `refills` on its card.
- A closed bag from a shop has no `grains` and no `heap` of its own on its card (`market.gd`, `_cards`), otherwise it can be poured out like an open sack and holds more than was paid.

## What stands at a station
Eggs and butter at the pan, the mortar's sixteen bowls and the lemon juice, charcoal at the manqal. `station = "Mortars"` in its line in `WARES` says so: the slate counts it only when that station stands at the camp. The charcoal grill's spice rub and barbecue sauce are jars of their own, sold by the trader once a grill stands there.

The big stations' sauces, pickles and onions, the spring onions for noodles, the shawarma meat and the buns are ordinary lines in `WARES` too, each with its own bowl as `thing`. Buns are sold in a basket (`bun_basket` in `part.gd`) and go into their crate like butter. A bowl that would look empty in a shop gets a surface in `market/filled.gd`.

- **A bowl that one tips out of**: `stocked = {cumin = 60.0}` on its card, the food and the grams when it is full. Its level is kept like a jar's. Whoever pours says it with `strewed(it, grams)`; with `all` every device works the same out itself and nothing is sent. Its own script draws how full it is, so `Stock` only tells it while something falls in: `gets_some(where, dt)`.
- **A set**: `thing = "mortar_box"` and `brings = ["lemon_juice"]` in `WARES`, and `box = "mortar_box"` on the card of everything it fills. One sweep along the rows fills all of them (`SWEEP` in `stock.gd`, state SWEEP in `a_stock_unload.gd`). Each bowl gets what it lacks, and a bowl that is full takes nothing. It counts as used up when the emptiest of them is.
- **Single pieces** lie in a crate of their own like any vegetable: eggs in `pan/store.gd`.
- Coals burn only on a journey (`BURNS` in `kebab/manqal.gd`), and never below their embers (`EMBERS` in `coals.gd`).

## What a station hands out piece by piece
Leaves, chops, onions and vegetables for dolma, the handfuls in the pizza tubs, the pile of flatbreads, the leg on its peg, the animals on the meat cart. None of them is a jar or a crate: the station draws how much there is, `Stock` only counts.

- `st.pile("leaf", "dolma_basket", dish, 60)` says that there is such a pile, which ware fills it, where it stands and how many are in a full one. `st.piled("leaf")` is how many are left (plenty where nothing runs out), `st.gives_out("leaf")` takes one, with -1 it is put back. Whoever takes it says so, once, on one device.
- **Real things that lie there** (a leg, a sheep): the host counts them and asks `st.missing("sheep", lie)`, makes or takes away so many, and says `st.brought("sheep", n)`. Nobody else says anything, also not when one is carried off or a save is loaded.
- **Filled from a basket** (`dolma_basket`, `pizza_basket`, `flatbread`): the ware's own card is in `part.gd`, what one sees in it in `market/filled.gd`. While it is poured out `Stock` calls `gets_pieces(lip, dt)` on the station's thing. A basket with `brings` fills all its piles at once.
- **Whole animals** are bought as a tag (`tag = "Sheep"` in `WARES`), see `market/README.md`. They come to the meat cart when no cook is near it, or after half a minute.
- Shawarma: a stack on a stump is all there is. Slices off a tray are laid on a free stump, or on a stack of the same meat. Rolls, pans and stumps are in the save.

## The shopping list
`shopping_list.gd`, a child of `evening/order_fan.gd`: in the village Tab shows what is under a third of a full crate or jar (`LOW`), at most ten lines, shop by shop, the emptiest first. What already lies in a basket or a hand gets a full dot and turns pale. What nobody sells is never on it.

## Check it
    godot --headless --fixed-fps 60 --path . res://stock/tests/list.tscn
    godot --headless --fixed-fps 60 --path . res://stock/tests/stock.tscn
    godot --headless --fixed-fps 60 --path . res://stock/tests/unload.tscn -- _basket _a_bag_in_the_hand _what_is_full_stays      # also _an_empty_crate _walks_away _is_saved _endless _at_the_grill _at_the_big_stations. OUT=dir takes pictures
    godot --headless --fixed-fps 60 --path . res://stock/tests/eggs.tscn          # also mortar_box.tscn, coal.tscn
    godot --headless --fixed-fps 60 --path . res://stock/tests/days.tscn          # some days of one cook: what is used up, what it costs
    godot --headless --fixed-fps 60 --path . res://stock/tests/piles.tscn         # also _dolma _pizza _breads _leg _animals _a_tag _stacks _saved _no_journey
    stock/tests/friends.sh        # three players and what stands at the stations; the third one comes late
    ride/tests/two.sh food        # two players unload, both have the same in their crates afterwards
