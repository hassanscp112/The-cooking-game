# The green valley

Looked at from: the valley of Lauterbrunnen in Switzerland. Only a look, not a place on the map. How lands work in general: `../README.md`.

    tools/art/lands/see.sh build green        # about 45 s, writes assets/lands/green (in git as of 2026-12-29; commit it only when the look is settled, it is 26 MB each time)
    tools/art/lands/see.sh look green OUT "hour 10; cam -50 +1.65 228 40 +22 -150 62; shot a"

| What | Where |
|---|---|
| Land, river, way, falls, trees, stones: where everything stands | `tools/art/lands/green.py` |
| Cliffs that break into slabs, chutes behind the falls | `tools/art/lands/green_rock.py` |
| Trees that grow towards the light, bushes, grass and flower pictures | `tools/art/lands/green_plants.py` (keeps finished plants in `~/.cache/lands`) |
| Colours, air and light for every hour | `../looks/green.gd` |
| High grass round the eye, no ink on leaves | `green.gd`, `sward.gdshader`, `leaf.gdshader` |
| Water | `river.gdshader` (also the brook), `fall.gdshader`, `../veil.gdshader` (clouds and spray) |

## Good to know
- The grass is three rings of pieces that go with the eye. How high it stands and what flowers comes from `sward.png` (r height, g yellow, b white, a violet). It and the feet stand on `heights.bin`, so the ground's triangles in the meadow may lie at most .12 m off it (`near_tol`), or the grass is buried.
- The river has no second drawing for its mirror: the shader works out where walls, wood and sky would be. That saves half the load. A cart on the bank is not in it.
- Leaves and grass write 7 into the stencil and the ink leaves them out. A new plant with fine leaves needs the same line.
- Clouds hang 90 m before their wall and face the eye fully. Lying in the wall every groove cuts them, upright they become streaks from below.
- Trees are whole until about 60 m, then pictures. Both are one crowd (`[whole, plainer, 'sprite']`): in two crowds the squares differ and a tree is gone for some metres in between. `tall` in places.json says how big each kind's picture is. Where the picture takes over it has the whole tree's light (`close` in `tree.gdshader`). Boulders and laid walls have three finenesses.
- The ground under a crown counts as open to the sky in the shared pictures, which gives pale rings under trees that stand alone; `under_` in green.py darkens it.
- White flowers are tufts on rays (`parsley`). The shared umbel becomes a white bar in the small picture.

## Edges
The valley is open to +z: there the walls sink to hills, the river and the way go out level and the ground is mild grass. To -z it ends at the high mountains. Nothing about sun, air or weather is fixed in the shaders, it all comes from the look's hours.
The fine land (high grass, near trees) is 512 m round the middle, beyond it is the simple far land.

## Load
Counted with the test scene at 1280x720, small picture 640x360: 58 to 77 draws and 102,000 to 140,000 triangles in the views looked at. Cart, horse and a traveler add about 6 draws and 10,000. Never tried on a real phone or graphics card. No sounds yet.
