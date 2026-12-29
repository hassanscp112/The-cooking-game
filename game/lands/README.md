# Open lands: what each kind of place looks like

One folder of tools, one builder and one look for each land. Nothing here knows about cooking, so the lands can be used for other games.

| What | Where |
|---|---|
| Builder of a land (Python, about 40 to 90 s) | `tools/art/lands/NAME.py`, writes `game/assets/lands/NAME/` |
| Its colours, stuffs and hours | `game/lands/looks/NAME.gd` (no building needed after a change) |
| Pictures of it | `game/tests/lands.tscn` |
| Shared: the game's side | `game/lands/*.gd, *.gdshader` |
| Shared: the tools | `tools/art/lands/landkit.py, landbuild.py, plants.py, clouds.py, tiles.py` |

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

## What a view may cost

Snow, looked at from the way over the lake: about 190k triangles and 120 draws, and 65k and 40 more for the mirror. The weak phone has room for 200k and 300 for everything,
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
- A tree made too plain too early turns into a smooth cone. Look at every fineness at the distance where it begins.
- A name of a class exists once in the whole game: `Crowd` was already taken, look with grep first.
- In `tools/art/place` there are modules called kit and build. Give new files here other names.
