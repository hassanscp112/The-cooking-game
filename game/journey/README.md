# The journey

A mode of its own beside the endless game. `Journey.on` says which one it is; with it false nothing in this folder does anything.

| File | What |
|---|---|
| `journey.gd` | begins, ends, saves; what lies where on the open cart; `carry(pose)` for the road; every deed of the fire |
| `open_cart.gd` | the first cart, still grey |
| `campfire.gd` | the fire built by hand: ring, leaves and wood, sparks, breath, tripod |
| `load.gd` | both arms full of stones, or of leaves and wood |
| `rain.gd` | when it rains, which follows from day and hour alone, and what that does to the fire |
| `roof.gd` | the cloth roof, its rack, the cloth over it in the morning, the toy wagon |
| `grey.gd` | boxes, rods, stones and leaves for the grey version |

The hands are in `input/jobs/journey_*.gd`.

**For the travel part:** `Journey.carry(pose)` every frame moves the cart and all that lies on it, seen from where it stands parked. `Transform3D.IDENTITY` parks it again and lets go of everything. What stands beside the cart stays behind. `Journey.sail = 0..1` rolls the sail over the fire up onto the cart (0) or out (1), with its two poles; set it on every device, it is saved and told to who comes late. `fire_dry()` says whether the sail keeps the rain off.

**The fire:** `Journey.warm()` is false until it burns; nobody comes to a cold camp. `Hearth.cold` keeps a fire from having flames, `Hearth.closed` keeps wood out of it.

Checks: `journey/tests/set_out.tscn`, `words.tscn`, `fire.tscn`, `roof.tscn` (these two with `SHOTS=DIR` and a screen save a picture of every step), `endless.tscn` (with the journey off nothing of it is there), `first_day.tscn` (real guests, says how many coins that makes), `four.sh` (four cooks, two of them late).
