# Kebab, the Iraqi way

Lamb and tail fat chopped on the butcher's block, kneaded with onion and salt in the wide bowl, squeezed on to a wide flat iron by hand, grilled on the manqal while a palm fan wakes the coals, pulled off into bread with onion and sumac. Lamb in pieces with white fat between them and tomatoes go on the same irons.

| File | What |
|---|---|
| `part.gd` | cards, foods, the two crates behind the block |
| `manqal.gd` | the manqal on its legs: a trough with sixteen places, what stands on it, and everything about kebab one cook tells the others |
| `board.gd` | the board at its end for bread and sumac, a table like any other |
| `coals.gd` | the glow: patches of coal, ash and flames; wind, sparks, fat that hisses. `Coals.new()` is a bed of 16 by 4 patches, `Coals.new(2, 0.745)` one that is twice as long. `holes.gdshader` lets them shine through the trough's holes |
| `many.gd` | irons that lie side by side, drawn in one go |
| `brand.gd` | the burning stick out of the camp fire that lights them |
| `butcher.gd` | the block: chopping, wringing onions, kneading |
| `mix.gd`, `mound.gd` | what is in a heap of meat and how well it is mixed; how the heap gives way under a knife or a hand |
| `mince.gd`, `basin.gd` | such a heap under the knife or in two hands; the wide bowl |
| `skewer.gd`, `meat.gd` | the iron, and the soft meat round it as a row of rings: squeezing moves meat along, none is ever lost |
| `irons.gd` | pieces of food on an iron, browned on each of six sides |
| `kebab.gd`, `wraps.gd` | the meat without its iron; whatever lies in a bread, and how the bread closes |
| `stowed.gd`, `dusting.gd` | things that go wherever another one goes; sumac and pepper that stay to be seen |
| `../input/jobs/kebab_*.gd`, `block_chop.gd` | the hands, one file for each motion |
| `../tools/art/manqal.py`, `kebab.py`, `kebab_food.py`, `kebab_block.py`, `clay_lamp.py`, `../tools/sound/kebab.py` | make the models, the pictures and the cuts of the sounds |

## What others may use
- **The heat of the coals**: `Manqal.heat_at(place)`, `heat_under(vessel)`, `drip(place, grams)` for fat that falls into them, `add_coal()`.
- **A handful of the kneaded meat**: any part with `take_ball(basin, place)` is asked first when somebody clicks into the bowl without an iron in the hand. The burgers do that.
- **Pieces on an iron**: any food goes on (`irons.gd` works out how it sits).
- **Things in a bread**: `wraps.shut_to(bread, how far, seconds)` closes it, `wraps.nearest(thing, place)` is the food in it that is meant. An entry in `bread.filling` with `dish = [what, how]` says what the bread is called with it. Only `kebab_fold.gd` closes a bread by hand. Rolled up for good is the fifth number, `shut_to(bread, 1, seconds, Vector2.ZERO, 1)`, 0 to 1 is the way there: lower end in, near side over, one turn. Call `gather(bread, true)` before it, or the food lies too wide. The shape itself is `roll_up()` in `dough/flatbread.gd` and the same sums once more in its shader: change both. What lies in it has to turn along: `food_at()`, `lies_at(z)`.
- **Salt, spices, sumac on any food**: `strewn()`; how it tastes is kept by `cooking/morsels.gd`, how it looks by `dusting.gd`.
- **Eating**: `eaten_to(share)` bites the kebab off from its front; iron and board stay.

## Where it stands, and moving it
`Places.at("manqal")` says where, on the ground between the counter and the fire. Its own -Z is the cooks' side, +X their left and the hot end. `Manqal.stand_at(transform)` puts all of it somewhere else, every frame if you like, on every machine: trough, coals, irons, lamp, board, the fan on its hook, the round blocks nobody walks through, and the `home` of everything that belongs there. `Manqal.on_it()` lists the loose things on its board and its shelf; whoever moves the manqal takes those along. Hands may work at it from every side, `work_at()` of each motion starts where you began, so nobody has to lean over all of it.

## Rules it keeps
- Nothing here punishes: coals never go out by themselves, they only get gentler. On a journey a bed burns down in about a day to its embers, and the basket of charcoal gets empty (`stock/README.md`). Raw, burnt or fallen meat is the cook's own doing, and everybody sees why.
- Lamb and beef only. Raw meat is dark red with clear white fat, never pale pink. An iron lies straight across the trough, never over another one, and the seams of fat never cross.

## Playing together
Only what a hand does is sent: a squeeze, a chop, a stroke of the fan. The same steps give the same meat on every device. The host says now and then how the coals really are, how done the meat is and when something falls. A friend who comes late gets all of it (`pack()`).

## Numbers to turn
How fast it browns: `cooking/browning.gd`, and how hot a patch is: the top of `coals.gd`. How soft the meat is: `meat.gd` at the top. How far a finger or a mouse moves the hand: `MOUSE` and `FINGER` in `kebab_squash.gd`, `kebab_lay.gd`, `kebab_turn.gd`. How far a held bread is closed: `HELD` in `wraps.gd`; how thick a roll may be and how far the meat looks out of it: `CORE` and `OUT` there. `tests/kebab_hands.tscn -- check` measures the hands that roll and those at the manqal.

## Tests
See the list in `../README.md`. Playing by itself and taking pictures: `tests/play.tscn`, its words stand at the top of `play.gd` (`coals`, `kebab`, `grill`, `basin`, `mince`, `spear`, `part`, and `pgo`, `pto`, `pnew` for places at a station are the ones for this).
