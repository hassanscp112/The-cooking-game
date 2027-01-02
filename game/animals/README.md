# Whole animals

Sheep, goat, calf, two chickens, a duck and a turkey lie raw on a straw cart (`cart.gd`, place `animal_cart`). One carries one to the spit, where it turns with
the bar and roasts from the skin inwards, or to the bench with the cleaver (`bench.gd`, place `animal_bench`). As many hang side by side as the bar has room
for, up to four birds. Raw or roasted, the cleaver takes them apart, and every part is a food like any other then. After 25 seconds another one lies on the cart; on a journey only when somebody has bought one (`stock/README.md`).

| File | What |
|---|---|
| `part.gd` | which animals there are, what their meat is called and tastes like, the cards and foods made from the `.json` files |
| `animals.gd` | who lies and hangs where, the roasting, what friends hear |
| `animal.gd` | what the parts hang on; a raw untouched one is drawn in one go |
| `limb.gd`, `crust.gd`, `limb.gdshader` | one part, and what the fire did to every place of its skin |

**A new animal**: a body in `tools/art/animal_shapes.py`, a line in `SPECIES` (part.gd), a place in `SLOTS` (cart.gd). Then
`python3 tools/art/animals.py SCANS game/animals NAME`, about ten seconds; `... SCANS x look OUT NAME` gives quick pictures from seven sides. Look at both its ends and
from above before you show it. It must be an animal from every side: legs folded under it, no head, no joint square to the backbone, no two pale dots side by side.

**A fish** has `fish = true` in `SPECIES` and never lies on the cart: `mangar` comes out of the pond (`fishing/giant.gd`), without its head. It is one straight body in four
parts, drawn in one skin (`_whole` in its files) until the cleaver has been at it. Both arms go under it (`grips` in part.gd), on the bench and on the ground it lies on its side
(`flat`, `lay`), it stays where somebody left it and never vanishes. Its cuts show one round bone and nothing in pairs: looked at from the front, two fins beside a cut are eyes.

- **Shapes that were wrong**: a long low body with a tail behind it was a crocodile from the side. So: deep and short, the legs folded in under it, the neck cut flat.
- **Every single part must look decent and like meat by itself**, raw and roasted, on the board and in the hand, also from the front:
  `beast_play.tscn` with `slab lamb_shoulder; on 6960; click` and `roasted 6960 0.46`. Raw is dark red with streaks of fat, never one pale round thing. What went wrong:
  a shoulder like a round pale club (now `BLADE`, a flat broad blade, and `flat()`, the straight cut above it), a round red disc with a ring at the end of a pale neck
  (birds have `FLAP`, skin folded under), a short stump of a tail between two halves (`TAIL_IN = False` hangs a long thin one to one side), pale fields beside a tail
  (`RUMP` runs the backbone down to it in one line), pale knobs on a shank like toes (`sawn` cuts the bone off flat). `flesh()` says where a part was cut and is red.
- The parts of a raw one are drawn over a core (`one_piece()` in animal.gd): without it one looked in through the gaps between them.
- `crust.gd`: what looks along the bar never turns to the embers, but gets `ENDS` of their heat, or tail and neck stay raw. `THICK` in animals.gd: no part takes longer
  than one this thick.
- The fire (`Turner.fire`, the iron in the embers) reaches an animal through `Spit.rises()`. Golden and done, turned all the time: a sheep after 6 minutes over a gentle
  fire (`PATIENT` in animals.gd helps the large ones there), 3.5 over a good one, 2.5 over a fierce one; birds after 3, 1.5 and a little over 1 minute, and black after 3 over
  a good one. Gentle never got anything black in 4 minutes. All of this was measured with `embers 0; roast 60 1.2` in `tests/spit_try.tscn`.
- An animal that is dropped ignores its own legs (`_hang` in animals.gd), or the two throw each other about.
- Numbers: 39300 and ten for each place on the cart, 39390 the cleaver in the bench. Later ones get theirs from the host.
- The spit belongs to `spit/`, the roll of shawarma moves to the lower board of the bench while an animal hangs (`Shawarma.put_away`).
- While somebody carries an animal, the bar is easier to point at (`_bar`), only on their own device.
- "hen", not "chicken": a card with that name is the drumstick of the frying pan. Its meat is `chicken_breast` and so on.
- What the village's butcher sells for a day (`CUTS` in part.gd, `cut_hen` and so on) are the same parts under names of their own. A bird is all of it in one piece there: `whole_hen.gd` puts its
  parts together, `_around()` tells the paint how thick it is, so that a cut face shows meat and only a thin skin.
- `straw.png` is made from the scan reed_thatch (Poly Haven, CC0) by `tools/art/animals_cart.py`.
- Tests: `tests/animals.tscn`, `tests/spit_two.sh` (three players, needs the port for itself), pictures and films with `tests/spit_try.tscn`.

## In the pot and in the oven

- `in_pot.gd` says which animal fits which pot: chicken, duck and turkey in the hanging pot, chicken in the pots of the counter, sheep, goat and calf only in the big one. Let go over the
  opening, it sinks in (`put_down`). It counts as one piece of soup (`swims_as()`, asked by `liquid/bits.gd`), each part cooks and gives its juice by itself, and the soup rises.
  In a dry pot it lies on the bottom and burns there; water poured on lifts it. Overdone and stirred, parts come off and stay in the soup.
- Boiled is `soft()`, roasted is the crust: a boiled one can be browned afterwards.
- **From above, only what is out of the water is seen.** A bird floats breast up with its shanks down (two shanks alone looked like fingers), a sheep high and level (only its back
  looked like a fish). A boiled bird is yellow (`BROTHY` in limb.gd), never the colour of skin.
- In the oven: `oven/roaster.gd`.
- Tests: `tests/whole.tscn`, `tests/whole_two.sh` (three players, alone), pictures with `tests/whole_try.tscn`.
