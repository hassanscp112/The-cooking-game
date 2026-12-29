# The journey

A mode of its own beside the endless game. `Journey.on` says which one it is; with it false nothing in this folder does anything.

| File | What |
|---|---|
| `journey.gd` | begins, ends, saves; what lies where on the open cart; `carry(pose)` for the road; every deed of the fire |
| `open_cart.gd`, `joinery.gd` | the first cart, and what it is built of: planks with real grain, iron, nails, a lantern on its pole |
| `campfire.gd` | the first fire: an outline of all that is missing, where the pieces lie round the camp (`scatter()`), which gap takes which piece, sparks, the flame that grows. Poles and pot belong to `../travel/` |
| `piece.gd` | one stone, one handful of leaves, one stick, one log, one flint: things like any other, numbers 39870 to 39892 |
| `fire.glb`, `fire.png`, `fire.gdshader` | how stones, leaves and flints look, made by `tools/art/fireplace.py` |
| `rain.gd` | when it rains, which follows from day and hour alone, and what that does to the fire |
| `roof.gd` | the cloth roof: as a bundle on somebody's back, as outlines on the cart, as it stands there, and the cloth that is pulled over |
| `roof_cloth.gd` | the shape of its cloth: over the hoops with folds, seams, hems and the ropes that tie it down, rolled up, and everything between |
| `linen.gd` | builds things out of sewn linen and rope, for `look/cloth.gdshader`; the pictures come from `tools/art/wagon_cloth.py` |
| `roof_part.gd` | one hoop, the shelf, the roll of cloth: things like any other, numbers 39893 to 39898, and how two hands hold them |
| `ghost.gdshader` | the look of what isn't there yet, `Grey.ghost()` |
| `kitchen_comes.gd` | the second cart: the food cart is led in from the road, sold, unharnessed, pulled into the middle and set up by hand; the open cart becomes the storage |
| `grey.gd` | boxes, rods, stones and leaves for the grey version |

The hands are in `input/jobs/journey_*.gd`.

**For the travel part:** `Journey.carry(pose)` every frame moves the cart and all that lies on it, seen from where it stands parked. `Transform3D.IDENTITY` parks it again and lets go of everything. What stands beside the cart stays behind.

**Nothing flies:** a piece is taken with the hands, a stone with both, carried, and laid into a gap by the hands (`input/jobs/journey_lay.gd`). Leaves come before wood, a stone may come at any time.

**The roof** (`Journey.roof`): `NONE`, then `LOOSE` as soon as its rope is cut, then `DONE`. A traveler sets the bundle down beside the cart (`roof_stands()`). Cut open it falls apart into six things (`comes_loose()`), and each goes to its place by hand (`input/jobs/journey_roof.gd`): a hoop into the nearest of four, the cloth only when all four stand, the shelf any time. `Journey.stands` says what is on the cart, `pulled` how far the cloth is over it. `shelved()` brings the six places, `covered()` keeps things dry.

**No room:** the cart has ten places. What comes after that stands on the ground beside the shelf's place (`Journey.ground`, the host says which) and stays there, also when there is room later: a cook holds the button on the crate and both hands lift it over (`lift_crate()`, `input/jobs/journey_crate.gd`). A sack is simply taken.

**The ring is closed:** eleven stones, and any of them fits beside any other, because every stone ends at the same spot on the line to its neighbour. `python3 tools/art/fireplace.py game/assets game/journey check` measures it, and so does `fire.tscn` in the game. Change the number of stones there and in `CampFire.STONES`.

**Who was first:** the host alone says what lies in which gap (`Journey.lay`), and in which place of the roof (`Journey.put`). Whoever comes second keeps the piece in the hand.

**The fire:** `Journey.warm()` is false until it burns; nobody comes to a cold camp. `Hearth.cold` keeps a fire from having flames, `Hearth.closed` keeps wood out of it.

**The kitchen cart** (`Journey.kitchen_cart.stage`): `COMES` behind a traveler with its horse, `WAITS` beside the road until 180 coins lie in the bowl, `PAID`, `FREE` when its harness is undone (now the open cart is pushed back), `MOVED` when that stands at `STORE` (now the new one is pulled in), `IN` in the middle (two poles go under it, the roof goes up in three heaves), `DONE`. From then on the counter is the one of the endless game, and `Journey.stand` says where the open cart stands with all that lies on it. Both carts have one number each, how far they are on their way (`s`, `back`); everything else follows from it. The hands: `input/jobs/a_kitchen_*.gd` and `a_travel_shafts.gd`. Nobody can move a cart while somebody eats (`held_up()` says why). The price bowl stands on a small shelf on the cart's side (`KitchenComes.SHELF`) and leaves with the coins once nobody looks. The new cart has its water, bread and knives with it from the road on; the salt tray and the first knives stay on the open cart: whatever stands fast on that cart must be named in `Journey.FIXED`, or it hangs in the air when the cart goes. Whoever makes a new solid thing here must put it in its place before it gets its body: for one step in the middle of the camp it knocks everything off the cart.

Checks: `journey/tests/kitchen.tscn` (one step at a time, each from a fresh start: `ONLY=_led`, `_paid`, `_aside`, `_pulled_in`, `_set_up`, `_cooks`, `_saved_early`, `_saved_late`, `_over_again`; all in one go doesn't work, because the seller of the first step sits down and waits for a soup), `four_kitchen.sh` and `LATE=1 four_kitchen.sh` (four cooks, two of them late; alone on the machine), `film_kitchen.tscn` (the film), `journey/tests/set_out.tscn`, `words.tscn`, `fire.tscn`, `roof.tscn` (these two with `SHOTS=DIR` and a screen save a picture of every step), `endless.tscn` (with the journey off nothing of it is there), `first_day.tscn` (real guests, says how many coins that makes), `four.sh` (four cooks, two of them late).
