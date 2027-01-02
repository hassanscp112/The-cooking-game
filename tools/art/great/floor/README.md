# The first forest's floor: 20 x 20 m by the brook, the bar for the great world
Middle: land metres (2494, 4950) of world 8, 48 m south of the camp. x east, z south, heights count from the water. Not judged by Hassan yet.

    python3 tiles.py; python3 green.py; python3 roof.py; python3 sound.py; python3 land.py     # from this folder, land.py 12 s; `land.py map OUT.png` draws a plan
    godot --path game --import
    godot --path game res://great/floor/look.tscn -- OUT "hour 11; cam 1.5 -6 3 .3 4 1.65 66; shot a"      # pictures
    godot --path game res://great/floor/walk.tscn                                                          # walk in it
    xvfb-run -a -s "-screen 0 1280x720x24" python3 hands.py OUT FILE.exe all                                   # the packed file under a real mouse: before every file that goes out
    ./pack.sh WORK_DIR NAME                                                                                       # a Windows file of it

`tiles.py` ground, leaves and bark out of CC0 scans. `green.py` leaves. `roof.py` the gaps in the roof, the waves. `forms.py` shapes. `land.py` shapes the ground and decides what lies where.
`game/great/floor/floor.gd` (ForestFloor) puts it up: `hour`, `wet`, `rain`, `wind`, `feet`, `high(xz)`. The shaders share `light.gdshaderinc`. project.godot holds its `[shader_globals]` (wood_*).

## The same forest on 200 x 200 m (wood.py)
    python3 land.py; python3 wood.py; (or `python3 wood.py map OUT.png`)      # 15 s and 130 s, writes game/assets/great/floor/wood/ (64 MB, commit it rarely)
- Middle as above, the camp at (24, -52). Walked: x -96..128, z -160..64 in 7 x 7 tiles of 32 m, three more tiles round about only to look into. land.py's 20 m lie in the middle, blended in between 27 and 31.5 m.
- By rule: brook bends and riffles (where the bend changes sign, there one can cross), bog where water gathers, ways (the cheapest over the ground), old trees and gaps, light from the crowns' cover, then layers, then plants out of light, damp and noise. Each tile comes out the same whoever is made first (`noise()` is tied to the world).
- `all.bin` the overview (ground 1/4 m, layers 1/2 m, trunks, logs), `shapes.bin` shared shapes, `far_i_j` trees by squares of 16 m, `near_i_j` own ground tables, moss, crowds. Near ones are there within 52 m, far ones within 210 m.
- floor.gd: `see(cam)` once a picture. Files are read beside the picture, and handed over in jobs for at most `budget` microseconds; sorting the trees counts into it. `see(cam, true)` waits (start, leaps). Free nodes with free() inside a job, never queue_free by the hundred.
- trees.gd sorts the trees by distance into the tree thread's four shapes. Keep physics interpolation off for all of it, or every crowd is held twice.
- Measuring a ride with drawing switched off: make and free one RenderingServer instance a picture, or all new ones pile up and one picture seems to take 0.2 s.

- Nothing is made for one single place any more but land.py's 20 m (its log, roots and moss; a bigger land need not copy them). All else is a list of shared shapes and rows that say where: what a new land needs is only the rules.
- Trees: `KIND` in wood.py is the list of names, trees.gd takes it from `all.bin` (`told.kinds`), those with a picture for far away come first and in the order of the trees' sheet. Numbers by name: `THICK`, `TALL_`, `WIDE`, `THROWS`. Beech and oak by light and damp, one broad oak by the camp (`OAK`), black alders on the brook's banks and in bogs (`ALDERS`, leaning over the water), hazels in groups where light falls in, beeches bitten low by deer, stumps (sawn by road and camp, rotten elsewhere).
- Fallen trunks (`GIANT`, `LIES`, `lay()`): one shape, turned into the slope, no tree stands where it lies, earth thrown up and a pit at its root end (`hole()`), a gap in the roof over it. What lives on it is sown along it: moss fur, young trees, sorrel, toadstools, shelves.
- Ivy climbs 40 % of the full-grown oaks (`climbing()`), up to 4 m.
- The road (`carriage`, `rut`, `crown`, `packed`): 1.9 m wide, two ruts, packed earth with stones pressed in, short grass on the crown where light falls. Packed earth shares the gravel's layer: by the water it is gravel, up in the wood it is earth (`up_` in ground_body). Roots sink 22 cm under it, or they lie on it like pills. A tree beside it is turned until none of its long roots lies across (`off_the_road()`), or has none.
- Feet of bushes (`LOW`) count as .3 of solid wood in `full`: as solid wood they made a black hole under every bramble in the open.

