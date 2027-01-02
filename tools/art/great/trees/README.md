# The trees of the great world's first forest

So far one: a grown beech as it stands deep in the wood, 33 m, 94 cm thick, bare up to about 12 m. Nobody has judged it yet.

    pip install numpy scipy numba scikit-image fast_simplification pillow
    python3 tools/art/great/trees/beech.py            # about 25 s, writes game/assets/great/trees/
    godot --path game res://great/trees/tests/stage.tscn -- OUT_DIR "hour day; cam 4 1.65 7.2 0 4 0 66; shot a; cost"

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

Load of the fine shape: 22,180 triangles of wood and 17,344 of leaves, 2 draws. Today's test forest has about 5,000 for its fine trees, so this one may only stand near. Missing: the plain shape, the
picture and the roof, the bend of the round world (`on_planet`), the change dot by dot.

Traps: a bow over a slit in the bark is a closed eye, look at the trunk from six sides after every change of `scars`. Pictures need mipmaps switched on by hand in their `.import`, and then the leaves'
opacity has to be tuned again (`rim`, `small`). `render_mode fog_disabled` also switches FOG off.
