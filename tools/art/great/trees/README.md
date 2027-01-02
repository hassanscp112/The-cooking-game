# The trees of the great world's first forest

So far one kind: the grown beech as it stands deep in the wood, in three different ones (`beech_0` to `beech_2.glb`), about 29 m, 94 cm thick, bare for the lowest third.
Hassan has not judged it yet. The very first version, with a closed round crown, is commit 2405351e.

    pip install numpy scipy numba scikit-image fast_simplification pillow
    python3 tools/art/great/trees/beech.py            # about 40 s; with the word shapes only the shapes, writes game/assets/great/trees/
    godot --path game res://great/trees/tests/stage.tscn -- OUT_DIR "hour day; cam 4 1.65 7.2 0 4 0 66; shot a; cost"
    ... "wood 110 7 60; cam 4 1.65 5 1 12 -2 84; shot up"     # THIS picture decides: a walker's eyes, in a group

| File | What |
|---|---|
| `wood.py` | skeleton that grows into free air, one skin round trunk, roots and limbs, light inside the crown, GLB |
| `beech.py` | the beech: its measures, crown, roots, where its sprays sit |
| `bark.py` | its bark as one picture for the whole trunk, and the moss |
| `sprays.py` | its leaf sprays, out of scanned beech leaves |
| `game/great/trees/wood.gdshader, leaves.gdshader` | the paints; `air.gdshaderinc` sky light and wind, `haze.gdshaderinc` the air |
| `game/great/trees/tests/` | a stand to look at one tree. Its floor and sky are only there for that |

The origin lies on the ground at the trunk's middle, north is -z. Roots dip under flat ground 1.2 to 1.8 m out and end 0.4 m deep.
Settings of the leaves: `turning` (0 green, 1 autumn), `full` (how many are there, 0 winter), `tint`. Of the wood: `moss_much`, `wet`. Both: `clock`, `wind` (x, z, strength).

The crown: 9 to 11 limbs leave steeply, part two or three times, and carry 60 to 80 thin floors of leaves with sky between (`grow`, `floors`). Another seed in SEEDS is another tree.
Algae and moss find north by themselves (world -z), so a tree may be turned. All share one picture of bark.
Light: a leaf lets light through (`shine`), this is what glows from below. Measured on the stand's floor in the wood, middle = 1: darkest tenth 0.5, sunniest tenth 4.2, sunniest 3 % 6.1
(real woods 0.4 to 0.6, 2.5 to 3.2, 4.5 to 6.6). The shade's own light is the floor's and the hour's part: `through_leaves`, and the 1.5 in tests/floor.gdshader.

Load of the fine shape: about 21,500 triangles of wood and 5,300 to 6,300 of leaves, 2 draws. Too heavy to fill a wood with. Missing: the plain shape, the picture and the roof, the bend of the
round world (`on_planet`), the change dot by dot.

Traps: a bow over a slit in the bark is a closed eye, look at the trunk from six sides after every change of `scars`. Pictures need mipmaps switched on by hand in their `.import`, and then the leaves'
opacity has to be tuned again (`rim`, `small`). `render_mode fog_disabled` also switches FOG off.
