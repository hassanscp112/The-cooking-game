# Travelling with the open cart

Only on a journey (`Journey.on`). Nothing here moves by itself: whatever changes its place is taken, carried and laid down by hands. Only the horse walks on its own feet.

| File | What |
|---|---|
| `travel.gd` | where poles, pot and wedge belong, the way to the next place, horse, every deed, and `SEAT`: the driver alone in the middle of the bench, the others on the side of the cart. `Travel.moving`, signal `arrived(place)` |
| `gear.gd` | a held thing that knows its places: `where` is "cart", "stand", "wheel", "peg", or "" when it lies anywhere |
| `fold_tripod.gd`, `pieces.gd` | the camp's own tripod taken apart into its poles, and how it folds |
| `wedge.gd` | the wedge under the wheel |
| `harness.gd` | shafts, leather loops, chains and reins, on the bent shape of the horse |
| `way.gd` | the line the cart drives, in metres |

The pot is the camp's own pot, see `../tripod/hung.gd`: it hangs on the chain, under the cart's back board, or stands on the ground.

**The hands** are in `input/jobs/a_travel_*.gd`, `travel_seat.gd`, `lift_pot.gd` and `push_pot.gd`:

1. the pot off its hook and under the back board, 2. the poles closed and onto the two hooks at the side, 3. the wedge onto its peg, in any order, by anybody
4. the horse comes with the first thing that is on the cart
5. the shafts lifted, which does up loop and chain, 6. the coiled reins taken off the collar and thrown to the bench, 7. up onto the seat, a flick of the reins

At the new place wedge, poles and pot go the other way. An outline shows where a thing belongs once somebody holds it.

**Two traps in a hand job that lets go:** set `f._bare = true`, or `flat_hands.gd` ends the job because the hand is empty; and start the way back from `h.shown`, not from `h.aim`, or the hand turns over on the spot.

**Height:** with its cloth roof the cart has 5 cm to spare under the village's bridge.

Checks: `tests/travel.tscn -- check journey` (the whole trip, played through the hands; `check journey roof` with the cloth roof), `-- touch journey` (do horse, shafts, chains and reins touch, and does nothing go through anything), `-- film under journey roof` (space under the bridge), `tests/travel_two.sh` (three players, alone on the machine). Films need a screen and `--write-movie`: `-- film pack journey`, also `ride`, `unpack`, `outside`, `close`, `bridge`.
