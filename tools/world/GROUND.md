# Ground out of a map spot

Takes what a world knows round one spot (cells of 36.5 m in the game, each the mean of 4.9 km of the Earth) and makes ground of 1 to 2 km with a point every metre that fits it: the same rivers, slopes, rock, soil and coast, with real valleys and ridges between them. Grey ground only. It builds no land in the game.

    python3 ground.py WORLD ROW COL [n=3] [seed=7] [to=FOLDER] [beside=FOLDER,FOLDER] [pictures=0]
    python3 ground.py early5 749 1465          # 3 x 3 squares of 512 m, about half a minute on 4 cores, pictures half a minute more

ROW, COL: a cell of grid `f` (the map's coarse cell, 146.0 m in the game, 2048 round the world). The spot is snapped to the squares of 512 m of the whole world (584 round it), so spots made one by one fit together.
It writes `ground.npz` and `ground.json` and the pictures `map.png` (from above), `told_and_made.png` (left the world's cells, right the ground), `air.png`, `walk_1..3.png` (from 1.7 m above the ground, lines every 2 and 10 m).

It needs `fine.npy` and `fine_more.npz` of step 6 (`rivers.py`). `relief`, `rock`, `soil`, `hard`, `rain` are used when they are there.

## Into the game's squares

    from ground_squares import Made
    g = Made('.../ground/749_1465')
    plot.ground(g.near(x, z), tol)         # 1281 x 1281 heights, a point every half metre, the halo of 128 included: what tools/art/lands/country.py wants
    country.ground(g.far())                # 1025 x 1025, a point every 4 m, 4096 m wide, its middle is the spot's middle
    g.near(x, z, 'water')                  # also flow (m3/s), soil (m), bare rock, floor (valley floor), beach, cliff (0 to 1), rock (code)

Rows go south, columns go east. In the land tools the sun stands in the north (minus z); `slope to the sun` must be turned round if the world's sun stands in the south.

## The way

At the head of `ground.py`. Short: the world says where rivers run and how high every cell is. Between that nature's own laws shape the land until its means are the world's: brooks cut (stream power with a threshold, so that slopes carry no stream before enough water has gathered), soil creeps and keeps hilltops round, slopes slide when they are steeper than their rock can hold, hollows fill up. Then the small forms at 1 m.

Read for it: Schott and others 2024 (uplift steered by a given height map), Perron, Kirchner and Dietrich 2009 (why valleys lie evenly apart), Roering 1999 (creep and slides), Montgomery and Dietrich 1988 (where streams begin), Montgomery and Buffington 1997 (steps, pools, plane beds), Leopold (bends 11 widths long, pools every 6).

## Measured

Against real ground, measured by laser from the air at 1 m. The tool was told only the means of cells of 36 m, as a world would tell it; all between is its own.

| place, 1.5 x 1.5 km | heights are off by | slopes 10, 50, 90, 99 %: real | ours |
|---|---|---|---|
| Oregon, coast range (tuned on it) | 3.3 m of a spread of 55.9 m | .16 .54 .89 1.19 | .19 .47 .86 1.41 |
| Pennsylvania (not tuned on) | 1.5 of 55.0 | .04 .20 .53 .72 | .04 .20 .53 .75 |
| Vermont (not tuned on) | 1.6 of 55.3 | .15 .32 .54 .82 | .17 .33 .53 .75 |

Forms of 2 to 16 m are 0.7 to 1.3 times as strong as the real ones on flat and gentle ground. On steep slopes of old quiet land (Pennsylvania) ours are still up to twice too strong: more small gullies than there really are. Under 2 m they are 0.5 to 0.9 times as strong: fallen trees and stones are the lands' job.

## What to know

- **High mountains can't keep their height.** Lengths shrink 1 : 134 and heights 1 : 8, so every slope of the Earth is 17 times as steep here. The tool lowers what no rock could hold (`STAND`). On gentle land the ground is 2 to 3 m off the world's means, in high mountains 6 to 13 m.
- **Small streams of the world are a guess** on cells of 36 m. Where one lies on a slope or a ridge the ground gives it up and finds its own valley; big rivers stay where the world put them.
- **Same spot, same seed: same ground.** Two spots side by side: make the second with `beside=` the first.
- Not in it: waterfalls higher than the steps of steep brooks, caves, overhangs, dunes, glaciers' own forms, lava fields.

## Knobs

In `ground.py`: `ROCKS` (per rock: how far streams lie apart, steepest slope, how hard, how rough, layers), `START` (m2, where streams begin), `STAND`, `CURVE`. In `ground_rivers.py`: `WIND` (how much rivers bend), `FLOOR` (how wide valley floors are), `LOW`, `MOST` (how deep rivers lie under their land).
