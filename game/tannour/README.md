# The tannour

A clay jar, open at the top, embers at its bottom. Flat dough is stretched over a round cushion and slapped against the hot wall inside. It sticks, blisters, blows up
and is peeled off with the hook or the bare hand. Left too long it lets go and falls into the embers.

| File | What |
|---|---|
| `part.gd` | the cards of the cushion and the hook |
| `tannour.gd` | the jar: heat, what sticks where, baking, falling, what friends hear |
| `cushion.gd`, `hook.gd` | the two tools. Each knows, carries and saves its own bread |
| `clay.gdshader` | the clay, lit by the embers from inside |
| `../dough/flatbread.gd` | the bread itself: one kind for iron, pan, oven and tannour. `cling` gives it the shape of the cushion and of the wall |

| Motion (`input/jobs/`) | What it does |
|---|---|
| `tannour_take.gd` | the cushion on a dough: press and go round, it gets wide and thin and comes up with the cushion. Of a big lump it takes one bread's worth |
| `tannour_slap.gd` | press over the jar: the cushion waits before the clay. Sideways goes round the wall, a quick push slaps it on. The faster, the longer it holds |
| `bake_on_wall.gd` | a dough up to 430 g, or a raw sheet, in the bare hand: a click slaps it on where one looks (`by_hand` in tannour.gd). The cushion makes it wider and thinner |
| `tannour_peel.gd` | empty hand or hook: press and pull. Fishes out a fallen one too |
| `tannour_pile.gd` | the hook with up to four breads over a table: they slide off on a pile |

A click does each of them by itself, at least as well as an ordinary try by hand.

- **Time**: done after 15 to 18 seconds, golden with brown blisters at 24 to 32, burnt at about 54. Slapped on with a will it lets go after 62 seconds, hardly touched
  after 6 (`HOLDS`). How brown: `GOLDEN` and `heat_at()`.
- **Every device bakes for itself**, the host's crust counts and is told every `TELL` seconds. What falls is the host's word alone.
- **Heat**: real split wood on the shared fire (`Fire.light`), thrown in from above; it never goes out completely. `heat_at(place, facing)` tells anything how hot it is there, like the oven's.
- **Places on the wall** are an angle (0 is the side away from the cook) and a height. `on_wall()` makes a place of it, `pointed()` finds the one somebody looks at,
  also past the near rim. No bread may lie over another (`APART`).
- **Numbers**: 39855 cushion, 39856 hook.
- The model: `python3 tools/art/tannour.py game/tannour`. `FLOOR`, `TOP`, `IN`, `PEGS` in `tannour.gd` come from there. The hook has one bend and no crossbar: nothing may
  look like a cross.
- Tests: `tests/tannour.tscn`, `tests/tannour_two.sh`, `tests/by_hand_two.sh` (three players, needs the port for itself), pictures and films with `tests/tannour_try.tscn`.
