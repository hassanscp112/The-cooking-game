# The building system: one house corner

One system for players and engineers. A house is a small drawing (`HousePlan`: how long its two walls are, how high, a number for its luck), and everything else follows
from rules. Nothing is snapped together: every stone, beam, sheet of clay and bundle of straw is cut from joint to joint for this very house, so no gap can open.

| What | Where |
|---|---|
| The drawing and all measures | `game/building/plan.gd` |
| Stone foot, oak frame and roof poles, clay and woven hazel, straw | `mason.gd`, `carpenter.gd`, `dauber.gd`, `thatcher.gd` |
| The house in the world: `build()` now, `follow()` beside the game while somebody pulls | `house.gd` |
| Takes the plants away where it stands | `clearing.gd` |
| The test one plays: pull, build up, hours | `corner.tscn` |
| Pictures | `look.tscn`, how: top of `look.gd` |
| Holes, poles that look out, crosses, too long beams | `tests/holes.tscn`, how: top of `holes.gd` |

- `skins.py SCANS CC0 OUT` makes the materials, then `godot --headless --path game --import`.
- `pack.sh WORK_DIR NAME` makes a Windows file. Every file that goes to a PC gets a name of its own.
- `hands.py` plays the packed file with a real mouse and real keys. Do that before anybody gets it.
- Half-built: the uniform `done` shows all parts with an earlier turn (`HousePlan.T`). Each corner of each part knows its turn.

## Rules for whoever goes on
- Everything is counted from the corner that stands still. Pulling only changes the far end, and the pulled house must be the very same as one built fresh (the test compares).
- What touches must overlap: a part goes 3 cm into its neighbour. Two bodies that only meet let a hair of light through.
- Never leave closing a shape to a general triangulator: it failed once in a few hundred gable ends and the end stood open.
- No crosses: rails on both sides of a post lie at different heights, rods on the ridge never cross.
- The makers run on several threads: they may read, but only fill their own pens.
- In the test, the camera's place is handed to the engine by hand before every picture, or it looks from where it stood before.

## Checked 2027-01-02
2,000 houses of chance sizes on uneven ground, 7 looks each: no hole. Pulling: a new house every 70 ms, the picture waits 3 ms for it (4 slow cores, no graphics card).

## Materials, all CC0
- Poly Haven: reed_roof_04, medieval_wall_01, worn_rock_natural_01, rough_wood (Rob Tuytel, the rock with Dimitrios Savva), clay_floor_001, rock_boulder_dry (Dimitrios Savva, Rico Cilliers), rough_concrete (Dimitrios Savva)
- ambientCG: TreeEnd005 (Lennart Demes)
- Sounds: the game's own
