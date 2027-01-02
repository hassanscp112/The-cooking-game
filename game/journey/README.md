# The journey

A mode of its own beside the endless game. `Journey.on` says which one it is; with it false nothing in this folder does anything.

At the start: JOURNEY, then EMPTY CART (an open cart and a cold fireplace) or FULL CART (both carts stand, the fire burns: to try the road at once, see `with_both_carts()`). Then TEACH ME or I CAN COOK, see `guide/`.

| File | What |
|---|---|
| `journey.gd` | begins, ends, saves; what lies where on the open cart; `carry(pose)` for the road; every deed of the fire |
| `open_cart.gd`, `joinery.gd` | the first cart, and what it is built of: planks with real grain, iron, nails, a lantern on its pole |
| `campfire.gd` | the first fire: an outline of all that is missing, where the four loads stand round the camp, which gap takes which piece, sparks, the flame that grows, the ash that spreads (`spread` in `../fire/bed.gdshader`). Tripod and pot belong to `../travel/` |
| `load.gd` | what the fire is made of, as one carries it: three stacks of stones and one armful of leaves and wood, numbers from 39870. They get smaller piece by piece while the hands lay them |
| `fire.glb`, `fire.png`, `fire.gdshader` | how stones, leaves and flints look, made by `tools/art/fireplace.py` |
| `rain.gd` | when it rains, which follows from day and hour alone, and what that does to the fire |
| `roof.gd` | the cloth roof: as a bundle on somebody's back, folded together on its hoops, half pulled and all the way over the cart |
| `roof_cloth.gd` | the shape of its cloth: over the hoops with folds, seams, hems and the ropes that tie it down, rolled up, and everything between |
| `linen.gd` | builds things out of sewn linen and rope, for `look/cloth.gdshader`; the pictures come from `tools/art/wagon_cloth.py` |
| `roof_part.gd` | the folded roof and the shelf: things like any other, numbers from 39893, and how two hands hold them |
| `ghost.gdshader` | the look of what isn't there yet, `Grey.ghost()` |
| `kitchen_comes.gd` | the second cart: the food cart is led in from the road, sold, unharnessed, pulled into the middle and set up by hand; the open cart becomes the storage |
| `grey.gd` | boxes, rods, stones and leaves for the grey version |

The hands are in `input/jobs/journey_*.gd` and `a_kitchen_*.gd`.

**One way for everything that isn't cooking** (Hassan, 2026-12-30: "more easy and gamified", "i still want immersion in stuff that are effortless to the player"): `input/easy_job.gd`. Look at it, a ring shows, hold the button, and the hands do it with a knock per piece. Let go and it stays as far as it is, for everybody. A friend who joins makes it faster. No hold is longer than about 5 seconds, pulling the kitchen cart in takes about 8. The row of pictures at the top is `ui/steps.gd`, fed by `Journey.steps()`.

**For the travel part:** `Journey.carry(pose)` every frame moves the cart and all that lies on it, seen from where it stands parked. `Transform3D.IDENTITY` parks it again and lets go of everything. What stands beside the cart stays behind.

**Nothing flies:** a stack of stones is carried in both arms, and in every gap the whole stack is set down and taken up again without its lowest stone (`journey_ring.gd`). The wood is laid out of the arm by the other hand, leaves first (`journey_wood.gd`). Then two flints are struck three times, or once in the right moment (`journey_spark.gd`). The tripod with its pot is one hold, `../travel/tripod_job.gd`.

**The pot of a new journey** is empty, as in the endless game: its first water comes out of the trough with the bucket. The travelers' own fire with its pot of soup burns from the start, and the two who sat there in the menu wait for their food.

**What is on the open cart on the first morning** is as little as in the endless game: a board, a knife, three bowls, salt, carrots, onions and a basket. Beef, more knives, the jug, the tray, a second basket, the rods, the saws and the wheelbarrow are brought one by one (`next_gift()`, `../evening/kits.gd`), and `place_of()` says where each lies. What the kitchen cart brings (`KitchenComes.BRINGS`) is the same as before.

