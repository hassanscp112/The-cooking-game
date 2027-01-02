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

## The way of a burger
Hassan, 2027-01-01: "I don't know how to get the patty out of its place after I finish. So improve and polish the burger making flow". Every step is one click, and the word
under the dot says what it does. All of it lies round the plate, in reach of one place to stand:
1. Buns (crate, `bun_bottom`), cut cheese (board, `cheese_slices`, filled from the block in the pantry) and a bowl of salted mince (`mince_bowl`). They come with the burger gift and
   move along when somebody moves the stoves. `stays = true`: these crates stay where they are when the pantry is put in order.
2. "Take a handful", "Lay on the iron", "Press flat" (holding once is enough).
3. The turner: "Patty, raw below" and "Patty, pale below" while there is nothing to do, "Flip, brown below", then "Take off, done". It stays brown for a quarter of a minute
   (`STAYS_BROWN` in `pan/skillet.gd`), then the word warns with "getting dark". A bare hand takes it off as well. Cheese on it comes along.
4. "Lay in bun": with something in the hand over a closed bun the left hand lifts the lid, and it comes down by itself (`Layer.open`). With the lid off or for a second burger on top: "Lay on".
5. A pile with its lid on is a "Burger" (or "Sandwich"), is taken whole, and lies on a plate as one dish: `Burgers.meant()`, `Dish._whole()`, and `travelers/ware.gd` for eating it bite by bite.

Picking up a pile never throws anything down (`Tower.calm`), shaking it does.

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
See the list in `../README.md`. `tests/burger_flow.tscn` plays the steps above, `tests/burger_journey.tscn` on a cart that has nothing but this gift, `tests/burger_flow_two.sh` with three cooks. Playing by itself and taking pictures: `tests/burger_play.tscn`, its words stand at the top of `burger_play.gd`.
