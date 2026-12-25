# Whole animals

Sheep, goat, calf, two chickens and two ducks lie raw on a straw cart (`cart.gd`, place `animal_cart`). One carries one to the spit, where it turns with
the bar and roasts from the skin inwards, or to the bench with the cleaver (`bench.gd`, place `animal_bench`). As many hang side by side as the bar has room
for, up to four birds. Raw or roasted, the cleaver takes them apart, and every part is a food like any other then. After 25 seconds another one lies on the cart.

| File | What |
|---|---|
| `part.gd` | which animals there are, what their meat is called and tastes like, the cards and foods made from the `.json` files |
| `animals.gd` | who lies and hangs where, the roasting, what friends hear |
| `animal.gd` | what the parts hang on; a raw untouched one is drawn in one go |
| `limb.gd`, `crust.gd`, `limb.gdshader` | one part, and what the fire did to every place of its skin |

**A new animal**: a body in `tools/art/animal_shapes.py`, a line in `SPECIES` (part.gd), a place in `SLOTS` (cart.gd). Then
`python3 tools/art/animals.py SCANS game/animals NAME`, about ten seconds; `... SCANS x look OUT NAME` gives quick pictures from seven sides. Look at both its ends and
from above before you show it. It must be an animal from every side: legs folded under it, no head, no joint square to the backbone, no two pale dots side by side.

- Numbers: 39300 and ten for each place on the cart, 39390 the cleaver in the bench. Later ones get theirs from the host.
- The spit belongs to `spit/`, the roll of shawarma moves to the lower board of the bench while an animal hangs (`Shawarma.put_away`).
- While somebody carries an animal, the bar is easier to point at (`_bar`), only on their own device.
- "hen", not "chicken": a card with that name is the drumstick of the frying pan. Its meat is `chicken_breast` and so on.
- `straw.png` is made from the scan reed_thatch (Poly Haven, CC0) by `tools/art/animals_cart.py`.
- Tests: `tests/animals.tscn`, `tests/spit_two.sh` (three players, needs the port for itself), pictures and films with `tests/spit_try.tscn`.
