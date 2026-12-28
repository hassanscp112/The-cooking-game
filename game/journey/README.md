# The journey

A mode of its own beside the endless game. `Journey.on` says which one it is; with it false nothing in this folder does anything.

| File | What |
|---|---|
| `journey.gd` | begins, ends, saves; what lies where on the open cart; `carry(pose)` for the road; every deed of the fire |
| `open_cart.gd` | the first cart, still grey |
| `campfire.gd` | the first fire: an outline of all that is missing, the pieces lying round the camp (`scatter()`), what flies in, sparks, tripod |
| `load.gd` | what one has run together, on both arms |
| `rain.gd` | when it rains, which follows from day and hour alone, and what that does to the fire |
| `roof.gd`, `kit.gd` | the cloth roof: as a bundle on somebody's back, as an outline on the cart, and how it goes on |
| `ghost.gdshader` | the look of what isn't there yet, `Grey.ghost()` |
| `grey.gd` | boxes, rods, stones and leaves for the grey version |

The hands are in `input/jobs/journey_*.gd`.

**For the travel part:** `Journey.carry(pose)` every frame moves the cart and all that lies on it, seen from where it stands parked. `Transform3D.IDENTITY` parks it again and lets go of everything. What stands beside the cart stays behind.

**Who was first:** two may run over the same piece at once. Each has it for a moment, then the host says whose it is (`owner`). What goes into the fire place is told by the host alone (`throw_in`), because the order decides which place a piece gets.

**The fire:** `Journey.warm()` is false until it burns; nobody comes to a cold camp. `Hearth.cold` keeps a fire from having flames, `Hearth.closed` keeps wood out of it.

Checks: `journey/tests/set_out.tscn`, `words.tscn`, `fire.tscn`, `roof.tscn` (these two with `SHOTS=DIR` and a screen save a picture of every step), `endless.tscn` (with the journey off nothing of it is there), `first_day.tscn` (real guests, says how many coins that makes), `four.sh` (four cooks, two of them late).
