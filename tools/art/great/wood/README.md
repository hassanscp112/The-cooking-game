# The whole first forest, made while one rides

6.6 x 6.6 km of wood stored finished would fill 40 GB. So only what a place needs to be made is stored, and the pieces of 32 x 32 m are made in the
game, beside the picture, just ahead of the rider. The same place is the same always, from whatever side one comes, on Windows and on Linux.

| what | where |
|---|---|
| the maker, C++ | `maker/` : `sums.h` sums that are the same everywhere, `land.h` what is stored of a land, `maker.h/.cpp` the rules, `gd.cpp` the class `WoodMaker` for the engine, `plain.cpp` the same for python |
| what is stored | one file a land, `first.land`, 26 MB: ground to 1 m, water, damp, 1.33 million trees, road, old path and bridges, how the land looks from far, and the country round it to the horizon |
| how it comes to be | `all.sh GROUND_FOLDER PLACES.json WORK_FOLDER RIVER_ROAD.json WORLD_FOLDER` : `ground.py`, `from_floor.py` (the floor's shared numbers), `brooks.py`, `road.py` (the river road, drivable heights, bridges where it crosses water), `plant.py` (which tree stands where, `kinds.py` its names and sizes), `land.py` packs. Two and a half minutes. Folders and lists: project files `world-system/` |
| the loading | `game/great/wood/wood.gd`, `GreatWood`, a `ForestFloor` that asks the maker instead of reading files. How things look is all in `game/great/floor/` |
| far away | `far.gd`, `far.gdshader`: from 190 m rings of squares round the eye, each twice as coarse, out to 12 km, and the same trees as pictures to 4,800 m. From 260 m on the ground rises into the crowns |
| the ride | `ride.tscn`: the cook's horse through the whole land (keys are written on the picture), `mount.gd` its legs' laws, `bridge.gd` the bridges. Its checks stand in the head of `ride.gd` |
| to give away | `pack.sh WORK LAND NAME`: a Windows game of its own, a folder with the exe and the maker's dll |

## The rules
They are those of `../floor/wood.py`, in its order: ground, ways, trees and their feet, stones, what the floor is made of, what grows, the brook's small things, twigs. Two things differ:
- **Luck belongs to the place.** Each lucky number comes from where something lies on the planet, never from what was made before. Noise is a net of such numbers over the whole round world.
- **Nobody asks farther than 5 m.** A piece is made with a margin of 5 m that is thrown away. Who was first, where two things want one place, is drawn by lot, not by the order of making.
A new rule must keep both, or seams show. `distances` and blurs must not reach farther than the margin.

## Build, check, look
    pip install ziglang zstandard numpy scipy
    ./build.sh            # both libraries into build/, one minute. Needs godot 4.8 for the C header. ./build.sh check : only python's, 6 s
    python3 same.py LAND  # the same 49 pieces by the Linux and the Windows build (wine), must be equal to the last byte
    python3 seams.py LAND # do neighbours say the same along their edge?
`first.land` belongs into `game/assets/great/wood/`. It is not in git; a copy lies in the project files, `world-system/first-forest/whole-wood/`.
Pictures: `look.tscn` in `game/great/wood/`, with the words of the floor's `look.gd`, and `ride METRES_A_SECOND SECONDS`, which measures a ride in real time.
The add-on is found beside the game (`res://great/wood/wood_maker.gdextension`), in `build/`, or where WOOD_MAKER says. It must not get into the phone's file.

## When the floor gets something new
Merge its branch, then carry over by hand: new rules of `wood.py` into `maker.cpp` (`piles`, `greens`, `grow`, `near_out`, `far_out`), new kinds into `maker.h` (enum), `maker.py`, `wood.gd` (KINDS, same order), new trees into `kinds.py`.
If `from_floor.py` gives other numbers than before (trees' feet, roots, logs), pack the land anew. Colours of what covers wide ground go into `far.gdshader` too, or a clearing changes its green at 190 m.
One wilful difference: the meadow's turf has no holes where the sky is wide open (`-.12f` in `piles`); round patches of dead leaves in the sun looked like plates.

## Measured (cloud machine, one core, 2027-01-02)
A near piece 33 to 59 ms with a meadow in it, a far one 21. The whole road, 6 km at a gallop of 10.5 m/s: no piece late, the horse crosses all 16 bridges, never more than 1.6 m beside the way.
When measuring without drawing, call `RenderingServer.force_draw(false)` each step: what has changed piles up otherwise, and the next `free()` pays for all of it (up to 290 ms).
Small crowds are bare instances of the RenderingServer, not nodes: nodes took three times as long to come and to go.

## Not yet
Never measured on a real graphics card. The village's place is empty ground, as is the camp's. No animals. Snow, leaves coming down: the air's thread.
