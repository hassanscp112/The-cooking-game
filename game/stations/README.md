# The bodies of the side stations

The four tables round the cart used to be the same plain table. Each spot has a body of its own now, with a small lantern that is lit at dusk, one after the other. Whoever says `kitchen.bring_table("back_left")` gets it by itself: `core/table.gd` asks `Stations.dress()`.

| Spot | Body | Lantern |
|---|---|---|
| `back_left` | a big old tree stump: mortar and cold food | on a branch that is still alive, at the cook's far left |
| `end_left` | the bakers' bench: 2.10 x 0.62 m, open flour at its end and a step behind it, `tools/stations/bakers_bench.py`, painted into `pizza/art/bench.*` | on a bent rod at the open flour |
| `back_right` | a low clay hearth: rice and dolma | on the hump of its low wall, towards the cart |
| `end_right` | a small wagon with steps for shelves and a straw roof: the pantry | under the front of its roof |
| `cutting` | a trunk split in two, flat side up: knives and boards. 1.00 m high | on a bent branch at the end of its far edge |
| `stoves` | a hearth of field stones with three mouths: second pot, pan, burgers. 1.00 m high | the same, at the end of its far edge |
| `far` | the stall with what comes from far away: three steps of bamboo under straw mats. Lowest step 0.88 m. Model and picture are in `east/art/` | on a bent cane at the cook's right |
| `meats` | the butcher's stall: three steps of cold stone, a rail with hooks. Lowest step 0.88 m. Model and picture are in `meats/art/` | on a bent rod at the cook's left |
| the trough | a hollow trunk full of water beside the tripod, `water_trough.gd`. Pots and buckets are filled there, it never runs dry. Its place is `trough` in `core/places.gd` | |
| `Stations.bring_post(kitchen)` | a lantern on a post, for tannour and oven together. Its place is `lamp` in `core/places.gd` | |

## What a part may count on
All in the table's own x and z, metres, y from the ground. The working side is -z everywhere.
- The working surface is 1.44 x 0.72 m, 0.88 m high, flat, the hearth's is 2.10 x 0.90 m (`table.half`). Only the stump's four corners are round, radius 0.20: `table.corner`, and `gap()`, `nearest()` know it. The stump's side at -x is straight, the butcher's block touches it.
- Stump: worn ring for the mortar at (0.02, -0.13), old turmeric at +x of it, beetroot at -x. A comb of splinters, at most 0.24 high, stands behind the edge at +z.
- Bakers' bench: open flour at the +x end, middle (1.215, 0), inside 0.30 x 0.59 at the rim and 0.28 x 0.42 at the floor, floor 0.60, rim 0.835 high.
- Hearth: the clay goes round the rice stove at (-1.49, -0.03) with 4 cm of air and is open to -z, where the fire door is. The round step for the tray: middle (1.35, -0.12), radius 0.245, top 0.72. The low wall at +z is up to 1.01 high.
- Wagon: steps 0.236 deep and 0.125 up, and a fourth one from z 0.348 to 0.638, 0.375 over the working surface, for four big crates. The tail at -x carries two sacks: middle (-0.93, 0), half 0.17 x 0.34, 0.50 high.
- What feet can't walk through beside the table itself: `table.feet`.
- Everything a part makes for itself where a body now is (a lantern, a stand, step boards) should stay away: `if not ResourceLoader.exists("res://stations/part.gd")`, or take it out.

## What it costs
About 8,000 triangles for all of it, one draw for each body, one for all light in the damp air, one for all that lies on the ground. Each lantern is one light without shadows, dark from morning to dusk (`Night.lamp`). They are lit a little before the cart's own, because it gets dark under the trees first (`BEFORE` in `stations.gd`).

## How to change it
    python tools/stations/make.py TILES --shapes     # only builds the shapes, counts them and looks for holes. 10 seconds
    python tools/stations/make.py TILES              # paints them too, two minutes. TILES: see tools/cart/photo/make_tiles.py
    python tools/stations/make.py TILES kitchen      # the three of tools/stations/kitchen.py, into kitchen.glb and kitchen.png
    python tools/stations/make.py TILES stall        # tools/stations/meat_stall.py, into game/meats/art/stall.glb and stall.png
    STATIONS_TMP=DIR python tools/stations/make.py coat     # only the last coat (flour, soot, moss, joints, ground.png), from a bake that was made with the same DIR
    godot --headless --fixed-fps 60 res://stations/tests/run.tscn     # heights, solid shapes, feet, lanterns, cost
    godot res://tests/play.tscn -- OUT_DIR "start; hour 22.5; table back_left; table post; wait 1; cam 2.56 1.62 -3.62 2.38 0.95 -2.80 78; shot a"

- `tools/stations/shapes.py`: one function for each body. Stump and hearth are written with z growing towards the cook and turned at the end (`turn_round`).
- Lantern, solid shapes, feet: `BODY` in `stations.gd`. A lantern that moves in `shapes.py` moves there too.
- A new spot without a line in `BODY` gets the plain table.
- Content rule: spokes, cracks, bars and splinters are odd in number, no two beams go over each other, a lantern has upright bars only. Look at it from the front, the end and above.
- Scans it is painted with: `SOURCES.md`.
