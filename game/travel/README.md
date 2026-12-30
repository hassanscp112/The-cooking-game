# Travelling with the open cart

Only on a journey (`Journey.on`). Nothing here moves by itself: whatever changes its place is taken, carried and laid down by hands. Only the horse walks on its own feet.

| File | What |
|---|---|
| `travel.gd` | where poles, pot and wedge belong, the way to the next place, horse, every deed, and `SEAT`: the driver alone in the middle of the bench, the others on the side of the cart. `Travel.moving`, signal `arrived(place)` |
| `gear.gd` | a held thing that knows its places: `where` is "cart", "stand", "wheel", "peg", or "" when it lies anywhere |
| `fold_tripod.gd`, `pieces.gd` | the camp's own tripod taken apart into its poles, and how it folds |
| `wedge.gd` | the wedge under the wheel |
| `harness.gd` | shafts, leather loops, chains and reins, on the bent shape of the horse |
| `train.gd` | both carts: the second horse, the pole, the food cart's roof, wedges and rope, and every deed with them. One number told by the host moves it all |
| `traces.gd` | the bar behind a horse of a pair and its two ropes; one for each horse |
| `couple.gd` | the rope between two horses, with the end of the pole hanging in its middle |
| `cords.gd` | how a rope hangs, lies on something and is drawn |
| `way.gd` | the line the cart drives, in metres |

The pot is the camp's own pot, see `../tripod/hung.gd`: it hangs on the chain, under the cart's back board, or stands on the ground.

**The hands** are in `input/jobs/a_travel_*.gd`, `travel_seat.gd`, `lift_pot.gd` and `push_pot.gd`:

1. the pot off its hook and under the back board, 2. the poles closed and onto the two hooks at the side, 3. the wedge onto its peg, in any order, by anybody
4. the horse comes with the first thing that is on the cart
5. the shafts lifted, which does up loop and chain, 6. the coiled reins taken off the collar and thrown to the bench, 7. up onto the seat, a flick of the reins

**Horses always stand centered before the cart**, whether one, two or three. `Train.side(n, of)` says how far beside the middle each one stands, and `Travel._harness_at` is the only place that uses it:

- One: in the middle, between the two shafts.
- Two: one left and one right of a single pole in the middle. The pole is the two shafts pushed together (`OpenCart.join`).
- Three: the middle one between the shafts, one outside on each side. Only the rule is there, no third horse yet.

With the food cart two horses come, and step 5 and 6 become: push the shafts together into the pole (then both horses step back beside it), draw the bar of each horse under the bench onto its hook, throw the outer rein of each horse to the bench, take the rope from one horse to the other and lift the end of the pole into it. The left rein goes to the left horse, the right rein to the right one. Real pairs also have two inner reins that cross; they are left out, because nothing in this game may make a cross.

The driver turns with the shafts (`Travel._bend`), so the horses are right before them in every bend. The first cart waits for the food cart at `Train.WAITS`, before the bend out of the camp: further on it would stand crooked behind its horses.

At the new place wedge, poles and pot go the other way. An outline shows where a thing belongs once somebody holds it.

**Two traps in a hand job that lets go:** set `f._bare = true`, or `flat_hands.gd` ends the job because the hand is empty; and start the way back from `h.shown`, not from `h.aim`, or the hand turns over on the spot.

**Height:** with its cloth roof the cart has 5 cm to spare under the village's bridge.

Checks: `tests/travel.tscn -- check journey` (the whole trip, played through the hands; `check journey roof` with the cloth roof), `-- touch journey` (do horse, shafts, chains and reins touch, and does nothing go through anything), `-- film under journey roof` (space under the bridge), `tests/travel_two.sh` (three players, alone on the machine). Films need a screen and `--write-movie`: `-- film pack journey`, also `ride`, `unpack`, `outside`, `close`, `bridge`.

With both carts: `tests/train.tscn -- film whole journey` (alone, by hand, camp to meadow), `-- film horses journey` (only the harness), `-- film undo journey` (and back again), `-- film far journey` (measures the whole drive, also whether the pair stays centered), `-- touch journey`, `tests/travel_train.sh` (three players, alone on the machine).
