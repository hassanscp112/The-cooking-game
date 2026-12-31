# One building of the village: how to make it, and what to leave alone

## The bar (Hassan, 2026-12-30)
"i want the final version of the game to beat skyrim immersion / so buildings and the world needs to be well built". "i still want immersion in stuff that are effortless to the
player / and for the buildings too". "polish everything in the village / and the shops and stuff needs to be bigger".
So a building is finished when it is solid and believable from 40 m, from the street and with the nose on its wall; when somebody lives or works in it and one sees it; when one walks
in without pressing anything, has room inside (1.2 m between things, 2.1 m under beams) and something answers: a door swings, a lamp sways, a cat looks up, a curtain moves.
Every building is held against this before it is joined.

## Your files. Nobody else edits them, and you edit nobody else's
| what | where |
|---|---|
| shape from outside | `tools/art/village/house_NAME.py`: `outside(h)` gives a `Pile` in the house's own frame. If you like also `yard(p)` (things round it, in metres of the world, gives back the bars feet run into) and `leaf(p, o, wide, high, side)` (your own door leaf) |
| its measures | `tools/art/village/house_NAME.json` (below) |
| its inside | `tools/shops/room_NAME.py`: `HOUSES['NAME'] = dict(...)` and `build()`. `python tools/shops/make.py NAME [--quick]` writes `game/shops/NAME.glb` and `.json`. It is hung into the house by itself, a home's too |
| what moves, burns or lives | `game/village/NAME/NAME.gd`, extends Node3D, its zero is the house's own. `var about` gets the house's entry of village.json, `lit(night)` is called once for your paints. Own .glb, paints, sounds beside it. Everything goes by the clock (`Day`, `Night`), so that all players see the same |

Bridges: `bridge_roofed.py`, `bridge_ravine.py`, `bridges.json`, `game/village/bridges/bridges.gd` (that one in the world's frame). Bread oven: `bread_oven.py`, `game/village/bread_oven/bread_oven.gd`.

The lead ("Build the cozy first village") alone edits `layout.json`, `plan.py`, `build.py`, `things.py`, `craft.py`, `houses.py`, `village.gd`, `village_land.gd`, `doors.gd`. Need
something there? Ask. The straw (`Hood` in `shapes.py`) belongs to the long straw house's thread; everybody else uses it as it is, so all roofs are of one kind.

NEVER commit `game/assets/village/village.glb`, `village.json`, `sun.png`, `crowns.png`, `horizon.png`: you build them to look, the lead builds and commits them.

## house_NAME.json
- `inside` [wide, deep], `wall` (how thick), `walls_high`; `round` for the round one. `stands`: floor above the ground round it.
- `openings`: `side` front / back / left / right, `kind` door / gate / hatch / water, `from`, `to` (along that side, in the house's frame), `low`, `high`. A door or gate gets leaves that swing by
  themselves, away from whoever comes; over 1.6 m wide it gets two. `arch` for a round top, `stuff` for the wood.
- `open`: true if one can walk in. Set it when your inside is there. Then feet stop only at walls and at what your room's json calls solid.
- `steps`: [[x0, z0, x1, z1, y], ...] a step's top, or [.., y0, y1] a ramp from z0 to z1. `patch`: {x, z, cell, wide, long, high} heights one can climb over (hay).
- `keeper` [x, z, turn], `chimney`, `tree`, `posts` (no walls) as they are used today.

## Rules for everything
- Walls are as thick as `wall` says and shut. Frames fill the whole thickness (`craft.frame`). Look through every door and window from both sides: no daylight at an edge, no slit in the straw.
- Nothing floats, nothing stands without a reason to stand, stones of an arch touch each other and sit in the wall.
- Pale plaster and domes stay below the brightness of a lit road: this is not a bright game.
- No crosses, from no side: posts end under lintels, no window bars, no braces, no upright beam over a crossbeam above a door, no roof with four ridges. No faces, no statues, no
  white pointed hoods, nothing with pork or alcohol. Look from 40 m and straight from above too.
- Triangles: outside 14,000 near (grocery 16,000 with its tree, gear 18,000), 4,000 from 18 m on, 1,000 from 46 m on (made by themselves from yours, look at them). Inside 25,000 (gear and
  grocery 30,000), drawn only near the door. As few materials as today: one draw for a house, one for its inside, at most three for what moves.
- Your plot (`plot` in layout.json: metres right, left, front, back of the middle, in the house's frame) is yours: garden, wood pile, bench. Outside it is the lead's.

## Looking and trying
`tools/art/village/see.sh` without words tells how. `build quick`, then `near OUT NAME "a 16 0 12 0 0 0"` stands 12 m before the front and looks at it.
Then: `see.sh walk` must say "all good".

## Handing over
Branch off the lead's branch `claude/project-thread-hor9jh`, commit your files, send the lead the commit and three pictures: from the street, from inside, from 40 m.

## Nothing may be thinned out of shape

Hassan, 2026-12-31, about jugs with five sides and baskets with holes: "what is this low effort models?" They were modelled round. The bake left out corners by one number for the whole room, up to 4.2 cm, on a jug of 10 cm.
- `thin.fairly` (`tools/art/place/thin.py`) is the only way to thin what somebody can come close to: no thing may be off by more than 1.2 % of its own length, food never by more than 2 mm. `off` and `grain` now only say how rough big things and light may be. Never `thinner` with one number for a whole room.
- A room may have about 60,000 triangles on the PC.
- After every bake look at the finished `.glb` in the game from half a metre, at every shelf, table and wall: nothing with fewer than ten sides that should be round, nothing open, nothing hovering, nothing missing that still stops feet (`solid` in the json).

## Small files

The finished game packs what Godot imports, so a building's size is decided in three places. Together with the harder packing in `project.godot` they made the village 21 MB smaller, and nobody can see it.
- The writer: `Glb(2048)` puts corners on whole 2048ths of a metre. For a `.glb` that is already there: `python3 tools/art/pack_glb.py FILE.glb`.
- The shape's `.import`: `generate_lods=false` and `create_shadow_meshes=false`. The village has its own plainer shapes (`_L1`, `_L2`), Godot's are only weight.
- A picture's `.import`: `compress/mode=1` (lossy) with `compress/lossy_quality=0.9` for colours without see-through parts. Not for data (`sun.png`) and not for leaves and hair cut out by their see-through parts.
