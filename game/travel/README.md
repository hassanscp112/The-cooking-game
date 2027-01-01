# Travelling with the carts

Only on a journey (`Journey.on`). The rule (Hassan, 2026-12-30): *easy for the player, but it still feels real*. So every step is one short hold of one button, and in that hold the hands really do the work: they lift, carry, hook in, pull. Nothing flies or moves by itself. Only the horses walk on their own feet, and only while somebody holds a key.

## How it goes

0. **The sign** under the driver's bench says CAMP or ROAD (hold). On CAMP nothing of the packing shows or begins, on ROAD nothing of the setting up. A journey begins on CAMP.
1. **Pack** (hold): pot and poles go onto the cart. With the kitchen cart also: **roof down** (hold).
2. **Harness** (hold): one horse between two shafts, or two beside one pole. They come by themselves with the first thing that is packed.
3. Sit on the bench. **W A S D** drive, **Shift** gallops, **S** brakes and backs up, jump gets off. Over all the land there is, not only along the lane.
4. With the kitchen cart: drive a few metres out, get off, **bring the kitchen cart** (hold). It is pulled by its rope, then it hangs on the hook.
5. Anywhere there is room: turn the sign to CAMP, and **set up the tripod** (hold). Cooking there isn't built.
6. **Home again**: near its place an outline shows. Hold, and you let the horses out and roll it in between its shafts. The kitchen cart goes first.

Let go of the button and it stays where it is. Anybody can go on from there. While a job takes you to a place where a friend stands idle, the friend makes room (`core/stride.gd`, `led`).

## Files

| File | What |
|---|---|
| `travel.gd` | the first cart, the horse, who sits where (`SEAT`), the keys, and every deed with them. `Travel.moving`, signal `arrived(place)` |
| `coachman.gd` | what the keys do to the horses: draws their line, goes round trees, houses and people who stand there, stops before what it can't go round |
| `way.gd` | that line, in metres. Everything that rolls asks here where it is |
| `sign.gd` | the sign that begins and ends packing and setting up. What it says is `Travel.packing` |
| `train.gd` | the kitchen cart and the second horse on the road, and every deed with them |
| `rolled_cart.gd`, `roll_home.gd`, `roll_kitchen.gd`, `roll.gd` | a cart rolled by hand, its two kinds, and the search for its way |
| `tripod_job.gd`, `road_job.gd` | what the hand jobs `input/jobs/a_travel_*.gd` have in common |
| `gear.gd`, `fold_tripod.gd`, `pieces.gd` | things that know their places on the cart; the camp's own tripod taken apart |
| `harness.gd`, `traces.gd`, `couple.gd`, `cords.gd` | shafts, chains and reins; the bar behind each of two horses; the rope between them; how ropes are drawn |
| `dust.gd`, `planks.gd` | dust under hooves and wheels; plain wooden pieces |

## What to know before changing it

- **Nobody packs by accident** (Hassan, 2027-01-01). Every camp move asks the sign (`RoadJob.allowed()`), and whatever lies loose inside an outline is taken before the outline counts (`EasyJob._a_thing()`), unless the move names it in `its_own()`. The cauldron's hook is right under the cutting board: its outline used to take the board's click.
- **Horses always stand centered** (Hassan): `Train.side(n, of)` is the one rule. One between the shafts; two left and right of one pole in the middle; for three only the rule is there. On a slope the cart leans and the horses do not: `_leans` (where the hinge of the shafts really is) and `_fits` (how far from the track they go, so that the collars stay at the ends of the shafts) in travel.gd; `Couple.low()` finds how deep the rope between the two hangs without getting longer. Measured by `drive -- touch` (one horse) and `KITCHEN=1 both -- touch` (two).
- **No crosses:** real pairs have two inner reins that cross, they are left out. Each hand has the rope of its own side, or two rope halves make an X.
- **A refused deed sends the whole state again**, so `pack()` has to say everything, also half done things and horses that wait. Test with a friend who comes late.
- **Never work out where you look from where you look now** (`f.cook.head`): it builds up. Jobs say `eyes()` from places in the world.
- **Order in every picture:** Travel before the cooks (-10), harness and ropes after them (100 to 102), or the rope lags behind the fists.
- **`assets/travel/eaves.json`** says where roofs and signs of the village hang so low that the carts would touch them. Bake it again whenever the village moves: `tests/eaves.tscn -- bake journey`, then `-- check_ journey`.
- **People:** whoever stands beside the road is driven round, whoever walks waits at the edge (`_lets_by`, `_steps_off`), and the horses stop for everybody who is or soon will be before them (`_someone_ahead`), but for six seconds at most.
- **Travelers at the camp:** there are always some who wait. While somebody holds the button nobody new sets off (`Journey.warm()`). Once the tripod is folded (`breaks_up()`) whoever waits goes on along the road, whoever has food finishes it and pays (`Guests.goes_on()`), and the counter goes only when nobody needs it (`who_is_left()`). One click takes only the pot down: then they stay.
- **Room under the village's roofed bridge**, both carts: 1.5 m over their roofs, 10 cm at the sides for whoever drives right along its wall (village of 2026-12-31). `tests/under_bridge.tscn` measures it on the real shapes.

## Checks

All of them without a screen; films need one, and `--write-movie`. `KITCHEN=1` before a call begins with the finished kitchen cart.

| Call | What |
|---|---|
| `tests/camp.tscn -- trip`, `changes_mind`, `back_all` (each with `journey`) | one cart: out and home by hand, stop half way, home from many places |
| `KITCHEN=1 tests/camp.tscn -- alone`; `KITCHEN=1 tests/both.tscn -- whole`, `pairs`, `back2`, `stays_here` | both carts; the kitchen may also stay at home |
| `KITCHEN=1 tests/both.tscn -- folk` with `START=50 FROM=7 TO=20` | past everybody in the village at every hour. `tests/drive.tscn` is the same with one cart |
| `KITCHEN=1 tests/both.tscn -- far`, `touch` | the whole village by keys, measured on the real shapes. Slow, `PART=2` only until that part, `SKIP=2` or `3` begins there |
| `KITCHEN=1 tests/under_bridge.tscn -- rooms` | the room under the roofed bridge, both ways, in the middle and along each wall. `ASIDE=0`, `1.4` or `-1.4`: only that one, 45 s each |
| `tests/drive.tscn -- tour` | one cart, the whole village by keys. Not with `FAST=1`: at a gallop the test's driver overshoots its points and runs out of time, in the old village too |
| `tests/folk_leave.tscn -- leaves`, `again`, `arrives`, `stays_` | the same with travelers there: all other checks have none, and that hid that one could never leave. `KITCHEN=1` for both carts |
| `tests/by_accident.tscn -- cooking`, `half`, `arrives`, `first` | looks over the whole screen from everywhere one cooks: on CAMP no camp move may come up, on ROAD every loose thing can still be taken |
| `tests/sign_two.sh` | one cooks, one turns the sign and packs, one comes late |
| `tests/ride_folk.sh` | three players and real travelers |
| `tests/ride_two.sh`, `tests/travel_train.sh` (`out` or `home`) | three players, one late; one cart, both carts. Alone on the machine |

Not there yet: cooking at a new place, saving on the road, a third horse. Never tried: a phone, VR, a real graphics card.
