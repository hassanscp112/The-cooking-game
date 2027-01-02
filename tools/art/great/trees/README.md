# The trees of the great world's first forest

Hassan said yes to the oak (`oak_0`) on 2027-01-02. What came after it has not been judged yet.

| Made by | Names |
|---|---|
| `beech.py` | `beech_0` to `beech_2` (grown, about 29 m, 94 cm thick), `beech_old` (a limb torn off), `beech_young` (18 m), `beech_pole` (8 m), `beech_sapling` (2 m), `beech_dead` (a standing trunk, bark falling off) |
| `oak.py` | `oak_0` (30 m), `oak_1` (slim, 31 m, leans a little), `oak_2` (thick, low heavy limbs), `oak_old` (1.6 m thick, a great limb torn off), `oak_wide` (22 m high, 30 m across: for clearings, give it 20 m of room, better 30), `oak_young` (14 m), `oak_small` (3.5 m) |
| `hazel.py` | `hazel_0` (4 m), `hazel_1` (3 m), `beech_bush` (1.3 m, bitten low by deer) |
| `alder.py` | `alder_0` (five trunks from one foot, 17 m), `alder_1` (three that lean to +x: turn +x to the water, 18 m), `alder_2` (one alone, 20 m, for wet hollows), `alder_young` (7 m, five thin stems) |
| `hornbeam.py` | `hornbeam_0` (14 m, for the shade under oaks), `hornbeam_1` (11 m, leans and is bent), `hornbeam_old` (16 m, 66 cm thick), `hornbeam_young` (5 m) |
| `beech.py`, `oak.py` | the edge of the wood: `beech_edge_0` (26 m), `beech_edge_1` (19 m), `oak_edge_0` (23 m). Bare towards the wood, green down to the deer's line (1.8 m, the small beech down to the grass) towards the light. **The open side is +x**: turn it to the clearing |
| `thorns.py` | `hawthorn_0` (a low crooked tree, 5 m, flat below at 1.8 m), `hawthorn_1` (a bitten cushion, 1.7 m), `blackthorn_0` (a thicket, 2.6 m high, 4.5 m wide), `blackthorn_1` (1.4 m), `bramble_0` (a heap, 1 m high, 3.5 m wide), `bramble_1` (small) |
| `birch.py` | `birch_0` (19 m), `birch_1` (15 m, two trunks from one foot), `birch_young` (5 m). For gaps that are young |
| `willow.py` | `willow_0` (a round heap, 5 m high, 7.5 m wide), `willow_1` (2.8 m high, 4 m wide). Grey willow, for the river and the brook where it is light |
| `deadwood.py` | `oak_dead` (stands, heavy bare limbs), `oak_stump`, `oak_stump_small` (felled with an axe), `oak_stump_old`, `beech_stump_old` (rotten, mossy), `beech_stump_torn` (broken by a storm), `oak_fallen` (16 m with its plate of roots), `beech_fallen` (13 m, broke off: belongs to `beech_stump_torn`), `oak_limb` (4 m) |

They are the lines of AGES in each file; another line, or another seed, is another tree. The very first version of the beech, with a closed round crown, is commit 2405351e.

