# Open lands: what each kind of place looks like

One folder of tools, one builder and one look for each land. Nothing here knows about cooking, so the lands can be used for other games.

**Which lands there are, how each one is made, its places, plants, edges and load: [CATALOGUE.md](CATALOGUE.md).** This page is about the tools they share.

| What | Where |
|---|---|
| Builder of a land (Python, about 40 to 90 s) | `tools/art/lands/NAME.py`, writes `game/assets/lands/NAME/` |
| Its colours, stuffs and hours | `game/lands/looks/NAME.gd` (no building needed after a change) |
| Pictures of it | `game/tests/lands.tscn` |
| Many lands side by side | `game/lands/country.gd, plot.gd`, `tools/art/lands/country.py`, see Countries |
| Shared: the game's side | `game/lands/*.gd, *.gdshader` |
| Shared: the tools | `tools/art/lands/landkit.py, landbuild.py, plants.py, clouds.py, tiles.py`, `catalogue.py` measures built lands |

Shared files belong to the snow land's thread. A new land only adds files with its own name. What it needs beyond the shared ones goes into its own
builder, a pile of tiles of its own (`tiles.pile(...)` into `assets/lands/NAME/tiles.png`, and `tiles = "res://assets/lands/NAME/tiles.png"` in its look)
and shaders of its own (`shader = "res://lands/NAME/sand.gdshader"` in a paint). What only it has and what moves (falling snow, blown sand, waterfalls) goes into
`lands/NAME/NAME.gd`: `extends Node3D`, `func _init(land: Land)`, and `func hour(now: Dictionary)` that hears every change of the hour. The land adds it by itself.
Before that comes `before(now)`, where weather may change the numbers of the hour (see `snow/snow.gd`). `land.fire(at, light)` lets a fire shine on everything.
Materials it takes from `land.mat("PAINT")` in its `_ready` get the hour's light like all others.

## Build and look

    pip install numpy pillow scipy numba scikit-image meshoptimizer==0.2.30a0 fast_simplification xatlas opencv-python-headless
    cd tools/art/lands && python3 -W ignore snow.py              # assets/lands/snow and green are not in git yet: build them once
    cd ../../../game && godot --headless --import .
    xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy --resolution 1280x720 res://tests/lands.tscn -- snow OUT_DIR \
        "hour 9.5; cam 11 +1.65 146 2 +16 40 64; shot a; hour 17; shot b"

