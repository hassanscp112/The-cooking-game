# The oven

A clay dome on its own cart, beside the flour table. Hassan approved the plan on 2026-12-25; what is written here is how it works now.

## What a player does

| in the hand | points at | press |
| --- | --- | --- |
| an armful of split wood | the mouth | the pieces fly in through it, one after the other, up to four |
| the rake (it lies at the camp fire) | the mouth | hold and pull: embers come along and fall through the slot into the ash hole. A click does one pull |
| bread, dough or a pizza in the bare hand | the mouth, or the front around it | it goes in and lies just behind the mouth: `input/jobs/bake_by_hand.gd`. The peel brings it further |
| the peel | bread, pizza | slides under it, in and out, turns it: `input/jobs/oven_peel.gd` |
| the door | the mouth | it stands in the mouth. Anywhere else on the oven: it leans on the cart again |
| nothing | the door in the mouth | takes it |
| both hands full | the door in the mouth | a nudge, and it tips out and leans on the cart |
| a pot, pan or bowl | the mouth | it goes in and stands on the floor, its handle towards the mouth |
| nothing | a pot in there | takes it out again; the second hand joins outside |
| water that is poured | the floor in there | a cloud of steam, and the oven is damp for a while |

Nobody burns himself, and nothing is lost: the door comes back by itself when it lies about, and the fire never goes out.

## The heat

There is no meter. The soot in the dome burns off as it gets hot, the embers in the ash hole glow, and the door shuts the light in.

- `burns`: the flames, from the shared wood fire (`fire/hearth.gd`, one rule for all fires). They sink within seconds of the wood.
- `hot`: what the clay has stored, 0 to 1. `HEATS` a second up, `COOLS` down, `KEEPS` behind the door. After the flames sink it bakes for about three minutes.
- `heat_at(place, facing)`: the floor from below, the dome from above, the fire from its side. Everything that browns asks `Heat.at`.
- Behind the door the fire gets hardly any air (`CHOKED`): the flames sink, the wood waits, the heat stays, and it is alike on every side (`_even()`, `CLOSED`).
- Bread needs no door. With three logs burning, `hot` stays at about 0.8, and there bread is golden when it is done and burnt after twice that time, open or shut
  (`COLOURS` in `dough/crusting.gd`): a bun 30 s, a loaf 50 s. Open, the side near the flames gets darker; shut, it is even and quicker.
  Under about 0.6 open, or 0.45 shut, it stays pale: more wood. At 1.0 it is dark when it is done. `dough/tests/loaves.tscn` and `tests/oven.tscn` hold these.
- `steam()`: what bread gives off, what boils in there, and poured water. The door keeps it. `dough/loaves.gd` asks for it: a skin that stays soft for longer.

## For other parts

- `from_above(place)`: 0 to 1, how much an oven bakes from above there. A pan asks for it (`pan/frying.gd`, `Skillet.above`), so what lies in it gets done without turning.
- `heat_under(vessel)`: pots boil and dry pots brown, like on any other fire.
- `inside(place)`, `free_spot(place, r)` (null when it is full), `lying()`: bread and pizza on its floor.
- `lay(bread, to)`: puts one down on its floor, for everybody. A friend who comes later is told what lies there (`pack`, `unpack`).
- `Hearth.housed`: a fire inside something. It gives no heat through the walls; `means` says where one has to point to mean it, `mouth` where wood flies in.
  `lick` moves and widens a small fire's flames so that they show below an arch.
- `peeks(cook, hit, already)`: whoever stands still and looks into the mouth bends down (`LOOK`), see `_look_in()` in `input/flat_hands.gd`. Standing upright one saw only
  the floor and no fire. Any part with something to look into may have it.
- The rake works for every part that has `rakes(place)`, `can_pull()`, `way(s)`, `ride(at, across, much)` and `pull(much)`, see `input/jobs/ember_rake.gd`.
- The door's number is 39851, the peel's 39850 (`game/README.md`, Numbers).

- The lamp of the fire hangs inside the dome (`_light`), and what bakes is lit by `oven_light()` in `pizza/pizza.gdshaderinc`. With the lamp before the mouth, bread in there was black.
- The host tells the heat, the ash and where the door is every three seconds (`_so_it_is`), so nobody stays wrong who missed something.

## Meat on its floor

`roaster.gd`: whole birds, legs, shoulders, ribs, slabs. By hand, no peel (`input/jobs/bake_by_hand.gd`), and out again with the mitten (`oven_pot.gd`). About two minutes with three
logs burning: done and golden; after three it is dark, after five black. `INWARDS` is how fast it gets done, `BROWNS` how fast it browns. A bird lies across, its side to the mouth:
from its end a raw one looked indecent. What is wider than the mouth (sheep, goat, calf) stays out, its parts fit.

## The sounds

Cuts of real CC0 recordings in `sound/`, made by `tools/sound/cut.py` (part `oven`), sources in `sound/SOURCES.md`: the fire under the dome (quiet behind the door), the peel
on the clay, the rake, the door, and the crust of a loaf that has just come out and crackles for `SINGS` seconds. Nobody has listened to them yet, they are only measured.
A name without a file is silent and nothing says so: `tests/oven.tscn -- _sounds` looks for that in the oven, the tannour, the roast, the animals and the pizza.

## The model

`tools/art/oven.py` makes `oven.glb` and `clay.png`, `tools/art/oven_tools.py` the peel and the door (`tools.glb`, `tools.png`). Its zero is the middle of the floor inside,
the mouth is at +z. Numbers that stand in both the tool and `oven.gd`: `FLOOR`, `GAP`, `PIT`, `SHUT`. The first oven with painted logs is in `archive/oven-first-fire/`.
No cross may come out of it: the door is one slab with one branch, no boards and no battens.

## Tests

- `tests/oven.tscn`: wood, rake, door, steam, pots, frying, bread behind the door, bread by hand, a late friend.
- `tests/whole.tscn`, `tests/whole_two.sh`: meat in the oven and whole animals in pots.
- `tests/oven_two.sh`: three players at one oven. It needs the network port, so run it alone. `tests/by_hand_two.sh`: one dough in the oven and one on the tannour's wall, by hand.
- `tests/ovens_saved.sh`: stops in the middle of a pizza, a loaf, bread in the tannour, the roast and a sheep, and goes on in a new run of the game.
- `tests/pizza.tscn`, `dough/tests/bread.tscn`: what bakes in it.
- `tests/oven_try.tscn`: commands for pictures and films, at the top of `tests/oven_try.gd`.
