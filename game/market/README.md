# Buying in the village

One motion each: press on a thing and a kilo of it is in your basket, press again for the next one, hold at the counter and all of it is paid. R, or the small button, puts one back. The hands do the rest where everybody sees it: they set the basket on the balance and pour coins out of the cooks' purse until the plank tips over and pulls the cord of a small brass bell. Hassan, 2026-12-30: "i still want immersion in stuff that are effortless to the player".

| File | What it is |
|---|---|
| `market.gd` | which shops are there, their hours (`hours(shop)`, 0 shut to 1 open), what is sold and paid. The host decides, `all()` tells everybody |
| `stall.gd` | one shop: shelves, balance, purse, slates, stations on their ropes. Its first lines name every empty node a shop needs |
| `shelf.gd` | one place on a shelf: how many lie there, how they look, which one goes next |
| `cut.gd`, `honey.gd`, `filled.gd` | today's cut, the honey, bags, jugs and flasks as they lie in the shop, before they are paid |
| `../stock/`, `../trader/` | what the camp still has of everything, and who fills the shelves again |
| `../evening/worth.gd` | **every price**: `WARES` what the shops sell, `CUTS` the butcher's round of seven days |
| `../input/jobs/a_market_take.gd` | press on a thing, its heap, its slate or a station on its ropes: into the basket, without one into the hand. Every press takes one more, R puts one back |
| `../input/jobs/a_market_take_full.gd` | both hands full and no basket: a grey ring says so, and nothing is dropped |
| `../input/jobs/a_market_buy.gd` | the counter: hold and all is laid down, paid and back on your arm. An `EasyJob`, so its ring is the one of the carts and the camp |
| `sound/`, `art/` | the bell and its recording (`SOURCES.md`), purse, coins, tags; `tags.png` are the animals' |
| `../shops/`, `../villagers/keeper.gd` | the rooms and who stands behind the counter. `Market` puts both together, on every device |

## How it works
- **Unpaid is not written on a thing.** It is whatever the shop sells and the cooks don't have yet. So nothing can go wrong when things change hands or lie in the basket.
- Every piece one sees on a shelf is a real one, and what is bought is gone until the farmer comes the next morning (`trader/README.md`). A press takes a whole kilo, bundle, string or bag (`lot` in `WARES`), and the slate says what that costs. Hassan, 2027-01-01: "Make it realistic, like for a kilo or a bunch of it, or a basket of tomatoes"; "I don't want it to be infinite... Even the shop needs to have an actual stock."
- On a journey one gets exactly what one carries home, puts it into its crate (`stock/README.md`), and comes again when it is used up. In the endless game the first one paid fills its crate for good (`food_garlic` in `Gifts.owned`), from then on it is free there. A station is a wooden tag in the shop and a bundle at the cart afterwards. Today's cut is a thing one carries home; forgotten, it lies on the second cutting board (`cut_home`), right on the wood, because a round hen that falls rolls away.
- You mean the counter when you look at the balance, the purse or whoever stands behind it, from up to 3.2 m away. You step to it by yourself (`Stall.before()`, found from the empty nodes, never a fixed place).
- The ring: half of it is what lies on the tray, half is what is paid. Let go on the way and it stays as far as it is. A short press only lays things down, the next one pays; a short press on something on the tray takes it off again.
- A basket to borrow stands by the door (node `basket`), four at most in all shops. An empty one that somebody left lying is back there after a while.
- A paid jar goes to the cart at once. What is bought and lies on the tray the keeper takes after three seconds. If the basket is full, foods whose crate is full by now make room.
- A station comes down on its ropes, one after the other, and stays on its straw until nobody is near the shop: nothing vanishes before anybody's eyes.
- Whoever changes their mind takes the thing off again, and the coins come back. What leaves the shop unpaid hops back.
- While every cook is in the village nobody new sets off for the cart (`nobody_at_the_cart`).
- The meat of today's cut has a taste nobody can taste: `cut`, all of one piece is ten. It goes into the soup with the juice (`~cut`), so a soup stays special when the meat fell apart in it. From `CUT_SHARE` in 100 g on a good dish pays `CUT_PAYS` more.

