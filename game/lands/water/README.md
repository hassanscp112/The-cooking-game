# The shared water

One set of waves for everything: what one sees, what floats, what flies over it, what sprays. It knows no land, so an ocean, a lake or a bay can use it. The open sea (`lands/ocean/`) is the bench on which it was made.

## Try it
- `godot res://lands/ocean/try.tscn`: stand in the boat; W S A D, mouse, 1 to 5 from calm to storm, T hours, C from outside. Windows: preset "Windows sea" (its own feature `sea`).
- `tools/art/lands/water.sh look OUT "sea 14; hour 10; eye 0 0 3 100 -40 64; shot a"` and `film OUT NAME "...; drift 8"`; all words: `tests/waters.gd`. `LAND=name` for another land that has an `own.sea`.
- Build the bench: `tools/art/lands/ocean.py` (25 s), then import.

## Use it in a land
1. In the look: `open = {shader = "res://lands/water/open.gdshader", cells = 128, finest = 0.4, rings = 8}`.
2. In the land's own script: `sea = OpenSea.new(land); add_child(sea)`, then `sea.waves.wind = 9.0`, `sea.waves.from = 250.0`, `sea.waves.settle()` once.
3. Anything else that must ride on it: `sea.waves.feed(material)` and `#include "waves.gdshaderinc"` in its shader (`carried`, `facing`, `squeezed`), or in a script `sea.waves.height(Vector2(x, z))`, `breaking(...)`, `Floater` for things that float.

| File | What |
|---|---|
| `waves.gd`, `waves.gdshaderinc` | the waves, out of the wind; the same numbers for scripts and shaders |
| `sheet.gdshaderinc` | how water looks: mirror, body, light through crests, foam, glitter, rain rings, lamp light, weed, sea fire, wake, dry hulls |
| `open.gdshader`, `open_sea.gd` | the sheet to the horizon, finer near the eye |
| `floater.gd`, `afloat.gdshader` | boats, logs: how they ride and how they look |
| `stir.gd`, `stir.gdshader(inc)` | water that answers: bow waves, rings and foam that run on by themselves, 64 m round the eye |
| `skyglass.gd` | the real sky and its clouds, kept small, for the water to mirror |
| `below.gdshader` | what lies under the water, seen through it: hulls, fish, a whale; at night it glows |
| `mirrored.gdshader` | what stands in calm water, upside down in it |
| `spume.gdshader`, `downpour.gdshader` | spray and smoke off the crests, rain |
| `sound/` | wind, waves, bow, wood: CC0 recordings |

4. Something touches the water (a wader, an oar, a stone): `sea.stir.touch(key, still, way, half_long, half_wide, deep)` every frame, `deep` 0 when it leaves. `OpenSea` does it for its `hulls`. At most 6 at once.
5. Clouds of your own that should lie in the water: `sea.glass.shows(node)`.
6. Something under water: the same mesh with a material of `below.gdshader`, priority 5, and every frame `clock`, `level` (height of the water there), `glimmer`. What sticks out of the water must write 2 into the stencil as `afloat.gdshader` does, or what lies under the water is drawn over it. For the mirror image the same with `mirrored.gdshader` and `calm`. `ocean.gd` `_under` shows both.

## Numbers to turn
- `painted` (sheet): 1 laid on in clear tones with brush marks, 0 smooth. `curls` (open.gdshader): how far a crest runs ahead before it falls.
- `Stir.FAST`: how fast rings run. `swallows`, `hides` (below): how clear the water is; clear shallows need about a third.
- `waves.fetch`: metres of open water before the wind. 100 000 open sea, 5 000 a lake, 500 a pond: the waves get shorter and lower by themselves.
- `waves.swell`, `swell_long`, `swell_from`: old waves from far away. 0 for lakes and rivers.
- `gather`: how sharp the crests are. `ANSWER`: seconds until the sea has followed a new wind (25; real seas take hours).
- In the paint `open`: `deep`, `through`, `airy` for the colour of the water, `froth`, `ripples`, `weed`, `glimmer`, `raining`.

## How it works
- 48 waves from 330 m to 2.4 m, four of them old swell. How high each is comes from the measured JONSWAP spectrum. Turned up by up to 1.75 in a storm, because a picture of 360 lines swallows a lot. When the wind changes the heights change, never the lengths, so nothing jumps. A wave that must turn dies down and rises again on its new way.
- A bit of water does not travel, it goes round in circles. So `p`, where it lies in still water, names it for ever, and foam needs no memory: `squeezed(p, ago)` works out whether that very bit was breaking so many seconds ago.
- How much of the sea is white follows Monahan and O'Muircheartaigh (1980): 3.84e-6 · U^3.41.
- The sheet leaves out waves too short for its cells; what is left out makes the mirror rougher instead.
- `stir` is two pictures of 256 dots with signed numbers that work each other out, two steps for each picture one sees. `skyglass` is a third small view that sees only the sky.
- What lies under the water is drawn after it, without asking for depth, but only where the stencil says water; how much water lies before it comes out of the depth picture.
- No compute shaders: it runs in the Compatibility renderer the game uses.

## Not there yet
- Shallow water: waves do not grow slower, turn or break towards a shore. That belongs to the coasts; `lands/sea/` has the older sea with breakers, made for looking from the shore.
- The eye under the water. Water that flows (rivers): there `p` would have to travel.
- Not measured on a real graphics card, not tried in Forward+ or VR, nor inside the big map (`Realm`). Load of the bench: about 224 000 triangles, 48 draws, and two small extra views.
- `stir` knows no walls and no shore: rings run through them.

## Sources
JONSWAP: Hasselmann et al. 1973; the use for pictures: Horvath, "Empirical directional wave spectra for computer graphics" (2015). Foam: Monahan and O'Muircheartaigh 1980. How each strength of wind looks: the Beaufort scale, weather.gov/mfl/beaufort.