`own NAME VALUE` sets a number of the land's own script. `walk SECONDS FROM TO HIGH`: along the land's way, from one metre of it to another. `reach FROM TO`: a fineness
that ends at FROM metres ends at TO, to see the same trees as shapes and as pictures from one spot. `lean LAND MUCH`, `cross LAND FROM_Z TO_Z`: see Borders.
`cost STEP`: looks ahead and to both sides every STEP metres of the way and tells the least, middle and most the views cost.
`missing STEP`: takes every view twice, once as the game sorts it and once with nothing left out, and says in how many something is gone (0 is right; pictures of the others lie in OUT_DIR). For
every change to `throng.gd` or `Land.reaches`.
`cam X Y Z TOX TOY TOZ FOV`: a height written `+1.65` counts from the ground, and that is a person's eye. `cart X Z DEG`, `horse X Z DEG`, `who KIND X Z DEG`
put something there to see how big it all is. `fire X Z [big]`, `weather SNOWING BLOWS` (where the land has weather), `fly SECONDS X Y Z TX TY TZ FOV [HOUR]` for films.
`tools/art/lands/see.sh` does all this in short: `build`, `look`, `film`, `seconds` (a film as one sheet, to go through it second by second). Every `shot` prints what the view costs (draws and triangles, and those in the water's mirror).

## How a land is made

Two tables of heights round (0, 0), rows are z and columns x, 1025 x 1025: `far` 4096 m wide (a point every 4 m) and `near` 512 m (every 0.5 m).
Player and camera belong into the near one. The sun is highest over -z, comes up over +x and goes down over -x, so a view along -z has light from the side.

1. `landkit`: `noise(p, long, seed, o, gain, lac, kind)` (soft, crest, lump), `rain` (valleys and ribs), `slide`, `curve`, `line_far` (ways, rivers), `carve` (closed shapes from a
   distance function), `nooks` (how open a corner lies), `thin_more` (fewer triangles), `strew` (places with room between them), `stamp` (trees into the table that throws shade).
2. `landbuild.Land(name)`: `.shape(name, v, n, t, paint, colours, uv, kind=)` one shape, `.ground(far, near, tol_far, tol_near)`, `.pictures(...)` what lies where, which way it faces and the
   shade of eight hours, `.crowd(name, feet, lods, until, size, yaw, ...)` many of a kind in up to three finenesses, `.save(near)`. `wall(...)`: a cliff as a table that stands on its side.
   `sprite(...)`, `clump(...)`: a tree's picture for far away. `.lone(name, where, lods, until)`: one big thing (a rock, an arch) that gets plainer further away.
3. `plants`: `snow_spruce`, `leafy_tree`, `green_spruce`, `Sheet` with `grass_tuft`, `flowers`, `leaf_clump` and so on. `clouds`: `puffs`, `horizon`, `drifting`.
4. `land.told`: `water` (its level), `veils` (clouds on a wall, spray), `spots` and `line` (named places, the way).

Shade: for every spot two pictures say how many metres high the shade stands there at each of eight hours, so grass, trees and people all know it and nothing is drawn twice.

## A look

`light`: factor on the sky's and the sun's light of the whole table. `grows`: how the haze grows. `mist_top`: how high mist lies. `near`, `near_sun`: light on what moves.
`blows` (uniform in light.gdshaderinc): loose snow or sand that streams over the ground; `blown_tint` in a ground paint is its colour.
`wind`: cloud shade on the ground (how dark, 1 / how wide, speed x, speed z). `sky`: numbers for `sky.gdshader` (`lights`: northern lights).
`paints`: for every paint the builder names, its shader and the shader's numbers. `which`: tiles by number, `tint`: a colour for each, `mirrored`: also seen in water.
`ground`: stuff 0 lies everywhere, 1 to 4 where the four channels of `lies` say so, 5 where it is steep. `rock`: 0, then 1 and 2 by corner colour g and b.
`hours`: air (what far things turn into), glow (towards the sun), top (overhead), cloud and under (its lit side and belly), up and down (light from the sky and from the ground),
sun (at night the moon), stars, far (metres until most is haze), mist.

Tiles: snow 0, crust 1, snowrock 2, greyrock 3, darkrock 4, needles 5, spruce 6, grass 7, meadow 8, mossrock 9, cliff 10, path 11, pebbles 12, redsand 13, palesand 14,
sandstone 15, ironstone 16, layers 17, gravel 18, palm 19, bark 20, crackmud 21, snowwood 22, wood 23 (the last two are drawn: a wood from far above).

## A roof of leaves

For a wood whose shade closes overhead (`rainforest`). Off for every land that says nothing about it, and then it costs one comparison. A land that wants it:

- draws a picture over its near ground (`roof.png`, 512 m like the near table): red, how open the leaves are where the sun comes through (small and sharp), green, how much sky the ground under it
  sees (the same, blurred over some metres);
- hands it to every paint as `roof`, together with `roof_is` (1, metres the roof hangs over the ground, how much of the sky's light is left under it, metres until most is haze there) and
  `roof_tint`, and tells them each picture how much sky the eye stands under (`eye_sky`). See `_ready` and `_process` in `rainforest/rainforest.gd`.

Then ground, rock, plants, pictures of trees and water get less and greener light under it, spots of sun that wander with the leaves, and air that is darker and thicker between the trunks than
outside. Own shaders ask `leafy(at, up)` for the sky, multiply it in with `under_leaves(sky)`, and end with `through_leaves(...)` instead of `through_air(...)`. `sun_free` knows the roof by itself.
In the shade one sees only by the sky's light: give the look a `light.x` of about 2, or the picture turns nearly black.

## Borders: how two lands meet

`tools/art/lands/border.py` is a bench for it: 200 m from the snow into dark spruces, over cold gravel. Look at it with `see.sh build border` and
`"hour 9.3; cam 0 +1.65 200 0 +1.65 100 66; walk 20 900 1200 1.9"`. What it showed:

- Light, air, sky and clouds: `land.lean("green", much)` turns them from this land's (0) into the neighbour's (1), at every hour. Nothing to prepare, it reads the other look. The air
  changes first. A country does this by itself, by where one stands (`light` in the builder). What only one land has (its falling snow, its wind) is its own script's: let it end by `land.leans_much` in `before(now)`.
- The light must follow the ground. The green valley's sun on white snow is far too bright: snow has to be gone before the light has turned by a third.
- Ground: one function `share(p)` says how much a spot belongs to the first land, never a straight line, and everything asks only that and its own noise. The ground table takes six stuffs
  (one everywhere, four by the picture, one where it is steep), so a border has room for two of each land and one that both have. Both must be in one pile of tiles.
- Plants: tree by tree, each one wholly the one or the other, later than the ground, fewest in the middle. The same shape in two or three states (under snow, thawing, green) costs nothing in building.
- Cost of the bench on eight squares: 134k to 218k triangles and 73 to 111 draws, and that is a thick wood of both lands' trees. Take plainer shapes where two lands stand in one view.

## Countries: many squares of land side by side, without a loading screen

`Land.of(NAME)` gives a `Country` (`country.gd`) if the builder made one, or else a plain `Land`. Both are used the same way. A country is made of squares of 512 m (`plot.gd`): the square (x, z)
goes from 512 x to 512 (x + 1). They come when one is 300 m from their edge (`come`) and go again at 430 m (`go`). One far land lies round them all and is always there: the ground to the horizon in
two finenesses, single trees up to 480 m, clumps of them beyond. Where a square is up, the far land makes room, in the same frame. The light is asked from a picture that says which land a place belongs to.

`tools/art/lands/country.py` builds one, and its first lines say how. `border.py` is the example: eight squares, two looks (`snow` and `border`), one way of 2 km through them.

    see.sh build border;  see.sh look border OUT "hour 9; cam 0 +1.65 200 0 +1.65 100 66; shot a"
    godot --headless -s res://tests/lands_walk.gd -- border 12 60       # walks the way: how long the land's work takes in every frame
    godot --headless -s res://tests/lands_trees.gd -- border            # and whether a tree is missing or there twice where pieces meet

Rules for a land that shall lie in one:

- Everything is asked at places of the whole land (metres), never at places of a square, and what grows somewhere comes from `sow`, which gives the same places whoever asks. So neighbours agree.
- The ground's edge is made plain by itself (`same_edge`), so neighbours whose heights agree there get the same points. A step of a few centimetres is enough for the ink to draw a thin dotted line over the
  ground. `Country.done` prints `STEP OF` when two squares do not agree.
- At a seam both squares must show the same stuffs in the same tints, whatever their looks are called. The tables go on for 128 points over the edge, so that shade and softness are right there, too.
- A paint with `everywhere = true` in the country's look is the far land's (`far`, `far_trees`), the same for every land. Its ground is only a colour with grain, made from what the squares show (`means()`).
- Own shaders ask `in_near(at.xz)` and `in_far(at.xz)` (light.gdshaderinc) where they are in the pictures. `NEAR_WIDE` and `FAR_WIDE` are only right for a land that lies alone.
- Trees near a square's far end need `ends=ENDS + 6` in their picture's crowd, or they stand there as single ones and as clumps.

What it costs (computer without a graphics card, never tried on a phone): reading runs beside the game. Putting up a square is 45 to 60 small steps, the longest of them about 1 ms, and at most `long` (1.5 ms)
of them in a frame. Sorting the crowds goes square by square. On a walk of 2 km at 12 to 24 m a second the land's own work was under 1.4 ms in half of all frames and under 2.9 ms in 99 of 100, the longest ones
4 to 6 ms, once 13. Drawn with software at 160 x 90, frames in which a square came took 51 ms instead of 46, and none of the longest ones was among them. Each square takes 15 MB of graphics memory and 6 MB besides, and there are up to 6 at once. On the disk it is 10 MB, so many squares need smaller tables one day.

Not there yet: water and its mirror, own scripts (falling snow, waterfalls), `lone` things and `wall`s in a square, and sounds. A square knows its ground, its shapes and its crowds.
For one land that stands alone `tests/lands_load.gd` measures how long it takes: 0.2 s of reading, then 35 to 50 ms at once.

## What a view may cost

Snow, looked at from the way over the lake: 130k to 150k triangles and 95 to 110 draws, and 30k to 36k and 24 more for the mirror. The weak phone has room for 200k and 300 for everything,
the kitchen too, so stay under that, and give every tree three finenesses: an offset of .02 m up to 9 m, .06 up to 24 m, .13 up to 46 m, then the picture.

## Traps

- Colours come out as they are written (no curve after them). The small picture's last step darkens a little, so a table that looks right on paper needs a `light` over 1.
- Pictures with something other than an opacity in their fourth channel need `process/fix_alpha_border=false`, or the other three are painted over where it is 0. `Land.picture` does that.
- A MultiMesh without colours gives rubbish as COLOR in this renderer. `throng.gd` always writes white ones.
- Triangles are seen against the clock from outside in the GLB. A flat sheet that is not there is probably the wrong way round.
- Never a smooth white cone with a point (it reads as a hood), a round lump on a neck (a head), or two beams, boughs or cracks that make a cross. Sparkles and flowers must not have four or five arms.
- The sky is drawn first (`render_priority = -100`), so clouds, spray and flakes with ALPHA stand before it. They need `depth_draw_never`, or they get ink lines.
- Something small and light on a dark ground (a star, a spark) must be a block of whole dots, see the stars in `sky.gdshader`. A round or tilted one comes out as five dots, a cross.
- Two nets of lines over each other (cracks, seams, dry mud) cross. Give each piece of the wide net a finer net of its own, see `net` in `water.gdshader`.
- A tree's shape and its far picture may be two crowds, but they must have the same `cell` and the same feet, or trees vanish where one ends and the other begins. `throng.gd` goes by the square
  on the map since every crowd says its `cell`: build a land anew that was built before that. Then compare shape and picture with `reach` at three hours: the picture is easily too dark.
- A `sprite` sheet is cut into cells of 128 dots. Anything else needs `cells = Vector2(ACROSS, DOWN)` in the look, or the trees far away lose their tops.
- Cards that go through each other in the middle are a cross when one looks down on them, and three of them are one too: the card in line with the eye is not seen, the other two are.
  `plants.side_of(i, cards, wide)` lets them meet at their ends, two like an open book, three like a triangle. `Land.shape(..., kind=True)` looks for it and prints `CROSS FROM ABOVE` (in a bush of many leaves that may be
  fine: look). `Land.save` turns every small plant whose builder gave no `yaw` until it crosses no neighbour, and prints how many still do. Neither knows what a shader lays out by itself, nor things that are not cards
  (a pole over the seats of a boat). So look straight down once at everything that lies or grows: `cam X +4 Z X +0 Z+.01 60; shot down`.
- `gone` (no ground inside a cliff): a triangle goes only when 28 places spread over it are hidden. Ask the rock itself what it covers, not its plan, and look straight down from 75 m for holes.
- A MultiMesh with no instances still counts its whole shape once, so `throng.gd` hides the empty ones. Numbers of triangles from before that are too high.
- A tree made too plain too early turns into a smooth cone. Look at every fineness at the distance where it begins.
- `strew(wide, ...)` with a width smaller than the table's used to pull everything towards the middle, up to 10 m at the rim, so plants stood on roads. Right since 2026-12-29: the tables are
  as wide as NEAR or FAR. A land built before that gets other places when it is built anew; `over=` with the old width keeps the old ones (snow.py does, because Hassan said yes to those pictures).
- How much room a crowd's square takes is worked out in `save` from the true size of its shapes: how thick it is and how tall, kept apart (`Land.reaches`). `throng.gd` leaves out what lies beyond the
  left, the right or the upper side of the picture. It sorts anew every `SLACK` metres one walks, and keeps that much more at the edges. A big thing used to vanish when its foot lay behind one's back; after that a ball round every foot drew half the wood behind one's back too.
  Tall trees with a bare trunk are cheaper as two crowds, trunks and crowns, with the same feet, `seed`, `until` and `cell`: beside one the crown is far above the picture (rainforest.py).
- Never change the text of a shared shader from a script (`code.replace(...)`): it fails without a word when that text changes. Plants without ink lines have a shader now, `shader = "fine"`,
  otherwise the same as `plant`.
- A shader line that begins with `else {` breaks this engine's include reader ("Unknown character #35"): write `} else {`.
- The haze of the air lies on unshaded paints of others, too: far storms, birds and dust need `fog_disabled`.
- A name of a class exists once in the whole game: `Crowd` was already taken, look with grep first.
- In `tools/art/place` there are modules called kit and build. Give new files here other names.

## The big map: whole lands side by side (test map)

`Realm` (lands/realm.gd) puts finished lands on one map without a loading screen. A land needs no change for it: everything it draws goes on counting from its own middle.

Here are the shared parts of it (`Realm`, `Stay`, `Border`, `LandEye`, the shaders, `world.py`). The map one can play, `lands/roam/`, with friends, `hands.py`, `pack.py` and `pack_world.gd` stand on branch claude/project-thread-43ozh0, with the lands that are not joined here yet, already made ready for it.

A land that stands alone looks as before (162 views of eight lands and the border, before and after: only rounding, and shadow edges in the desert and on the valley's walls, which used to lie up to half a dot of the shadow picture beside their place). `tests/lands_shift.tscn -- LAND OUT X Y Z` draws a land at home and far away on the map and compares. A ground paint now reads up to 12 pictures; phones promise 16, so four more at most.

- **Play it**: `godot res://lands/roam/roam.tscn`. WASD, mouse, Shift, E on and off the horse, F calls it, M map, T lets the hours run. Windows: preset "Windows map" (its own feature `roam` starts this scene and not the kitchen).
- **Build it** (after all lands are built with `LANDS_KEEP=~/.cache/world/keep`, landbuild.keep): `tools/art/lands/world.py plan` (heights, roads, `~/.cache/world/map.png`), `squares` (86 squares between the lands), `far` (far land, far trees, `clips`), then import. `world.py X_Z` builds one square. `PLAN` says which land lies where: that is the throwaway part.
- **Look at it**: `tests/world.tscn -- OUT "hour 15; at snow 0 100 0; shot a; road 3 200 0; shot b; walk 5 0 400 12"`. `walk` measures how long the frames take. `roam.tscn -- OUT "road 5 0; key W+Shift 10; shot a"` plays with real keys.
- `Stay` is a whole land in its square, put up bit by bit; `Border` a square between lands: its ground is drawn once per neighbour in that land's own paint, only where it owns the dots (`owners.png`), and its plants are the neighbours' plants. Its light is the mix of all lands with a share there (`Realm._feel`).
- **What a land does for it**
  - Places in a shader are `at` in the land's own count: `homely(MODEL_MATRIX)`, `CAMERA_POSITION_WORLD - land_at`, never the world's.
  - A script asks `land.eye()` for the camera, never `get_viewport().get_camera_3d()`.
  - Ground paints read faces with `on_faces(at.xz, wide)`, lies with `with_way(texture(lies, lying(at.xz, uv)), at.xz)`: beyond its square a land's own pattern goes on, folded, and the map's roads are laid into it.
  - What a script hands to a paint at the start is written down once by `tests/world_dress.tscn` (`assets/lands/world/dress.txt`): run it for a land whose script changed.
  - Rivers, walls and falls beyond the square are cut to where the land still owns the ground (`world.py clips`).
- `Solids` (lands/roam/solids.gd) makes trees, rocks, houses and bridges solid out of the drawn shapes, by the names of the crowds.
- **Before building**: the desert with `ALL_ROUND=1 python3 desert.py` (its great wall is thrown away at the back otherwise, and here one walks round it).
- **Give it away**: `tools/art/lands/pack.py` (rounds heights and places so they pack smaller), import, `godot --headless --export-debug "Windows map" build/map/TestMap.exe`, `godot --headless -s tests/pack_world.gd` (the squares, as World.pck beside the exe; two packs because one zip grew over 500 MB).
- **Before giving it away, play it with a real mouse**: `xvfb-run -s "-screen 0 1280x720x24" python3 tools/art/lands/hands.py OUT godot --audio-driver Dummy --resolution 1280x720 res://lands/roam/roam.tscn` (python-xlib, 1 minute, ten pictures). The words of the tests go past the mouse, so they never saw that a faded cover swallowed it.
- **Does the horse get through**: `roam.tscn -- OUT "follow N"` rides road N to its end and says where it got stuck and how long the frames took.
- **Friends**: `roam/band.gd` is to `core/net.gd` what a kitchen is, so the map is joined by the kitchen's own three doors (Wi-Fi, code, Steam); `Net.version` is `Band.NAME`: raise it when two versions can't meet. `fellow.gd` is a friend's body and horse, `slate.gd` the page behind Tab. Everybody loads the land for themselves; a leap loads it bit by bit (`Country.comes`), since a device that stands still for 6 s is cut off.
- Test it with several copies, each with its own HOME: `roam.tscn -- OUT "road 9 40; home; code; until 3; wait 5; who; shot a"` and `"home; visit CODE; until 3; wait 5; who"`. `friend ride 60 90 1 NAME` lets one go by before the camera, `follow N 0 Space` rides at full speed and tells how much of the land came too late.
- `tools/online/get.sh` before the export; five files then lie beside the exe and must travel along (tools/online/README.md).
- Trap: the renderer has one filter per picture. A picture read softly in one place and dot by dot in another needs `texelFetch` for the second, or every border has a gap a metre wide that nobody draws.
- Not in it: the camp and the village (their light is another one, look/night.gd, and they stand at their own heights), water in border squares, sounds of the lands.