## Something new to buy
- A food: one line in `WARES` (its comment says what each word means), a crate in the pantry or a jar with `dry`, `filled` or `grains` at the cart, and in the shop's room a place for it. Look at `mass` on the food's card, so that "a kilo" is one. What one can't get again anywhere never runs out (`Worth.comes_again`), so nobody stands before an empty jar for ever.
- If a whole way of cooking needs it, a line in `NEEDS` (`evening/worth.gd`): then nobody asks for a burger while there are no buns.
- From far away: `shop = "trader"`. The trader has it on the cart and the farmer leaves a box of it in the village, once the camp has a place for it. No room has to be changed for it.
- Its place in a room: an empty node `ware_<id>` (how the top one lies) and `price_<id>`, at least 0.3 m from the next one, and the heap under it, piece by piece ("Goods that run out" in `tools/art/village/BUILDINGS.md` and `shops/README.md`). The same food in more places: `ware_<id>_2`, `ware_<id>_3`, with or without a slate. Nothing on a shelf may only look like food. Hassan about shelves with filler goods, 2026-12-31: "why only one reel ingredints and the others are low effort".
- A bag, a jug or a flask: what is in it is part of its shape and comes from `art/full.png`. A new one is a line in `tools/art/market_full.py`.
- Something that is used up at a station, and has no crate in the pantry (eggs, butter, the mortar's spices, charcoal): `station` in its line, and `brings` if one box fills many vessels. See `stock/README.md`.
- A station: `gift = "<id>"` and `called = "Tea kettle"` (the word under the dot at its tag) in its line, and `tag_<id>`, `rope_<id>`, `price_<id>` in the room. Travelers stop bringing it by themselves.
- A whole animal: `tag = "Sheep"` in its line, `station = "Animals"`, and its silhouette in `tools/art/market_tags.py` (`python3 tools/art/market_tags.py game/market/art`). Its tag leans in an empty box at the butcher's and on no wall, and the animal comes to the meat cart (`stock/README.md`). Only for a camp that has the meat cart. `Worth.tagged(id)` is true for it and for stations.
- Another place later on (larger village, town, capital): open its shops with `open_stall`. Give a gift `shop = true` when it moves into one.
- Never: a price that changes with time, something drawn by lot, something owed.
- The village lies on a hill. Ask `Item.near_ground(place, up)` whether something lies on the ground, never its `y`.

## A shop's counter
Empty nodes `keeper`, `plank`, `tray`, `bowl`, `purse`, `slate`, `door`, and `basket` (near the door, at most 0.6 m up) and `bell` (0.12 m of free wood beside the bowl). Tray and bowl 0.76 m apart and at most 0.35 m behind the front edge, 1.2 x 0.9 m of free floor before them.

## Tests

	godot --headless --fixed-fps 60 res://market/tests/buy.tscn         # every way of buying, in a shop of boards
	godot --headless --fixed-fps 60 res://market/tests/village.tscn     # a basket from the door, then everything by hand in the real shops, from how many places a look is enough, how long paying takes (SHOPS="butcher")
	market/tests/friends.sh                                             # four cooks at the grocer's, compared at the end. Needs the machine for itself
	market/tests/fingers.sh                                             # the same with a finger on the glass
	godot --headless --fixed-fps 20 res://stock/tests/days.tscn -- 2 170 6 14 1 3      # a stand-in cook whose soups eat the crates empty, and who goes shopping: amounts, prices, walks
	xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://market/tests/film_village.tscn -- OUT_DIR shops cuts cooked
	xvfb-run -a godot --rendering-driver opengl3 --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://market/tests/film_trip.tscn -- grocery butcher home gear cart full      # one round in each shop out of a cook's eyes, wherever it stands

Measured on 2027-01-01 with `stock/tests/days` (a stand-in cook who cooks soups all day and shops on foot):

| | served a day | earned | spent on food | walks |
|---|---|---|---|---|
| one cook, day 2 to 4 | 29, 25, 30 | 127, 108, 115 | 0, 30, 16 | one or two of about 100 s |
| four cooks, day 2 to 4 | 30, 66, 60 | 147, 252, 249 | 0, 78, 51 | two for each cook, about 120 s each |

So the full crates of the first morning last one good day, and after that food costs about a fifth of what is earned. In the real game it is less: the forest and the pond give food for nothing, and a rider brings three baskets home at once.
