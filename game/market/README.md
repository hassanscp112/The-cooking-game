# Buying in the village

One motion each: press on a thing and it is in your basket, hold at the counter and all of it is paid. The hands do the rest where everybody sees it: they set the basket on the balance and pour coins out of the cooks' purse until the plank tips over and pulls the cord of a small brass bell. Hassan, 2026-12-30: "i still want immersion in stuff that are effortless to the player".

| File | What it is |
|---|---|
| `market.gd` | which shops are there, their hours (`hours(shop)`, 0 shut to 1 open), what is sold and paid. The host decides, `all()` tells everybody |
| `stall.gd` | one shop: shelves, balance, purse, slates, stations on their ropes. Its first lines name every empty node a shop needs |
| `cut.gd`, `honey.gd` | today's cut and the honey as they lie in the shop, before they are paid |
| `../evening/worth.gd` | **every price**: `WARES` what the shops sell, `CUTS` the butcher's round of seven days |
| `../input/jobs/a_market_take.gd` | press on a thing, its heap, its slate or a station on its ropes: into the basket, without one into the hand. The same again puts it back |
| `../input/jobs/a_market_take_full.gd` | both hands full and no basket: a grey ring says so, and nothing is dropped |
| `../input/jobs/a_market_buy.gd` | the counter: hold and all is laid down, paid and back on your arm. An `EasyJob`, so its ring is the one of the carts and the camp |
| `sound/`, `art/` | the bell and its recording (`SOURCES.md`), purse, coins, tags |
| `../shops/`, `../villagers/keeper.gd` | the rooms and who stands behind the counter. `Market` puts both together, on every device |

## How it works
- **Unpaid is not written on a thing.** It is whatever the shop sells and the cooks don't have yet. So nothing can go wrong when things change hands or lie in the basket.
- A food is bought once, from then on its crate at the cart is always full (`food_garlic` in `Gifts.owned`). A station is a wooden tag in the shop and a bundle at the cart afterwards. Today's cut is a thing one carries home; forgotten, it lies on the second cutting board (`cut_home`), right on the wood, because a round hen that falls rolls away.
- You mean the counter when you look at the balance, the purse or whoever stands behind it, from up to 3.2 m away. You step to it by yourself (`Stall.before()`, found from the empty nodes, never a fixed place).
- The ring: half of it is what lies on the tray, half is what is paid. Let go on the way and it stays as far as it is. A short press only lays things down, the next one pays; a short press on something on the tray takes it off again.
- A basket to borrow stands by the door (node `basket`), four at most in all shops. An empty one that somebody left lying is back there after a while.
- A paid jar goes to the cart at once. What is bought and lies on the tray the keeper takes after three seconds. If the basket is full, foods whose crate is full by now make room.
- A station comes down on its ropes, one after the other, and stays on its straw until nobody is near the shop: nothing vanishes before anybody's eyes.
- Whoever changes their mind takes the thing off again, and the coins come back. What leaves the shop unpaid hops back.
- While every cook is in the village nobody new sets off for the cart (`nobody_at_the_cart`).
- The meat of today's cut has a taste nobody can taste: `cut`, all of one piece is ten. It goes into the soup with the juice (`~cut`), so a soup stays special when the meat fell apart in it. From `CUT_SHARE` in 100 g on a good dish pays `CUT_PAYS` more.

## Something new to buy
- A food: one line in `WARES`, and in the shop's room an empty node `ware_<id>` (how the top one lies) and `price_<id>`, at least 0.3 m from the next one. Without a crate in the pantry it is worth nothing.
- What every cart has from the first morning (`Pantry.MORNING`) can lie in a shop too: `price = 0, start = true`, and the same two nodes. It costs nothing and its slate says it is yours. So nothing on a shelf only looks like food. Hassan about shelves with filler goods, 2026-12-31: "why only one reel ingredints and the others are low effort".
- The same food in more places: `ware_<id>_2`, `ware_<id>_3`, anywhere in the shop, with or without a slate `price_<id>_2`. In each of them lies a real one that one takes right there.
- More of the same that is only painted, a row of jars: `also_<id>_1`, `also_<id>_2` in its middle. A press there takes the real one nearest to it, so at most a step away.
- A station: `gift = "<id>"` and `called = "Tea kettle"` (the word under the dot at its tag) in its line, and `tag_<id>`, `rope_<id>`, `price_<id>` in the room. Travelers stop bringing it by themselves.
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
	godot --headless --fixed-fps 20 res://market/tests/days.tscn        # stand-in cooks who go shopping: how long until everything is bought, and is the walk worth it
	xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://market/tests/film_village.tscn -- OUT_DIR shops cuts cooked
	xvfb-run -a godot --rendering-driver opengl3 --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://market/tests/film_trip.tscn -- grocery butcher home gear cart full      # one round in each shop out of a cook's eyes, wherever it stands

Measured on 2026-12-27 with `days.tscn` (stand-in cooks who never dawdle, a player is slower): one cook has 119 coins after the first day and 28 of 29 things on the fourth morning (the run ended there, only the flour table was left), four cooks have 507 and buy everything on the second morning. A first big round takes 270 s with 20 things, later ones about 110 s. Today's cut for 14 coins brought about 33 more on that day, the one for 12 about 21.
