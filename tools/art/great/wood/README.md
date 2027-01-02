# The whole first forest, made while one rides

6.6 x 6.6 km of wood stored finished would fill 40 GB. So only what a place needs to be made is stored, and the pieces of 32 x 32 m are made in the
game, beside the picture, just ahead of the rider. The same place is the same always, from whatever side one comes, on Windows and on Linux.

| what | where |
|---|---|
| the maker, C++ | `maker/` : `sums.h` sums that are the same everywhere, `land.h` what is stored of a land, `maker.h/.cpp` the rules, `gd.cpp` the class `WoodMaker` for the engine, `plain.cpp` the same for python |
| what is stored | `land.py GROUND OUT.land [shared.pkl]` packs it: ground to 1 m, water, damp, trees, ways. 18.5 MB. GROUND is world 8's ground folder (project files `world-system/ground/`) |
| the loading | `game/great/wood/wood.gd`, `GreatWood`, a `ForestFloor` that asks the maker instead of reading files. How things look is all in `game/great/floor/` |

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

## Measured (cloud machine, one core, 2027-01-02)
A whole piece 26 ms (Windows build 30), of it ground, trees and far tables 21. Asked for in the game: near 33 ms, far 21 ms, longest 56. Gallop of 12.5 m/s, 20 s: no piece late, the nearest
missing one 41 m (fine ground, seen up to 21 m) and 196 m (trees) away; the picture's own thread 2.6 ms, longest 5.3. When measuring without drawing, call
`RenderingServer.force_draw(false)` each step: what has changed piles up otherwise, and the next `free()` pays for all of it (up to 290 ms).

## Not yet
Trees only round the camp (416 m, from the floor's wood.py). Fallen trunks, shelves on them, pits: the floor makes shared shapes of them first. Nothing farther than 210 m.