## The meadow (meadow.py, and `turf` in wood.py)
- Where: `turf` = smooth(.66, .86, sky + a little noise), away from the water, not on ways and ruts, not on slopes over 40 degrees, not in bogs. It takes the place of litter (-92 %), moss, ferns and the wood's single grasses. Its rim hangs over the leaves (`over_`).
- How high: `TALL_GRASS`, 0 short to 1 up to the knee. Short round the camp, along ways and where noise says deer graze; tall where it is damp and along the edge. Size = .62 to 1.28 x (.42 + .80 TALL_GRASS).
- How many a square metre: tufts 10 x sward x (.6 + .4 TALL), low turf 8 x sward x (1 - .6 TALL), tufted hair grass 1.5 where damp, wood small-reed 2.2 where not, each in bunches where it is tall; yarrow, knapweed, hawkbit, devil's-bit about 1 each, only in places of their own (`flowery`). Each flower has one look, none has four petals.
- Green and straw in patches: `gold_at(xz)` in light.gdshaderinc, the same one near and far, so the colour doesn't change with distance. Measured against ten real meadows (Poly Haven, CC0): between them.
- In the overview `spot.a` on dry land says what the plain ground takes over: up to .5 single plants over brown, .5 to 1 closed turf. `turf(xz)` in floor.gd asks it (steps in grass, grasshoppers).
- White flowers are as bright as lamps by moonlight if nothing holds them: `meadow = 2` in plant_body takes light and colour from them as the eye gets blind for colour.
- Who walks or rides leaves a trail: `tread(p, way, wide, hard)` writes into `trail` (48 m round the eye, a quarter of a metre fine), `trodden()` bends the blades along the way and lightens the turf; gone after 200 s.
- The plainest shape of tufts and turf is one crowd to 16 m (`MERGED`), or there are 300 draws more.
- Blades thinner than a dot (1.8 mm for each metre away) sparkle while one walks: the plainer shapes have fewer and broader blades in the same places, and the picture asks every dot twice (MSAA 2x; 4x is no better). Blinking in the lower third .0119 before, .0074 now, the wood's floor .0032.

## Shapes near the eye
`brushes()` in light.gdshaderinc: leaves, plants and boughs nearer than .95 m fade dot by dot and are gone at .35 m. Trunks stay: `STEMS` in trees.gd says how far from the middle of its foot each kind's trunk reaches, leaning ones too (`stems.py`, again when the trees' files change). Without it one leaf fills the picture in every bush.

## What makes a wood real, and where today's camp wood falls short
1. The floor is made of leaves, not of brown with leaves on it. Camp: bare earth with a few single bright leaves.
2. Leaves gather: thick in hollows and against roots and logs, thin on ridges and ways. Camp: evenly strewn.
3. They have many browns and lie in layers with dark gaps. Camp: orange and yellow, one layer.
4. Moss sits where leaves slide off: roots, logs, stones, the north foot. Camp: green stain painted on the ground.
5. Growth stands in bunches with gaps between. Camp: single plants at even distance.
6. Roots go in and out of the ground. Camp: they end.
7. Sun comes in many small torn spots, in shade that is full of light. Measured, middle = 1: darkest tenth .4 to .6, sunniest tenth 2.5 to 3.2; the first version had .3 to .4 and 3.3 to 3.9.
8. Old things: a fallen trunk with young trees on it, the pit it left, leaves that were eaten. Camp: a log, new.
9. One sees far between straight trunks until haze takes them. Camp: fog after 20 m.
10. Water shows its stones, and cuts one bank while it lays gravel on the other. Camp: a flat pale band.

## Rules, so that the same floor can cover the land
- Everything follows from five tables: height, damp, metres to the water, how hollow, what stands there (`full`). No place is set by hand but the trees, the log, 8 stones and the deer's way.
- litter: hollow and beside things up, slope and trodden down. Moss: humps, foot, things, damp; never on thick litter. Fern damp and noise, grass and sedge where the sky looks in, sorrel on moss.
- `busy` keeps every two things apart; twigs all lie along the storm's way, so none cross.
- Ground pictures are taken from another place for each patch, so nothing repeats.
- A shell of moss hides single corners by staying at height 0, never by throwing them away (they pull curtains).
- Unshaded materials write picture values in Compatibility: put light through `shown()`.

