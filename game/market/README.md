# Buying in the village

Players walk into a shop, take a thing off the shelf, lay it on the low balance on the counter and tip coins out of the cooks' purse into the bowl until the plank tips over. The approved plan has the why; this is where things are.

| File | What it is |
|---|---|
| `market.gd` | which shops are there, their hours (`hours(shop)`, 0 shut to 1 open), what is sold and paid. The host decides, `all()` tells everybody |
| `stall.gd` | one shop: shelves, balance, purse, slates, stations on their ropes. Its first lines name every empty node a shop needs |
| `cut.gd`, `honey.gd` | today's cut and the honey as they lie in the shop, before they are paid |
| `../evening/worth.gd` | **every price**: `WARES` what the shops sell, `CUTS` the butcher's round of seven days |
| `../input/jobs/a_market_take.gd`, `a_market_basket.gd`, `market_pay.gd` | the hands: take and lay down, empty the basket, tip the purse |
| `../shops/`, `../villagers/keeper.gd` | the rooms and who stands behind the counter. `Market` puts both together, on every device |

## How it works
- **Unpaid is not written on a thing.** It is whatever the shop sells and the cooks don't have yet. So nothing can go wrong when things change hands or lie in the basket.
- A food is bought once, from then on its crate at the cart is always full (`food_garlic` in `Gifts.owned`). A station is a wooden tag in the shop and a bundle at the cart afterwards. Today's cut is a thing one carries home; forgotten, it lies on the second cutting board (`cut_home`), right on the wood, because a round hen that falls rolls away.
- Whoever changes their mind takes the thing off again, and the coins come back. What leaves the shop unpaid hops back.
- While every cook is in the village nobody new sets off for the cart (`nobody_at_the_cart`).
- The meat of today's cut has a taste nobody can taste: `cut`, all of one piece is ten. It goes into the soup with the juice (`~cut`), so a soup stays special when the meat fell apart in it. From `CUT_SHARE` in 100 g on a good dish pays `CUT_PAYS` more.

## Something new to buy
- A food: one line in `WARES`, and in the shop's room an empty node `ware_<id>` (how the top one lies) and `price_<id>`. Without a crate in the pantry it is worth nothing.
- A station: `gift = "<id>"` in its line, and `tag_<id>`, `rope_<id>`, `price_<id>` in the room. Travelers stop bringing it by themselves.
- Another place later on (larger village, town, capital): open its shops with `open_stall`. Give a gift `shop = true` when it moves into one.
- Never: a price that changes with time, something drawn by lot, something owed.
- The village lies on a hill. Ask `Item.near_ground(place, up)` whether something lies on the ground, never its `y`.

## Tests

	godot --headless --fixed-fps 60 res://market/tests/buy.tscn         # every way of buying, in a shop of boards
	godot --headless --fixed-fps 60 res://market/tests/village.tscn     # one of everything by hand in the real shops, and from how many places a hand gets at it (SHOPS="butcher")
	market/tests/friends.sh                                             # four cooks at the grocer's, compared at the end. Needs the machine for itself
	godot --headless --fixed-fps 20 res://market/tests/days.tscn        # stand-in cooks who go shopping: how long until everything is bought, and is the walk worth it
	xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://market/tests/film_village.tscn -- OUT_DIR shops cuts cooked
	xvfb-run -a godot --rendering-driver opengl3 --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://market/tests/film_trip.tscn -- grocery butcher home gear cart full      # a shopping trip out of a cook's eyes

Measured on 2026-12-27 with `days.tscn` (stand-in cooks who never dawdle, a player is slower): one cook has 119 coins after the first day and 28 of 29 things on the fourth morning (the run ended there, only the flour table was left), four cooks have 507 and buy everything on the second morning. A first big round takes 270 s with 20 things, later ones about 110 s. Today's cut for 14 coins brought about 33 more on that day, the one for 12 about 21.
