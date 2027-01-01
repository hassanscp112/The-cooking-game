# Smash burgers, and food piled on food

A ball of minced meat out of the kebab's basin, pressed flat on hot iron, cheese that melts over it, and then anything on anything, as high as one likes.

| File | What |
|---|---|
| `part.gd` | cards, foods, crates, what travelers wish for and pay, the plate as a gift |
| `griddle.gd` | the burgers' own fire on the cart: a drum of coals as under the pan (`PanCoals`), the plate stands on it, the smashing iron on its ledge |
| `burgers.gd` | the plate and the smashing iron, balls of meat, buns in their crate, what a pile is to whoever eats it |
| `patty.gd`, `patty.gdshader` | one piece of meat: high as a ball or flat with a torn edge (`rag`) and a thin crisp one (`lace`), always the same amount of meat |
| `melt.gd` | a slice of cheese once it is warm: lies down on whatever is under it and hangs over the edge |
| `tower.gd`, `towers.gd` | piles: the sums, and who put what where. Any food lies on any other that is flat enough |
| `bite.gd` | a bite out of a whole pile, through every layer |
| `../input/jobs/burger_*.gd` | the hands: another handful, smash, put on the pile, take from it |
| `../tools/art/burger.py` | makes the models and the pictures |

## What others may use
- **Fry on the plate**: it is a pan like any other for `Frying` (`fries = true` on its card). What browns by itself asks `Frying.iron_at(place)`, 0 to 1.
- **Cheese that melts**: any slice of a food named in `MELTS` in `burgers.gd`, once it lies on hot meat or on other melted cheese. It goes soft by the warmth of what is under it.
- **A thing for a pan or a pile** says how big it is with `in_pan_box()`, and how it looks when it is cooked with `look(done, brown)`.
- **Bite something with an inside**: `Bite` in `bite.gd`, `inside` on the card says how high the crumb is.
- **Move it**: `Burgers.stand_at(transform)`, zero on the counter under the middle of the plate, -z towards the cook. Fire, light, plate, smashing iron and what fries on the plate come along; call it on every device, as often as you like. Its first place is `Griddle.PLACE`. It takes x -0.37 to 0.23 and z -0.25 to 0.23 round that, its top is 0.13 high. Its coals always glow, like those of pot and pan.
- **Another fire of this kind**: extend `PanCoals` as `griddle.gd` does. A pan that is moved with its fire: tell `Frying.carried(pan)`, or its food slides.

## Playing together
Whoever holds a thing moves it. Everybody is told who put what where, how flat the meat is and what fell off; how a pile sways and how cheese runs, every device works out alone. A friend who comes late gets the piles, the meat and how soft each slice is.

## Numbers to turn
How easily a pile falls: `towers.gd` and `tower.gd` at the top. How far cheese runs: `melt.gd`. How hard meat gives way: `input/jobs/burger_smash.gd`. How much a hand takes: `BALL`, `MORE`, `BIG` in `burgers.gd`.

What raw and cooked mince looks like, for burgers and kebab alike: `../kebab/mince.gdshaderinc`. The lamp over the counter is orange: red meat turns to jam under it and yellow cheese to plastic, so both are painted duller than they should look. After a change look at the ball, the flat meat, the basin, the heaps on the block and the skewers, raw and grilled.

The smashing iron waits over a ball, but not over meat that has just been pressed or is flat already: there it stays low at the right, so that one sees the meat. Pressing again brings it back.

Nothing that is pushed goes over the plate's rim (`keeps = true` on its card, `Tumble._stop()`); the frying pan does the same while a turner is in it. Only who
tosses or tips a pan throws something out of it. The turner waits before a patty, not over it, so that one sees the meat; a short click flips, holding still
lifts, moving pushes.

## Tests
See the list in `../README.md`. Playing by itself and taking pictures: `tests/burger_play.tscn`, its words stand at the top of `burger_play.gd`.
