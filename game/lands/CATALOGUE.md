# The lands: which there are, and how each one is made

Written for whoever builds the big map. Every land here is only a look: no names, no story, no place on a map. One entry for each land Hassan has said yes to, all in the same order.
How a land is made in general, all words of a look, borders and squares: [README.md](README.md).

| Land | Yes from Hassan | Looked at from | Builder | Look |
|---|---|---|---|---|
| [Snow](#snow) | 2026-12-29 | Riisitunturi (Finland), Lake Baikal, Lofoten | `snow.py` | `looks/snow.gd` |
| [Green valley](#green-valley) | 2026-12-29 | Lauterbrunnen (Switzerland) | `green.py` | `looks/green.gd` |
| [Desert](#desert) | 2026-12-29 | Wadi Rum (Jordan) | `desert.py` | `looks/desert.gd` |
| [Pine forest](#pine-forest) | 2026-12-29 | Olhava, Kummakivi and Koli (Finland) | `pine.py` | `looks/pine.gd` |
| [Autumn forest](#autumn-forest) | 2026-12-29 | Tsutanuma, Oirase and Mount Kurikoma (Japan) | `autumn.py` | `looks/autumn.gd` |
| [Savanna](#savanna) | 2026-12-29 | Serengeti and Tarangire (Tanzania) | `savanna.py` | `looks/savanna.gd` |
| [Sunny hills](#sunny-hills) | 2026-12-29 | Hills south of Siena (Italy), olives of Ulldecona (Spain) | `sunny.py` | `looks/sunny.gd` |
| [Reed marsh](#reed-marsh) | 2026-12-29 | Marshes of southern Iraq | `marsh.py` | `looks/marsh.gd` |

## The same for all

- **Build one:** `tools/art/lands/see.sh build LAND`, then `see.sh look LAND OUT "hour 9; cam X +1.65 Z X +2 Z 64; shot a"`. The built files are in `game/assets/lands/LAND/` and not in git (the green valley's are).
  A builder needs the free photo scans (all CC0) that lie in the project's files under `cc0/`; which ones, each entry says. Built twice, a land comes out the same: heights and every place were compared.
- **Use one in the game:** `var land := Land.of("LAND")`, `land.ink = ...`, `add_child(land)`, `land.show_hour(17.5)`, `land.floor_at(x, z)`, `land.spots`, `land.line`. See `game/tests/lands.gd`.
- **Everything that belongs to its mood is in its look:** light, air, sky, wind and colours for every hour. Nothing of it is fixed in a shader, so two lands can be blended (`land.lean`).
- **North is -z, east +x.** The sun comes up in the east, stands highest in the north and goes down in the west; the stored shade knows only that way, so a land cannot simply be turned round on the map: build it turned.
  Heights are metres over the land's own zero. The fine land is 512 m wide round (0, 0), and what is called an edge is its rim, 256 m from the middle. Beyond it lies the simple far land, 4 km wide.
- **For the big map** a land must be cut into squares (README, "Countries"). Only the test land between snow and spruces (`border.py`) is so far. The lands below are single ones: their builders ask everything
  at places in metres, so their parts can be taken over, but water, own scripts, `lone` things and walls do not work in squares yet.
- **Load** is counted with `cost 60` of the test scene: views from a person's height every 60 m of the way, ahead and to both sides, water's mirror included, at 15:00, without kitchen, cart or people. Least / middle / most.
  A weak phone has room for about 200,000 triangles and 300 draws for everything. Nothing was ever tried on a real phone, on a graphics card or in VR.
- **Checked in every land:** no cross shapes, also when one looks straight down on what grows (`Land.shape` warns by itself, then look: README, "Traps"); no faces, no figures, nothing that reads as a statue; flowers never with four or five petals.
- **Missing in every land:** sounds, walking into things (collision), borders to its neighbours, seasons.
- The lines between `measured` and `end` are written by `tools/art/lands/catalogue.py`; run it after building.

## Snow

Spruces swallowed by snow above a frozen lake, birches that bow over the way, a torn wall of mountains behind it, ice caves, northern lights, falling snow.

- **From:** branch `claude/project-thread-6esy0e` (this one). Pictures and film: project files, `lands/snow/`.
- **Build:** 60 s. Scans: `cc0/scans`, `cc0/scans-lands`.
- **Settings:** `land.own.snowing` 0 to 1 (0.7: the mountains are gone), `land.own.blows` 0 to 1 loose snow over the ground (0.55 usual). `sky.lights`: northern lights. Shared stuffs (`tiles.png`: snow, crust, snowrock, spruce ...).
- **Own files:** `snow_things.py`; `lands/snow/`: `snow.gd`, `flakes`, `flag` (snow that blows off the peaks), `ice` (`.gdshader`).
- **To reuse:** `plants.snow_spruce` (a spruce under snow, three finenesses), `snow_things.birches` (bowed birches with frost), `snow_things.tracks` (footprints), the shared `water.gdshader` as ice with cracks and bubbles.
- **At its edges:** snow over grey rock. The snow must be gone before the light has turned by a third, see README, "Borders". Cold gravel (stones, `darkrock`) towards pine forest, mountains and volcanic land.
<!-- measured snow -->
- Built, on the disk: 18 MB
- The fine land is -3 to 105 m high.
- Edges, how high the middle half of each is (and its lowest and highest place), in metres: north -3 to -3 (-3, -3); south 98 to 102 (95, 105); west -3 to 64 (-3, 104); east -3 to 61 (-3, 99).
- The way: 370 m from (-32, 255), 96.4 m high, to (4, -70), -1.2 m high; steepest 10 m of it 55 in 100, and 94 % of it climbs more than the cart may (8 in 100).
- Places (x, z): way (12, 150), eye (2, 126), shore (16, -30), lake (4, -66).
- Crowds (how many, triangles from near to far): birch0 1 x 3540/1086, birch1 1 x 3176/982, birch2 1 x 3854/1186, birch3 1 x 3424/1074, birch4 1 x 3958/1204, birch5 1 x 3188/998, hangs0 173 x 2, hangs1 160 x 2, spruce0 458 x 4132+464/1114+190/436, spruce1 420 x 3500+416/930+186/366, spruce2 334 x 4734+586/1408+284/560, spruce3 319 x 1952+290/556+126/208, spruce4 253 x 2764+304/724+114/306, spruce5 285 x 862+140/244+66/90, far_trees_in 2069 x -/picture, far_trees 5330 x picture, stone0 14 x 1480/184, stone1 11 x 2934/364, stone2 18 x 796/108, tufts 366 x 6, shrubs 53 x 6, prints 605 x 4, crag 1 x 8444+17256/1661+4728.
<!-- end -->
- **Load:** 69,000 / 148,000 / 183,000 triangles and 60 / 102 / 130 draws in 18 views; the most at (14, 155).
- **Missing:** the way down to the lake is too steep for the cart.
- **Take care:** snowy trees made too plain too early turn into smooth white cones, which must not be. Sparkles are single dots.

## Green valley

A flat green valley between walls 300 m high, eight waterfalls, clouds that hang on the walls, a clear river, a high meadow with flowers, an old arched stone bridge.

- **From:** branch `claude/project-thread-gzpojv`, c8784679. More in `lands/green/README.md`. Pictures and film: `lands/green/`.
- **Build:** 100 s, 45 s when the plants are kept from before (`~/.cache/lands`). Scans: `cc0/scans`, `cc0/scans-lands`.
- **Settings:** all in the look's hours; the falls and veils in `told` of the builder. Shared stuffs.
- **Own files:** `green_rock.py`, `green_plants.py`; `lands/green/`: `green.gd`, `sward` (high grass round the eye), `leaf`, `tree`, `river`, `fall`, `masonry`.
- **To reuse:** the high grass (three rings that go with the eye, how high and what flowers from one picture), `green_plants.trees` and `grown` (trees that grow towards the light), `green_rock.slabs` (cliffs that break into slabs), the
  river that needs no second drawing for its mirror, `parsley` (white flowers), leaves without ink lines (`stencil 7`).
- **At its edges:** open to the south, where walls sink to hills and river and way go out level over mild grass. The north ends at snowy mountains with cold gravel.
<!-- measured green -->
- Built, on the disk: 26 MB
- The fine land is -2 to 297 m high.
- Edges, how high the middle half of each is (and its lowest and highest place), in metres: north 3 to 11 (-2, 293); south 3 to 7 (-2, 58); west 39 to 72 (18, 90); east 59 to 286 (52, 297).
- The way: 463 m from (-68, 255), 3.9 m high, to (126, -120), 12.3 m high; steepest 10 m of it 31 in 100, and 13 % of it climbs more than the cart may (8 in 100).
- Crowds (how many, triangles from near to far): maple0 120 x 2344+1312/332+448/picture, maple1 205 x 1138+856/164+302/picture, maple2 203 x 714+498/234+170/picture, fir0 205 x 12+606/12+266/picture, fir1 223 x 12+458/12+190/picture, far_trees 1995 x picture, bush0 231 x 80, bush1 222 x 80, fern0 703 x 24, fern1 745 x 32, stone0 747 x 292/64/30, stone1 789 x 600/136/48, stone2 781 x 128/32/12, laid0 35 x 1402/916/36, laid1 22 x 1428/944/36.
<!-- end -->
- **Load:** 69,000 / 96,000 / 138,000 triangles and 43 / 55 / 73 draws in 21 views; the most at (-47, 202).
- **Missing:** rain; a cart on the bank is not in the river's mirror; the way's last piece, up to the great fall, is a foot path.
- **Take care:** clouds hang 90 m before their wall, or grooves cut them into streaks that cross.

## Desert

Red sand between sandstone towers, a great wall with a gorge, a rock bridge, a dune with a sharp crest, a spring under date palms, a dry lake of cracked mud.

- **From:** branch `claude/project-thread-2tta6m`, 2a85d20f. Pictures and film: `lands/desert/`.
- **Build:** 60 s, 120 s when the rocks change. Scans: `cc0/scans`, `cc0/scans-lands`.
- **Settings:** in the look: `blows` and `snakes` (sand that streams over the ground), `ripples`. Own stuffs: sand, palesand, hamada, grit, mud, stone, dark, smooth, pits, cap, rubble, bark, wet, green, palm.
- **Own files:** `desert_rock.py`, `desert_plants.py`, `desert_tiles.py`, `desert_sky.py`; `lands/desert/`: `desert.gd`, `sand`, `sandstone`, `pool`, `plume`.
- **To reuse:** the rock: `Plan` (cracks cut a block into towers), `Jebel` (rounded tops, ledges, flutes), `Beds` (layers of colour by height), and each corner knows how much sky it sees and when the sun reaches it. Plants: acacia,
  date palm (`frond`, `tube`), saxaul (`grown`), `brush` (round bush), `runners` (bitter apple), `tuft`.
- **At its edges:** floor nearly level, pale sand (stuff 1) for canyon and marsh. The tamarisk both sides share is the marsh's `bough_tree`.
<!-- measured desert -->
- Built, on the disk: 20 MB
- The fine land is -2 to 41 m high.
- Edges, how high the middle half of each is (and its lowest and highest place), in metres: north -1 to 2 (-2, 12); south -0 to 2 (-1, 16); west -1 to 0 (-1, 1); east 10 to 12 (8, 17).
- The way: 514 m from (34, 250), -0.6 m high, to (-46, -250), -1.1 m high; steepest 10 m of it 3 in 100, and 0 % of it climbs more than the cart may (8 in 100).
- Places (x, z): way (30, 214), dune (40, 206), roof (-22, 122), bridge (-28, -9), gorge (122, -14), spring (145, -125), pool (163, -128), lake (-90, -140).
- Crowds (how many, triangles from near to far): cush0 638 x 34/18, cush0_far 638 x -/picture, cush1 291 x 34/18, cush1_far 291 x -/picture, broom0 87 x 48/20, broom0_far 87 x -/picture, sax0 34 x 1060+74/208+36, sax0_far 34 x -/picture, sax1 33 x 844+108/160+46, sax1_far 33 x -/picture, acacia0 3 x 2124+366/156+208, acacia0_far 3 x -/picture, acacia1 2 x 1476+510/264+288, acacia1_far 2 x -/picture, palm0 4 x 180+704/30+168, palm0_far 4 x -/picture, palm1 2 x 252+652/30+160, palm1_far 2 x -/picture, palm2 4 x 126+672/30+160, palm2_far 4 x -/picture, palm3 3 x 90+560/30+136, dead0 4 x 636+14/96+6, far_bushes 904 x picture, straw 2509 x 4, gourds 41 x 80, reeds 65 x 4, sedges 65 x 4, block0 62 x 218/36, block1 95 x 192/30, block2 74 x 220/26, block3 60 x 188/26, pebbles 4800 x 20.
<!-- end -->
- **Load:** 10,000 / 62,000 / 116,000 triangles and 23 / 60 / 98 draws in 27 views; the most at (33, 246). The widest view, dawn over the plain, 123,000 and 97.
- **Missing:** the backs of the rocks. Faces nobody sees from where one walks here were left out (`seen_from`): switch that off for the big map.
- **Take care:** ledges over upright cracks make crosses, towers with a knob read as figures.

## Pine forest

Orange pine trunks over pale lichen, a still dark lake with a granite wall straight out of it, a boulder that balances on another, silver dead pines, mist and beams of low light.

- **From:** branch `claude/project-thread-bnssop`, bf0a89bc. Pictures and film: `lands/pine/`.
- **Build:** 105 s. Scans: `cc0/scans`, `cc0/scans-lands`.
- **Settings:** `land.own.misty` 0 to 1 (0.5 usual); in each hour `veils` (mist on the lake) and `beams` (light between trunks). Own stuffs: needles, moss, lichen, granite, wet, mossrock, path, bark, orange, sprucebark, silver, peat, bed, birch, taiga.
- **Own files:** `pine_things.py`; `lands/pine/`: `pine.gd`, `granite`, `tree` (far trees with trunks one can see), `mist`, `shaft`, `mote`, `ring`.
- **To reuse:** `pine`, `spruce`, `snag` (dead pine), `boulder`, `balancing`, `fallen`, `log`, `ant_hill`, `cushion` (lichen), `berry_shrub`, `cotton`, `Wall` (a granite wall of any length, one may walk on its top); `mist.gdshader` (mist without hard edges).
- **At its edges:** birches belong to this land and to the autumn forest. Leaf soil towards autumn, cold gravel towards snow.
<!-- measured pine -->
- Built, on the disk: 23 MB
- The fine land is -6 to 47 m high.
- Edges, how high the middle half of each is (and its lowest and highest place), in metres: north -6 to -6 (-6, 2); south -0 to 8 (-0, 11); west -6 to 3 (-6, 7); east 3 to 8 (-0, 9).
- The way: 304 m from (-60, 255), 10.1 m high, to (3, -26), 1.8 m high; steepest 10 m of it 11 in 100, and 1 % of it climbs more than the cart may (8 in 100).
- Places (x, z): way (-24, 188), pines (-13, 90), boulder (-27, 60), shelf (4, -14), shore (3, -26), top (150, -122).
- Crowds (how many, triangles from near to far): pine0 698 x 372+288/115+110, pine1 627 x 372+288/115+110, pine2 464 x 356+264/109+104, spruce0 746 x 61+418/34+192, spruce1 632 x 61+338/34+156, birch0 125 x 374+280/127+108, pine3 110 x 340+240/103+94, far_trees_in 3402 x -/picture, far_trees 4486 x picture, bilberry 10127 x 6, lingon 9632 x 4, heather 1571 x 4, hair 1040 x 4, fern 289 x 12, cotton 641 x 4, sedge 464 x 4, stone0 203 x 308/54, pebble0 378 x 308/54, stone1 183 x 280/68, pebble1 364 x 280/68, stone2 182 x 310/54, pebble2 358 x 310/54, fallen_blocks 22 x 68, cushion0 1684 x 304/84, cushion1 1683 x 226/54, balancing 1 x 3078/974/272, snag0 3 x 1504/302, snag1 3 x 1322/258, drowned 1 x 1322/258, fallen 1 x 1744/334, log0 23 x 712/156, log1 21 x 556/124, ants 4 x 1694/352, wall 1 x 7114/2214.
<!-- end -->
- **Load:** 106,000 / 127,000 / 158,000 triangles and 95 / 119 / 150 draws in 12 views; the most at (-36, 204).
- **Missing:** animals.
- **Take care:** dead stubs on trunks hang or rise steeply, straight ones read as crosses. Beams stay pale, golden ones look like magic.

## Autumn forest

A pond with a burning red hill and a great old maple over it, a red hollow, yellow birches, a mossy brook with a log bridge, a slope of silver grass, a snowy peak far away. Leaves fall.

- **From:** branch `claude/project-thread-yhnvur`, a56f1777. Pictures and film: `lands/autumn/`.
- **Build:** 70 s, half of it when the leaves are kept from before. Scans: `cc0/scans-autumn`, `cc0/scans-lands`, `cc0/scans`.
- **Settings:** `land.own.falls` 0 to 1 (how many leaves fall, 0.42 usual). `TONES` in the look: the row of colours all leaves take theirs from. Own stuffs, see `tiles()` in `autumn_art.py`.
- **Own files:** `autumn_art.py`, `autumn_trees.py`, `autumn_things.py`; `lands/autumn/`: `autumn.gd`, `leaves`, `far`, `falling`, `swims` (leaves on the water), `brook`, `silver`.
- **To reuse:** one grey spray for each kind of leaf, coloured by a row of tones, so every tree has its own colour and its far picture the same one; `fan_maple`, `crown_tree` (beech, birch, aspen), `bush`, `old_maple`; `brook`, `bridge`, `stones`;
  silver grass that bows away from the eye; `wood()` in `autumn.py` (far groups of trees that go uphill).
- **At its edges:** leaf soil. Birches towards the pine forest, brown grass towards meadow and green forest.
<!-- measured autumn -->
- Built, on the disk: 24 MB
- The fine land is -5 to 110 m high.
- Edges, how high the middle half of each is (and its lowest and highest place), in metres: north 13 to 62 (10, 69); south 21 to 32 (18, 106); west 65 to 88 (30, 110); east 39 to 54 (27, 64).
- The way: 606 m from (95, 255), 17.6 m high, to (144, -256), 66.6 m high; steepest 10 m of it 134 in 100, and 11 % of it climbs more than the cart may (8 in 100).
- Places (x, z): old (-30, -13), camp (-21, 16), bridge (-9, -57), lookout (112, -208).
- Crowds (how many, triangles from near to far): fan0 379 x 1344+432/468+166, fan1 355 x 880+236/288+96, fan2 313 x 536+104/60+40, beech0 509 x 688+346/150+140, beech1 421 x 648+330/138+134, birch0 73 x 512+228/60+94, birch1 51 x 336+190/30+74, aspen0 54 x 336+200/30+78, fir0 20 x 12+176/12+62, fir1 29 x 12+120/12+42, far_trees_in 2204 x -/picture, far_trees 6006 x picture, old_maple 1 x 5112+858/1838+468/390+194, fern 1968 x 12, sasa 2379 x 4, susuki0 3086 x 12/4, susuki1 3087 x 14/4, straw 6364 x 4, heap_red 38 x 4, heap_gold 10 x 4, heap_brown 85 x 4, bush0 204 x 90+68/60+28, bush1 198 x 90+68/60+28, stone0 449 x 372/96/34, stone1 455 x 730/216/64, stone2 482 x 198/66/20, bridge 1 x 1922/594, log 1 x 3180/722/202, swims 604 x 2.
<!-- end -->
- **Load:** 38,000 / 102,000 / 171,000 triangles and 78 / 137 / 167 draws in 30 views; the most at (-12, -7).
- **Missing:** rain; the way's last piece, up the slope of silver grass, is a foot path.
- **Take care:** red leaves in the shade turn black, so the light from below is higher here. Holes in a plant right before the eye get ink round each: let the plant bow instead.

## Savanna

Tall golden grass with waves of wind in it, flat thorn trees, a great baobab, a waterhole, a heap of granite one can climb, clay hills, a storm far away.

- **From:** branch `claude/project-thread-0vww5m`, 6fd59fd4. Pictures and film: `lands/savanna/`.
- **Build:** 65 s. Scans: `cc0/scans-savanna`, `cc0/scans`, `cc0/scans-lands`.
- **Settings:** `land.own.storm` (0 none, 0.3 usual, 1 half the sky dark), `land.own.blows` (wind, 1 usual, 1.5 strong). Own stuffs: straw, redearth, dust, green, crackmud, granite, lichen, baobab, acacia, clay, deadwood, sand, litter, bush.
- **Own files:** `savanna_things.py`; `lands/savanna/`: `savanna.gd`, `straw.gd` and `straw` (the grass), `storm`, `birds`, `motes`.
- **To reuse:** the tall grass: no stored places, it is laid before the eye, and it has no ink lines; `acacia`, `baobab`, `kopje` (granite heap), `mound` (clay hill), `fallen`, `reeds`; the far storm. Its short grass uses the shared `fine` shader (plants without ink lines).
- **At its edges:** dry grass towards sunny hills and marsh, dark wet soil towards the rainforest; bushes and reeds of the waterhole lead over.
<!-- measured savanna -->
- Built, on the disk: 19 MB
- The fine land is -2 to 16 m high.
- Edges, how high the middle half of each is (and its lowest and highest place), in metres: north 12 to 13 (9, 14); south 11 to 12 (9, 12); west 12 to 14 (11, 14); east 10 to 11 (9, 12).
- The way: 532 m from (44, 255), 11.4 m high, to (-20, -255), 12.9 m high; steepest 10 m of it 12 in 100, and 18 % of it climbs more than the cart may (8 in 100).
- Places (x, z): way (8, 104), camp (-12, 60), baobab (-25, 57), pool (-84, -48), kopje (88, -78).
- Crowds (how many, triangles from near to far): acacia0 25 x 1602+378/330+168, acacia1 35 x 1238+288/222+128, acacia2 19 x 1546+360/282+160, acacia3 26 x 958+198/186+88, baobab0 3 x 9630+720/3762+720/2932+720, baobab1 3 x 6400+540/2590+540/2142+540, far_trees_in 105 x -/picture, far_baobabs_in 6 x -/picture, far_trees 3312 x picture, far_baobabs 291 x picture, kopje 1 x 13228/4340/1056, stone0 46 x 428/78, stone1 53 x 342/66, stone2 41 x 450/68, hill0 4 x 1626/226, hill1 4 x 1242/172, fallen 2 x 1510/242, thorn 333 x 6, shrub 206 x 6, dead 622 x 4, short 548 x 4, greens 614 x 4, reeds 30 x 4.
<!-- end -->
- **Load:** 65,000 / 101,000 / 128,000 triangles and 41 / 69 / 99 draws in 24 views; the most at (-10, -26).
- **Missing:** grazing herds (Hassan's rule of no faces has to be asked about first).
- **Take care:** an acacia has its roof only at the top, lower floors cross the trunk. Baobabs need many thin twigs, or they read as a hand. The wind must not bend grass more than 0.62.

## Sunny hills

Soft dry hills with a white road between dark cypresses, very old olive trees on walls of laid stone, lavender in rows, ripe wheat, bare clay flanks, fireflies at night.

- **From:** branch `claude/project-thread-6p1f3k`, d68652ba. Pictures and film: `lands/sunny/`.
- **Build:** 50 s, 12 to 25 s when the plants are kept from before. Scans: `cc0/scans`, `cc0/scans-lands`.
- **Settings:** fields and their rows in `lands/sunny/sunny.gd` (tile, metres between rows, how wide, how high). `keeps` on a paint: how much of its own colour a plant keeps in coloured light (without it lavender turns pink at evening).
- **Own files:** `sunny_ground.py`, `sunny_plants.py`; `lands/sunny/`: `sunny.gd`, `fields`, `leaf`, `stalks`, `far`, `wings` (butterflies, swifts), `glow` (fireflies).
- **To reuse:** `olive`, `cypress`, `umbrella` (stone pine), `oak`, `cushion`, `lavender_row`, `laid` (a wall of laid stones with few triangles), `boulder`; `road_heights` (a road that never climbs steeper than allowed); fog in the hollows at dawn.
- **At its edges:** dry grass towards meadow and savanna, red earth towards the canyon.
<!-- measured sunny -->
- Built, on the disk: 33 MB
- The fine land is 6 to 62 m high.
- Edges, how high the middle half of each is (and its lowest and highest place), in metres: north 15 to 53 (12, 59); south 22 to 32 (15, 40); west 20 to 26 (14, 30); east 10 to 22 (9, 26).
- The way: 1056 m from (3, 255), 40.4 m high, to (48, -256), 59.0 m high; steepest 10 m of it 20 in 100, and 63 % of it climbs more than the cart may (8 in 100).
- Places (x, z): old (-0, 133), dome (-112, 66), ring (-116, -332).
- Crowds (how many, triangles from near to far): olive0 141 x 2790+338/750+190/232+98, olive0_f 141 x -/picture, olive1 104 x 2282+288/572+160/154+84, olive1_f 104 x -/picture, cypress0 51 x 874+260/296+148/126+78, cypress0_f 51 x -/picture, cypress1 36 x 656+220/204+120/90+64, cypress1_f 36 x -/picture, pine0 3 x 1608+374/558+212/134+106, pine0_f 3 x -/picture, oak0 7 x 764+360/216+204/48+102, oak0_f 7 x -/picture, far_silver 4088 x picture, far_dark 2162 x picture, old 1 x 10886+714/3216+442/944+260, laid0 300 x 36+112/2+32/4, laid1 319 x 36+92/2+26/4, laid2 321 x 36+102/2+32/4, lav0 1483 x 64+20/6, lav1 1459 x 64+20/6, lav2 1409 x 64+20/6, wheat 49351 x 4, oats0 67313 x 4, oats1 46329 x 4, poppy 852 x 4, broom 144 x 18/8, thyme 371 x 12/6, rosemary 179 x 21+20/21+10, stone0 80 x 1520/150, stone1 64 x 2242/248, stone2 54 x 672/68.
<!-- end -->
- **Load:** 23,000 / 75,000 / 165,000 triangles and 32 / 71 / 115 draws in 54 views; the most at (3, 178). Heaviest known: inside the olive terraces, 197,000 and 110.
- **Missing:** a gentler road, it climbs 9 to 18 in 100 nearly everywhere; room for a kitchen between the olive terraces on a weak phone. No vineyards, because the game has no alcohol.
- **Take care:** wheat, dry grass and chalk get too bright at noon: the noon sun is calmer here on purpose.

## Reed marsh

Still water under high golden reeds, a way on a dam through a tunnel of living reeds, a great hall of bundled reeds, bridges of hoops, boats, water lilies, buffaloes under water weed, lanterns at night.

- **From:** branch `claude/project-thread-il35zl`, d909343f. Pictures and film: `lands/marsh/`.
- **Build:** 65 s. Scans: `cc0/scans`, `cc0/scans-lands`.
- **Settings:** `land.own.wind` (0.6 usual). Lanterns and hearths burn from dusk by themselves. Own stuffs: mud, sedge, crackmud, palesand, drygrass, bed, tar, wood, rope, hide, thatch, bundle, mat, litter, stacked, tops, trodden, palm.
- **Own files:** `marsh_houses.py`, `marsh_plants.py`, `marsh_tiles.py`; `lands/marsh/`: `marsh.gd`, `mere` (the water), `ground`, `reeds`, `crown`, `edge`, `woven`, `beams`, `birds`, `mist`, `motes`, `lamps`, `hall`, `wind`.
- **To reuse:** `mere.gdshader` (a wide mirror with duckweed and wind) with plainer twins of heavy things in it; `lamps.gdshaderinc` (many lanterns, the eight nearest burn); `house`, `boat`, `bridge`, `tunnel`, `stage`, `lantern`, `yard` (a place to cook);
  `reed_clump`, `bough_tree` (tamarisk, shared with the desert), `pads` and `cup` (water lilies).
- **At its edges:** pale sand in the south towards the desert, dry grass in the north towards the savanna; both are only built from this side.
<!-- measured marsh -->
- Built, on the disk: 20 MB
- The fine land is -1 to 5 m high.
- Edges, how high the middle half of each is (and its lowest and highest place), in metres: north 1 to 2 (-1, 4); south 1 to 3 (0, 4); west 4 to 4 (-1, 4); east 4 to 4 (-1, 4).
- The way: 562 m from (34, 256), 1.6 m high, to (12, -256), 1.6 m high; steepest 10 m of it 5 in 100, and 0 % of it climbs more than the cart may (8 in 100).
- Places (x, z): hall (-14, 4), plaza (16, 4), lake (-60, 0).
- Crowds (how many, triangles from near to far): reed0 5534 x 8/4, reed1 4977 x 8/4, reed2 5228 x 6/4, rush 1441 x 6/4/-, edge_in 2879 x -/picture, edge_far 1706 x picture, pads0 244 x 2/-, pads1 173 x 6/-, sedge 3022 x 4/-, straw 5857 x 4/-, palm0 19 x 216+704/30+168, palm1 17 x 288+652/30+160, palm2 12 x 144+672/30+160, tama0 5 x 250+52/250+28, tama1 13 x 250+52/250+28, far_trees_in 66 x -/picture, far_trees 1029 x picture, hall 1 x 28844+120/4696+24/3800+24, home0 5 x 5450+32/984/840, home1 5 x 5668+32/1112/968, home2 2 x 4112+24/624/528, bridge0 1 x 13028/3064, bridge1 1 x 10964/2576, mashoof 11 x 1084/224, loaded 3 x 3058/352, tarada 1 x 1504/224, buffalo 9 x 476+44/188+24, yard 3 x 1442/526, stage0 1 x 1824/316, stage1 1 x 1356/236, stage2 1 x 996/172, stage3 1 x 972/172, log 226 x 182/32, pole 37 x 300/90, tunnel 1 x 9936+1512/1472+1512.
<!-- end -->
- **Load:** 33,000 / 49,000 / 148,000 triangles and 68 / 114 / 162 draws in 27 views; the most at (12, -25). Heaviest known: over the water with cart, horse and people, about 178,000 and 184.
- **Missing:** thin leaves of far palms fall apart into dots.
- **Take care:** wavy bundles in a woven front never touch, or they draw X shapes. No pole lies in a boat, it would make crosses with the seats. A buffalo's whole head is under weed, so no face shows.