**The roof** (`Journey.roof`): `NONE`, then `LOOSE` as soon as its rope is cut, then `DONE`. A traveler sets the bundle down beside the cart (`roof_stands()`). Cut open there are two things: the roof, folded together on its four hoops, and the shelf. The roof is set onto one end of the cart and pulled along it: hoop after hoop drops into its place and the cloth opens behind them (`journey_roof.gd`). The shelf is hung up beside it (`journey_shelf.gd`). `Journey.stands` has two entries, roof and shelf, `pulled` says how far the roof is, `hung` from which end. `shelved()` brings the six places, `covered()` keeps things dry.

**No room:** the cart has ten places. What comes after that stands on the ground beside the shelf's place (`Journey.ground`, the host says which) and stays there, also when there is room later: a cook holds the button on the crate and both hands lift it over (`lift_crate()`, `input/jobs/journey_crate.gd`). A sack is simply taken.

**The ring is closed:** eleven stones, and any of them fits beside any other, because every stone ends at the same spot on the line to its neighbour. `python3 tools/art/fireplace.py game/assets game/journey check` measures it, and so does `fire.tscn` in the game. Change the number of stones there and in `CampFire.STONES`.

**Who was first:** the host alone says what lies in which gap (`Journey.lay`), and in which place of the roof (`Journey.put`). Whoever comes second keeps the piece in the hand.

**The fire:** `Journey.warm()` is false until it burns; nobody comes to a cold camp. `Hearth.cold` keeps a fire from having flames, `Hearth.closed` keeps wood out of it.

**The kitchen cart** (`Journey.kitchen_cart.stage`): `COMES` behind a traveler with its horse, `WAITS` beside the road until 180 coins lie in the bowl, `PAID`, `FREE` when its harness is undone (now the open cart is pushed back), `MOVED` when that stands at `STORE` (now the new one is pulled in), `IN` in the middle with its two poles pushed away under it (now the roof goes up, over three notches), `DONE`. From then on the counter is the one of the endless game, and `Journey.stand` says where the open cart stands with all that lies on it. Both carts have one number each, how far they are on their way (`s`, `back`); everything else follows from it. The hands: `input/jobs/a_travel_undo.gd` for the harness, `a_kitchen_haul.gd` for both carts and the poles, `a_kitchen_roof.gd`. Nobody can move a cart while somebody eats (`held_up()` says why). The price bowl stands on a small shelf on the cart's side (`KitchenComes.SHELF`) and leaves with the coins once nobody looks. The new cart has its water, bread and knives with it from the road on; the salt tray and the first knives stay on the open cart: whatever stands fast on that cart must be named in `Journey.FIXED`, or it hangs in the air when the cart goes. Whoever makes a new solid thing here must put it in its place before it gets its body: for one step in the middle of the camp it knocks everything off the cart.

Checks: `journey/tests/kitchen.tscn` (one step at a time, each from a fresh start: `ONLY=_led`, `_paid`, `_aside`, `_pulled_in`, `_set_up`, `_cooks`, `_saved_early`, `_saved_late`, `_over_again`; all in one go doesn't work, because the seller of the first step sits down and waits for a soup), `four_kitchen.sh` and `LATE=1 four_kitchen.sh` (four cooks, two of them late; alone on the machine), `film_kitchen.tscn` (the film), `journey/tests/set_out.tscn`, `words.tscn`, `fire.tscn`, `roof.tscn` (these two with `SHOTS=DIR` and a screen save a picture of every step), `endless.tscn` (with the journey off nothing of it is there), `first_day.tscn` (real guests, says how many coins that makes), `four.sh` (four cooks, two of them late).

**What a station takes on the cart** (`packed.gd`): a crate with a linen cloth over it, one for each place in `Journey.STUFF`. The kettle needs none, it stands on the cart itself, in the place `Journey.TEA`. They ride along like the crates with food.

**Stations with another place on a journey**: `Journey.STATIONS`, asked by `Moves.first()`. Rice and dolma stand a step further in, because the first cart is the storage behind them later.
