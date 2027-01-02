# Ground out of a map spot

Takes what a world knows round one spot (cells of 36.5 m in the game, each the mean of 4.9 km of the Earth) and makes ground of 1 to 2 km with a point every metre that fits it: the same rivers, slopes, rock, soil and coast, with real valleys and ridges between them. Grey ground only. It builds no land in the game.

    python3 ground.py WORLD ROW COL [n=3] [seed=7] [to=FOLDER] [beside=FOLDER,FOLDER] [pictures=0]
    python3 ground.py early5 749 1465          # 3 x 3 squares of 512 m, about half a minute on 4 cores, pictures half a minute more

ROW, COL: a cell of grid `f` (the map's coarse cell, 146.0 m in the game, 2048 round the world). The spot is snapped to the squares of 512 m of the whole world (584 round it), so spots made one by one fit together.
It writes `ground.npz` and `ground.json` and the pictures `map.png` (from above), `told_and_made.png` (left the world's cells, right the ground), `soil.png` (left the naked ground in its own colours, right how damp it is), `air.png`, `walk_1..3.png` (from 1.7 m above the ground, lines every 2 and 10 m).

It needs `fine.npy` and `fine_more.npz` of step 6 (`rivers.py`). `valley`, `peaks`, `rock`, `hard` and `rain` are used when they are there; with `temp` and `rain` soil and damp are laid on top.

## A whole land

    python3 ground_land.py WORLD ROW COL n=13              # 13 x 13 squares, 6.6 x 6.6 km, in 16 pieces
    python3 ground_land.py WORLD ROW COL n=13 only=4,7     # once more, only the piece that holds square 4, 7 of the land

Valleys and rivers are found once for the whole land and kept in `land.pkl` (about 10 minutes for 6.6 km, 2 for 3 km, the far land round it included); after that every piece of 3 x 3 or 4 x 4 squares takes half a minute by itself: 15 to 17 minutes in all for 6.6 km on 4 cores, 4 for 3 km. Each lies in a folder of its own and is read with `Made` like a single spot. Pieces are the same to the last digit where they meet. `far.npz` is the ground out to 4096 m, the same for all pieces; `Made` finds it by itself. `land.png` shows the whole land from above, `land_1.png ...` from the air and from up to three hills with a wide view, `land.json` tells how well the pieces meet. A second land beside a finished one: `beside=` with the folders of the pieces it touches, `at=X,Z` for the number of its first square in the world.

## Into the game's squares

    from ground_squares import Made
    g = Made('.../ground/749_1465')
    plot.ground(g.near(x, z), tol)         # 1281 x 1281 heights, a point every half metre, the halo of 128 included: what tools/art/lands/country.py wants
    country.ground(g.far())                # 1025 x 1025, a point every 4 m, 4096 m wide, its middle is the middle of the spot or piece (a corner between squares where a piece is 4 wide)
    g.far('water')                         # level of sea and lakes out there, nothing where it is dry; under water the far ground is the sea's or lake's floor
    g.near(x, z, 'water')                  # also flow (m3/s), soil (m), bare rock, floor (valley floor), beach, cliff, bar (gravel and sand inside the bends of rivers) (0 to 1), rock (code)
    g.near(x, z, 'kind')                   # which soil (steps/s7_kinds.SOILS); also damp, lack, sun, heat, cold, wind, deep, above: steps/s7_piece.py tells what they are

Rows go south, columns go east. In the land tools the sun stands in the north (minus z); `slope to the sun` must be turned round if the world's sun stands in the south.

## The way a cart takes

    python3 ground_way.py LAND [from=x,z to=x,z] [pictures=12]      # LAND: the folder of a whole land or of one spot, x, z in m from its north-west corner

Looks for the way a horse with a loaded cart would take (easy up to 6 in 100, never more than 18, fords up to half a metre deep, round wet meadows) and tells what one meets on it: slopes, fords, water that needs a bridge. `way.png` shows it from above, `way_1.png ...` what a walker sees. Without from and to it takes the longest good way across. It is there to judge the ground, and a first line for whoever builds the road.

## Where brooks meet
Two side streams never run into a river at one place from both banks, because that looks like an X drawn on the map, and nature hardly ever does it. `apart` (ground_rivers) keeps 34 m and half the river's width between any two mouths: the smaller stream bends and runs in further down. Where the bends bring two mouths together again, `_crowd` (ground_bed) lets the smaller brook go. Side streams shorter than 45 m are dropped. Counted over the four lands of 2027-01-02: before 9 to 19 such places in a land, after it none.

Every stream has one way down. `untie` (ground_rivers) looks for water that touches other water without meeting it there, as bent brooks did that ran over others: the smaller one ends in the bigger one, and the rest of its old way falls dry. Two brooks keep 4 m of bank between them. Water that has come as far as a river always runs into it; on very flat ground some used to get lost in the count (`gather_all` in ground_flow), and then a brook stopped in the middle of a meadow.

Old river bends (`old` in ground_bed) silt up first where they left the river: nearer than `SILT` (34 m from the river's edge) they hold no water, and their hollow fades out. Before, their water stuck out of both banks and read like a plus.

Last of all `uncross` (ground_rivers) looks at every place where four arms of water of nearly like width go off in four directions, from whatever banks they come: two mouths nearer to each other than 2.25 river widths, or a brook that runs into a river just before this river itself ends in a bigger one. The thinner stream gets a mouth of its own, three river widths and 34 m away, where the ground on its way there has the same height and a bank half a river wide stays between the two; if there is no such place, the other stream moves. Nothing else in the land changes. In the four lands of 2027-01-02 it found 3 such places, and none is left.

To check a land: `python3 crosses_ground.py LANDFOLDER NAME OUT knots` lists loops and old bends that stand opposite each other.

## Soil and damp of a whole land
`ground_land.py` lays them at its end once over all pieces (`steps.s7_piece.land`), because shade, water and soils know no pieces. `python3 -m steps.s7_piece LAND` does it again without touching the ground. It takes up to 8.5 GB and 3.5 minutes, with `hands=1` 7.2 GB and 6.5 minutes; the soils are the same. With too little memory free it stops at the start and says so. When a land is made beside something else, give `soil=no` and lay the soils afterwards, alone. It is done when it says "laid over 16 pieces".

## A place for the camp
`python3 ground_camp.py LAND` finds the best places where a traveller with a cart would stop: a round of 32 m that is flat (falls less than about 1.5 m) and dry, water 25 to 100 m away and one to five metres below over a bank one can walk down with a bucket, a cart comes there, and there is something to look at (it counts the land and the water one sees from 1.7 m height, without trees). It writes `camp.json` (x, z in metres from the land's north-west corner; `look` is the best direction to look, in degrees from north over east), `camp.png` (where they lie) and `camp_1.png` ... (the view from the camp, and the camp from 75 m high).

## The way it is made

At the head of `ground.py`. Short: the world says where rivers run and how high every cell is. Between that nature's own laws shape the land until its means are the world's: brooks cut (stream power with a threshold, so that slopes carry no stream before enough water has gathered), soil creeps and keeps hilltops round, slopes slide when they are steeper than their rock can hold, hollows fill up. Then the small forms at 1 m.

Read for it: Schott and others 2024 (uplift steered by a given height map), Perron, Kirchner and Dietrich 2009 (why valleys lie evenly apart), Roering 1999 (creep and slides), Montgomery and Dietrich 1988 (where streams begin), Montgomery and Buffington 1997 (steps, pools, plane beds), Leopold (bends 11 widths long, a deep pool where each turns, a shallow place between).

## Measured

Against real ground, measured by laser from the air at 1 m. The tool was told only the means of cells of 36 m, as a world would tell it; all between is its own. Tuned on the three places in America; New Zealand was looked at afterwards. It changed one thing: the steepest slopes of the rocks were too low, and are now what was measured in Oregon (1.15 to 1.25 for hard rock, Roering 1999) and not what the books say of loose slopes.

| place, 1.5 x 1.5 km | heights are off by | slopes 10, 50, 90, 99 %: real | ours |
|---|---|---|---|
| Oregon, coast range | 3.3 m of a spread of 55.9 m | .16 .54 .89 1.19 | .18 .46 .84 1.31 |
| Pennsylvania | 0.9 of 55.0 | .04 .20 .53 .72 | .04 .19 .50 .70 |
| Vermont | 1.2 of 55.3 | .15 .32 .54 .82 | .17 .32 .51 .70 |
| New Zealand, soft clay hills | 6.4 of 54.6 | .13 .34 .66 .99 | .16 .34 .66 .89 |
| New Zealand, sharp sandstone hills | 3.8 of 47.2 | .22 .60 1.09 1.70 | .22 .48 .72 1.03 |
| New Zealand, the Alps | 64 of 180 | .52 .86 1.30 1.93 | .58 1.19 1.53 1.83 |

Forms of 2 to 16 m are 0.6 to 1.2 times as strong as the real ones (Oregon and Pennsylvania). Under 2 m they are 0.5 to 0.9 times as strong: fallen trees and stones are the lands' job.
In the Alps ridges and valleys lie where the real ones do, but ours are cut by too many valleys and stay too low. So high mountains are the weakest part.

## What to know

- **High mountains can't keep their height.** Lengths shrink 1 : 134 and heights 1 : 8, so every slope of the Earth is 17 times as steep here. The tool lowers what no rock could hold (`STAND`). On gentle land the ground is 1 to 2 m off the world's means, in high mountains 5 to 16 m.
- **Small streams of the world are a guess** on cells of 36 m. Where one lies on a slope or a ridge the ground gives it up and finds its own valley; big rivers stay where the world put them.
- **Same spot, same seed: same ground.** Two spots side by side: make the second with `beside=` the first.
- A side stream that reaches a much deeper valley comes down a steep gully (2 m down for 1 m along at most). That is where waterfalls belong; water in free fall is the lands' work.
- Rivers have shallow places between their bends, half a metre deep or less up to about 15 m of width, and pools where they turn. Fords are there, wider rivers want a bridge or a ferry.
- The world's valleys run along its square cells. So the net of cells is bent like a cloth (`Spot.shift`), rivers and rock with it: what the world says of a place can stand up to one cell of the map (146 m) beside it, mostly 30 m.
- Not in it: caves, overhangs, dunes, glaciers' own forms, lava fields.

## Knobs

In `ground.py`: `ROCKS` (per rock: how far streams lie apart, steepest slope, how hard, how rough, layers), `START` (m2, where streams begin: early in dry land, which gullies comb, late where roots hold the soil), `ROUND` (how sharp a ridge may be), `STAND`, `CURVE`; `patchy` in `grow` (how unevenly streams begin: at 1.5 some hills got round holes like craters, .7 compares as well with the laser maps). In `ground_rivers.py`: `WIND` (how much rivers bend), `FLOOR` (how wide valley floors are), `ROUNDED` (how round the corners beside them), `LOW`, `MOST` (how deep rivers lie under their land).
