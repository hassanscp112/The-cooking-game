# The roast on a cord

Beside the camp fire a springy pole leans out of a heap of stones. From its tip hangs a cord with an iron hook. Any leg, shoulder or side of ribs hangs there,
and any bird, raw or half done. It spins, the cord winds up, holds, and turns it back. The fire browns only the side it sees. The fat drips into the pan below.

| File | What |
|---|---|
| `part.gd` | the cards of the hook and the pan |
| `roast.gd` | what hangs how, the cord, the pole, the roasting, the pan, brushing and pouring, what friends hear |
| `hook.gd` | what the meat hangs on |
| `pole.gdshader`, `cord.gdshader` | the pole bows, the two strands wind round each other |
| `../animals/limb.gd`, `crust.gd` | the meat, and what the fire, the brush and the knife did to every place of it |
| `../animals/care.gd` | cut off pieces share a crust and leap; done here if nobody has bought the whole animals |
| `../seafood/dips.gd`, `sauce_tool.gd` | the herb brush: the same tool as for the masgouf, a second one lies on the flat stone |

| Motion (`input/jobs/`) | What it does |
|---|---|
| `roast_spin.gd` | an empty hand on the meat turns it; let go in the middle of the movement and it spins on. A short click takes it off |
| `roast_move.gd` | an empty hand on the pole swings it closer to the flames or away from them. The pan comes along |
| `roast_baste.gd` | the brush: a click dips it in the pan or in any other vessel, keep pressing and stroke the meat |
| `carve_roast.gd` | a knife: press and pull down, or only click. One long slice falls into the pan, or onto the plate somebody holds over it |

- **The next leg** waits raw on the peg of the pole, 25 seconds after the last one was taken. `MOST` legs are about at one time. On a journey there is another one only when somebody has bought it (`stock/README.md`).
- **Time**: where the pole stands at first a leg that spins is brown after two and a half minutes. Right beside the flames after one and a half, and its middle is
  rarer then. Furthest away it only keeps warm. All of it is in `SPEED`, `INWARDS`, `SWING`, `START` and `HOT` (it hangs beside the stones, which give back heat).
- **Where it hangs**: beside the fire, never before it. Between the cook and the flames one saw a black shape. Beside it the fire lights the side one looks at (`GLOW`), and
  every step of the browning is to be seen. Whoever stands still and looks at it bends down a little (`peeks`). The place is `roast` and `roast_pole` in `core/places.gd`.
- **The pan** is wide enough for the slices of a whole leg. The fat is one calm pool in its middle; slices lie down flat, most of them with the cut side up.
- **Slices**: `carve_roast.gd` tries a few ways to lean the blade and three depths, and takes the longest slice that stays 13 mm away from the bone. What the knife
  uncovers browns with the next spin (`Limb.sear`, `cuts[]` in `animals/crust.gdshaderinc`).
- **Brushed on**: fat and thin things make the skin wet, and wet skin browns slowly. Honey and thick sauces stay (`RoastCrust.coat`, `hue`, `sweet`); sweet ones brown sooner.
- **Numbers**: 39280 hook, 39281 pan, 39282 first leg, 39283 brush.
- The model: `python3 tools/art/roast.py game/roast`. The numbers `FOOT`, `LINE`, `STONE`, `PEG` in `roast.gd` come from there. The peg stands off to one side only and
  slants up, and no string lies across another: nothing may look like a cross.
- Tests: `tests/roast.tscn`, `tests/roast_two.sh` (three players, needs the port for itself), pictures and films with `tests/roast_try.tscn`.
- The first leg with a model of its own is in `archive/roast-first-leg`.