What lies has its origin in the MIDDLE of its length, on the ground; the roots are at -x, the thin end at +x. It is straight and rigid: put it where the ground is flat to about 20 cm, or turn it with the slope.
The plate of roots goes 1.1 m into the ground at x = -7.5; a pit belongs under and behind it (the floor's part).
Dead limbs never stand opposite each other and always go up steeply, or trunk and limbs make a cross against the sky.

    pip install numpy scipy numba scikit-image fast_simplification pillow
    python3 tools/art/great/trees/beech.py            # about 40 s; with the word shapes only the shapes, writes game/assets/great/trees/
    python3 tools/art/great/trees/oak.py              # the same for the oak
    python3 tools/art/great/trees/hazel.py            # bushes; the word leaves makes only their sheet of leaves
    python3 tools/art/great/trees/alder.py            # the words leaves and bark make only those
    python3 tools/art/great/trees/hornbeam.py         # the same
    python3 tools/art/great/trees/thorns.py           # the same; `leaves` only the three sheets of leaves, 50 s
    python3 tools/art/great/trees/birch.py            # the same
    python3 tools/art/great/trees/willow.py           # the same
    python3 tools/art/great/trees/deadwood.py         # stumps and fallen wood; the word under makes only earth and rings
    godot --path game res://great/trees/tests/stage.tscn -- OUT_DIR "hour day; cam 4 1.65 7.2 0 4 0 66; shot a; cost"
    ... "bake oak_0 alder_1"                                  # their far pictures anew, after a change of their shapes; without names all of them (two minutes: let it end by itself, a second one beside it spoils the files). Then import again
    ... "wood 110 7 60 mixed; cam 4 1.65 5 1 12 -2 84; shot up"     # THIS picture decides: a walker's eyes, in a group. "mixed oak all" puts oaks, bushes, stumps and fallen trunks among them; "first oak_wide 32" before it makes a clearing, "with oak_fallen 0 -3 25" puts one thing at a place

| File | What |
|---|---|
| `wood.py` | skeleton that grows into free air, one skin round trunk, roots and limbs, light inside the crown, GLB |
| `beech.py` | the beech: its measures, crown, roots, where its sprays sit |
| `oak.py` | the oak: crooked limbs, leaves in heaps. It uses beech.py's skin, roots, levels (`make`); a new kind brings its own `grow` and `place` |
| `hazel.py`, `deadwood.py` | bushes; stumps, fallen trunks, the dead oak. They bring only their own `grow` (and `away`: what was cut or broke off), all else is beech.py's |
| `bark.py` | its bark as one picture for the whole trunk, and the moss |
| `sprays.py` | its leaf sprays: four big ones and two small ones for young trees, each of many small single leaves on a zigzag twig |
| `game/great/trees/grove.gd` | draws many trees, each as plainly as its distance allows. How to call it stands at its top |
| `game/great/planet.gdshaderinc`, `level.gdshaderinc` | the round world's bend (a copy from claude/project-thread-k60djc), and the change from shape to shape dot by dot |
| `game/great/trees/under.gdshaderinc` | earth between torn roots and the rings of a cut, for stumps and fallen trunks (COLOR.g says where) |
| `game/great/trees/` `wood_thin` | the same paint as `wood`, drawn after the ink, for stems as thin as a finger: with ink they were only black lines |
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
Triangles, fine / plain / far: oak_0 30,000 / 4,800 / 910, oak_1 28,000 / 4,600 / 890, oak_2 43,000 / 7,000 / 1,100, oak_old 63,000 / 9,700 / 1,330, oak_wide 70,000 / 12,600 / 1,570, oak_young 14,600 / 1,900 / 550,
oak_small 5,600 / 930 / 360, oak_dead 11,000 / 1,300 / 460, hazel_0 7,800 / 2,600 / 510, hazel_1 3,500 / 1,100 / 260, beech_bush 6,300 / 1,000 / 90, stumps 1,500 to 6,500 / 260 to 900 / 60 to 160,
oak_fallen 16,500 / 2,700 / 540, beech_fallen 9,500 / 1,300 / 300, oak_limb 3,900 / 910 / 210.
A wood of 110 grown ones with everything in it ("mixed oak all"): 280,000 to 450,000 seen, 150,000 to 176,000 throwing shade (up to 4 times each), so about 1.15 million at worst, without the floor.
The sheet of far pictures has 24 kinds now and is FULL (the next kind needs a bigger sheet and more `forms` in picture.gdshader) (`PICTURED`: the first 7 as ever, 7 to 12 the other oaks, 13 to 15 the alders, 16 hornbeam_0, 17 hornbeam_old, 18 beech_edge_0, 19 beech_edge_1, 20 oak_edge_0, 21 birch_0, 22 birch_1, 23 willow_0), 16 x 18 cells of 128 dots, room for 24; `forms` has 24 places. Bushes, stumps and what lies have no picture, they end dot by dot with their far shape.
What throws shade is drawn in by 17 cm at the trunk (`slim`, less for small ones: SLIM in grove.gd), or the plain shape lays dark patches on the fine one.
Alders at a bank: put them where the ground is .1 to .3 m over the water and lift them .12 to .15 m, so the roots arch over and go down into it; on dry ground lift nothing. Looked at in the floor's own forest at its brook, day and evening.
Triangles, fine / plain / far: alder_0 31,300 / 4,800 / 920, alder_1 24,700 / 4,200 / 870, alder_2 17,200 / 3,600 / 810, alder_young 14,500 / 2,100 / 550. Their bark is the oak's scan, half as big and dark; the leaves the hazel's scan, bent round.
The hornbeam's trunk is folded like a muscle: `bark.folds` says where, for the shape (`flute` in AGES) and for the dark lines in its bark alike. Its bark's fine lines come from Poly Haven's japanese_zelkova_bark (CC0), its leaves from ambientCG LeafSet011 (CC0), pale chains of fruit hang among them.
Triangles, fine / plain / far: hornbeam_0 30,000 / 4,400 / 720, hornbeam_1 25,500 / 3,800 / 640, hornbeam_old 32,700 / 5,900 / 910, hornbeam_young 11,300 / 1,100 / 400.

Edge trees: `open` in AGES says how many low limbs and how far they reach, `browse` is the deer's line, nothing green goes below it. A rim that is widest at the ground makes a fir tree of a beech: it is widest at half its height.
Thorns: hawthorn leaves are the oak scan, shorter and a third as big, blackthorn's are ambientCG LeafSet022, the bramble's LeafSet015 (all CC0). Berries are painted with the sheet (`_sheet` takes a colour instead of 'leaf'). They wear the bark of other kinds in a colour of their own: `Grove.SKINS`, the hazel too.
Triangles, fine / plain / far: beech_edge_0 44,000 / 7,700 / 1,550, beech_edge_1 36,200 / 5,700 / 1,420, oak_edge_0 45,400 / 8,300 / 1,650, hawthorn_0 11,700 / 2,250 / 370, hawthorn_1 8,400 / 2,000 / 410, blackthorn_0 6,900 / 1,900 / 510, blackthorn_1 4,900 / 1,000 / 260, bramble_0 6,800 / 850 / 140, bramble_1 1,600 / 250 / 50.
A kind's name is what stands before the line in the tree's name: `oak_0` takes `oak_bark`, `oak_bark_way`, `oak_leaves`. The hazel takes the beech's bark with a brown tint. Its leaves are a scan of a broad beech's (ambientCG LeafSet015, CC0): as round and toothed, but not a hazel's.
The earth is Poly Haven's farm_soil (CC0), the rings are drawn.

Traps: a bow over a slit in the bark is a closed eye, look at the trunk from six sides after every change of `scars`. Pictures need mipmaps switched on by hand in their `.import`, and then the leaves'
opacity has to be tuned again (`rim`, `small`). `render_mode fog_disabled` also switches FOG off.

Birch: the lines across its bark are the scan of a cherry's (Poly Haven sakura_bark, CC0) turned into its opposite, only what runs across: an upright tear through a line across it is a plus sign. Its tears are higher than wide and ragged, or they look like eyes. `white` in AGES: above that height the picture of the bark goes back down, so that the trunk stays white to its top; above it in the picture lies the brown skin for everything thinner than `twig`. Its leaves (ambientCG LeafSet004) hang in strings one under the other, `place` hangs them. In the floor's own paint `oak` must be 0 for it, or the white gets the oak's cracks.
Willow: grown by thorns.py, LeafSet022 long and blunt, the hornbeam's bark in another colour.
Triangles, fine / plain / far: birch_0 18,800 / 4,000 / 720, birch_1 20,800 / 4,000 / 720, birch_young 5,300 / 830 / 400, willow_0 13,400 / 3,800 / 630, willow_1 5,700 / 1,900 / 350.
Riding at 20 m/s from 96 m to 8 m at a row of them: no picture changes more than 1.04 times its neighbours.