- Load: REACH in floor.gd says up to where each shape of a thing stands (`name`, `name~1`, `name~2`); they change dot by dot, so no step shows. Crowds lie in squares of 8 m. Only the plain shape throws shade, and only up to 32 m.
- visibility_range counts to the middle of the whole box: a crowd of trees has it 12 m up, so its height must be counted in, or trunks turn to a net of dots.
- Water: `over` (ground minus water level) decides what is wet, never the height alone, because the water slopes.
- The ink line on a crest is lifted by noise and gets paler with the haze, or it looks like cut paper.
- Trees far out: old ones apart, some of middle age between, the young in groups of one age; one real gap (GAP in land.py). Boughs are laid out of the grown beech's own sprays; leaves in even rows left and right look like fir.
- A tree's top must sit in leaves, and the crown must follow the bow of its trunk: a bare top with one bough through it draws a cross on the sky.

## Light
- The day is 21 August (LEANS 12): sun up at 5.1, down at 18.9, as weather-at-the-camp.json says. Then a warm west until 20.3, then a moon three days before full, highest at 22.5. Nights are never black: Hassan wants them "a little less dark / its not horror after all".
- To 30 m crowns throw their own shade (the far shape's leaves), from 42 m on the roof's picture does; `leaked()` lets a little through, as real crowns do. Trunks near by take nothing of the picture, in low sun it lay on them as stripes.
- trees.gd draws the shade's trunk in by 17 cm (SLIM).

## Measured
- On an RTX 3060 with a Ryzen 5 5600X, window 1280 x 720, 360 lines (2027-01-02, build 654361ca): the 20 m piece 165 to 173 pictures a second, the 200 m land 99, 60, 120, 99, 85 at the five places of key P.
- Build df0ad2d9, the same PC, 200 m land: window 101 to 133, full screen 3440 x 1440 82 to 108. Dearest: the beams 2.4 to 3.5 ms, then the shade 1.4 to 2.6 ms. Below 1 ms is noise.
- What made place 2 (close wood, many young trees) slow was the crowns' shade: at 4096 dots a side it took 3 to 11 ms, the whole rest about 5. Triangles hardly matter, covered dots do: leaves with holes are drawn many times over each other. So the shade is now 2048 dots wide (a quarter of the dots), which a picture of 360 lines cannot tell from 4096: place 2 went from 60 to 109.
- `weigh N [NAME]` in look.gd says what each paint costs here, without a graphics card. Its times for the shade went up and down like the PC's (five places, all within 1.1 ms of one line), so it is a good hint. P in walk.gd does the same on a PC, at places 2, 4 (mist and beams) and 6 (rain).
- Triangles and draws: see speed.txt. Keep the tree files' own meshes: a mesh made anew in code loses the lighter steps the import gave it.
- A gallop of 12.5 m/s, three rides of 12 s, drawing left out: middle picture 2 to 4 ms, slowest in a hundred 7.5 ms, slowest 12 ms; the fine floor was always there in time. A leap takes about a second.
- `path X Z X2 Z2 WIDE` in look.gd: somebody went there. `fine N`: 0, 1 (2x), 2 (4x). `film NAME PICTURES STEP` keeps every picture of a walk. With steps of 4 mm only real blinking is left: mean .0015 to .0024 of full brightness at three places, nothing stands out.

## Traps found by looking from an arm's length
- Every picture in game/assets/great/floor needs mipmaps switched on in its .import file (new ones come without), leaves also `preserve_alpha_test_coverage`. Without them the ground sparkles, and the water's folds lose their levels.
- Two tiles of different fineness leave cracks one sees the sky through, thin pale lines on the ground: wide sheets have a hem (`HEM`) that hangs down.
- A leaf cut flat out of a scan looks like a coin. `worn()` in tiles.py narrows it, draws out the tip, bends the rib and folds one half.
- Bark that is right from 4 m is a blur from 1 m: `bark_fine` lays a second, finer picture over it.
- Water: bend what lies under it only as much as its depth does, and let the sky stand in it in torn pieces, or it turns to milk.

- Stems thinner than a dot vanish while their leaves stay, and the ink then draws the leaves as black specks in the air. So thin stalks are bands that turn to the eye (`ribbon`), never thinner than a dot but paler, and everything thin is drawn after the ink (plant_after, tree_wood_thin, tree_leaves_near).
- A uniform array of vec3 arrives black in Compatibility: read a picture's smallest mip instead.
- Where nobody walks there are no fine tiles: the plain ground must begin at the eye there (`ground_out`), or trees hang over a hole at the edge of the walked land.

## Not good yet
- Water and the beams in the mist still ask the roof's picture, not the crowns' own shade. Nobody has looked at it while really riding.
