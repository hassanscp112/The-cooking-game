# The trees of the great world's first forest

Two kinds. The oak so far as one tree, `oak_0` (30 m, 1.1 m thick, bare for the lowest third, a dead limb, water shoots), made by `oak.py`. The beech in eight shapes: three grown ones (`beech_0` to `beech_2`, about 29 m, 94 cm thick, bare for the lowest third), `beech_old` (a limb torn off),
`beech_young` (18 m), `beech_pole` (8 m), `beech_sapling` (2 m) and `beech_dead` (a standing trunk of 14 m, bark falling off). They are the lines of AGES in beech.py; another line is another tree.
Hassan has not judged them yet. The very first version, with a closed round crown, is commit 2405351e.

    pip install numpy scipy numba scikit-image fast_simplification pillow
    python3 tools/art/great/trees/beech.py            # about 40 s; with the word shapes only the shapes, writes game/assets/great/trees/
    python3 tools/art/great/trees/oak.py              # the same for the oak
    godot --path game res://great/trees/tests/stage.tscn -- OUT_DIR "hour day; cam 4 1.65 7.2 0 4 0 66; shot a; cost"
    ... "bake"                                                # the far pictures, after every change of a shape; then import again
    ... "wood 110 7 60 mixed; cam 4 1.65 5 1 12 -2 84; shot up"     # THIS picture decides: a walker's eyes, in a group. "mixed oak" puts oaks among them

| File | What |
|---|---|
| `wood.py` | skeleton that grows into free air, one skin round trunk, roots and limbs, light inside the crown, GLB |
| `beech.py` | the beech: its measures, crown, roots, where its sprays sit |
| `oak.py` | the oak: crooked limbs, leaves in heaps. It uses beech.py's skin, roots, levels (`make`); a new kind brings its own `grow` and `place` |
| `bark.py` | its bark as one picture for the whole trunk, and the moss |
| `sprays.py` | its leaf sprays: four big ones and two small ones for young trees, each of many small single leaves on a zigzag twig |
| `game/great/trees/grove.gd` | draws many trees, each as plainly as its distance allows. How to call it stands at its top |
| `game/great/planet.gdshaderinc`, `level.gdshaderinc` | the round world's bend (a copy from claude/project-thread-k60djc), and the change from shape to shape dot by dot |
| `game/great/trees/` `wood`, `leaves`, `leaves_near`, `picture`, `shot` `.gdshader` | the paints (`shot` only bakes the pictures); `air.gdshaderinc` sky light and wind, `haze.gdshaderinc` the air |
| `game/great/trees/tests/` | a stand to look at one tree. Its floor and sky are only there for that |

The origin lies on the ground at the trunk's middle, north is -z. Roots dip under flat ground 1.2 to 1.8 m out and end 0.4 m deep.
Settings of the leaves: `turning` (0 green, 1 autumn), `full` (how many are there, 0 winter), `tint`. Of the wood: `moss_much`, `wet`. Both: `clock`, `wind` (x, z, strength).

The crown: 9 to 11 limbs leave steeply, part two or three times, and carry 60 to 80 thin floors of leaves with sky between (`grow`, `floors`). Another seed in AGES is another tree.
Algae and moss find north by themselves (world -z), so a tree may be turned. All share one picture of bark.
Light: a leaf lets light through (`shine`), this is what glows from below. Measured on the stand's floor in the wood, middle = 1: darkest tenth 0.5, sunniest tenth 5.0, sunniest 3 % 6.4
(real woods 0.4 to 0.6, 2.5 to 3.2, 4.5 to 6.6). The shade's own light is the floor's and the hour's part: `through_leaves`, and the 1.5 in tests/floor.gdshader.

Parts of each .glb: `wood_0`, `leaves_0` (fine), `wood_1`, `leaves_1` (plain), `wood_2`, `leaves_2` (far). Triangles of a grown one: about 26,000, 4,550, 870. Beyond that a picture of 2 triangles.
Fine to 12 to 16 m, plain to 34 to 42 m, far to 105 to 125 m; small trees change sooner (`NEAR`). Shade is thrown by the plain shape to 24 m, then by the far one to 110 m.
Leaves of the fine and the plain shape are drawn after the ink (`leaves_near`, render_priority 110), so no black lines cross them. They throw no shade themselves, the plain shape does it.
The project needs the global shader values `world_bent` and `world_noise`; where it has none, `Grove.globals()` makes them, before any paint is loaded.

Counted by Grove itself (the engine doesn't count copies in Compatibility): a mixed wood of 110, looking ahead 313,000 triangles seen and 133,000 throwing shade, looking up 385,000 and 153,000.
Shade is drawn once for every part of the sun's shade it lies in, up to 4 times, so at most about 1.0 million together, without the floor.
Not done: a closed roof for whole far forests, speed on a real graphics card, a try inside the whole game. The far shape is a little over the 600 that were wanted.
The oak's bark (2048 x 4096) is sewn together out of the clean parts of a scan, Poly Haven's tree_bark_03 (CC0, /mnt/project-files/cc0/scans-rainforest/tree_bark_03, with its height.png).
Its depth is in the colour too, because in the wood there is hardly any light from one side.
In the plainer shapes leaves whose twig is gone are let in to the nearest wood or spray (`settle`), so none hangs in the air.
The oak: about 30,000, 4,800, 910. With every third grown tree an oak the same wood costs 345,000 ahead and 399,000 looking up, shade 142,000 and 154,000.
What throws shade is drawn in by 17 cm at the trunk (`slim`), or the plain shape lays dark patches on the fine one.
A kind's name is what stands before the line in the tree's name: `oak_0` takes `oak_bark`, `oak_bark_way`, `oak_leaves`.

Traps: a bow over a slit in the bark is a closed eye, look at the trunk from six sides after every change of `scars`. Pictures need mipmaps switched on by hand in their `.import`, and then the leaves'
opacity has to be tuned again (`rim`, `small`). `render_mode fog_disabled` also switches FOG off.
