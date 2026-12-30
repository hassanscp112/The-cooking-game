# The green flower hills (`bloom`)

Soft round hills, one behind the other, whole hillsides red, white, yellow and blue with wild flowers. Looked at from: spring in the hills of Iraqi Kurdistan, with snow still on the far mountains.
Only how a place looks: no name, no story, no map. The tools all lands share: [../README.md](../README.md).

**What tells it from its neighbours:** no hedges, no fields and no walls (farm meadow), no cliffs (green valley), no plain (steppe). Only hills, flowers, single trees and wind.

## What stands where (metres; -z north, +x east)

| Place | Where | What |
|---|---|---|
| The way | from (63, 256) to (-8, -255), 548 m | on the valley floor between the hills, nowhere steeper than 8 in 100: the cart can drive all of it |
| Camp | (-1, 80) | level short grass, room for the kitchen, beside the spring |
| Spring | (-14, 101) | a clear round pool with stones and irises |
| Old tree | (-50, -14), on a hill 34 m high | an old pear tree in blossom with a swing (`spots.swing`), on the highest hill; a foot path (`told.foot`) goes up to it from the way |
| Fennel hollow | (-58, 95) | giant fennel, taller than a man |

## Files

| What | Where |
|---|---|
| Hills, way, which flowers cover which hillside (`HAND`, `WAY`, `drifts`) | `tools/art/lands/bloom_hills.py` |
| Plants, trees, stones, swing, far mountains, and every flower's picture | `tools/art/lands/bloom_things.py` |
| Clouds | `tools/art/lands/bloom_sky.py` (after the farm meadow's) |
| Puts it all together | `tools/art/lands/bloom.py` |
| Colours, light and air for every hour | `game/lands/looks/bloom.gd` |
| Grass and flowers near the eye, wind, what flutters, sounds | `bloom.gd` and the shaders here |

Build: `tools/art/lands/see.sh build bloom`, 30 to 100 s (finished parts are kept in `/tmp/lands_bloom`), 17 MB, not in git. Scans, all CC0: `cc0/scans-lands` and `cc0/scans` (Ground037, grass_path_2, farm_soil,
worn_rock_natural_01, mossy_rock, gray_rocks, bark_dark-rough); the turf is drawn. Everything that grows is drawn by the builder, no bought or found plant.

## Settings while it runs

- `land.own.wind` 0 to 1.2: how hard it blows (0.6 usual). Gusts run over grass, trees and pool as one wave.
- `land.own.awake` 0 shut, 1 open, -1 as the hour says. Poppies, tulips and chamomile shut from 18.2 to 19.8 and open from 6.3 to 8.6; in the evening pale night flowers open where the yellow ones stood. White moths fly then instead of butterflies.

## How the flowers work, and how to use them in another land

One small picture for the whole land (`bloom_near.png`, `bloom_far.png`) says how much red, yellow, white and blue covers a spot. Three things read it, so they always agree:
1. `carpet.gdshader`: real cards of grass and flowers that go with the eye up to 80 m, two draws for any number of plants. Which pictures belong to a colour: `opened`, `closed`, `sizes` in `bloom.gd`.
2. `ground.gdshader` with `flowers.gdshaderinc`: farther off the ground itself has dots of colour, always as big as a dot of the picture, that melt into the colour of the whole hillside.
3. `small.gdshader`: butterflies go where flowers are.

To have flowers elsewhere: write such a picture in the builder (`drifts()` shows how: big drifts, clumps, a sprinkle), use the two paints and copy the part of `bloom.gd` that makes the carpets.
Also good for others: `blossom.gdshader` (trees in blossom, drawn after the ink lines), `mountains()` (snowy range on the horizon), `old_blossom()` and `swing()`, `pool.gdshader` (still water without a second drawing).

## At its edges

Heights at the rim (middle half): north 30 to 41 m, south 5 to 29, west 11 to 28, east 23 to 32. The way leaves level at both ends (1.5 m in the south, 25 m in the north).
- To the **farm meadow**: the same mild grass; let the yellow and white flowers go on into its hay meadow, and the hedges begin.
- To the **sunny dry hills**: flowers end first, then the grass turns dry, then oaks give way to olives. The oaks here can stand on both sides.
- To the **mountains**: hills grow higher, blossom trees end, thorn bushes and stones go on.
None of these is built yet.

## Load

Along the way (`cost 60`, 27 views, water included): 63,000 / 78,000 / 106,000 triangles and 32 / 65 / 100 draws, least / middle / most; the most at (39, 148). Heaviest found off the way: the fennel hollow, 119,000. `missing 60` finds nothing missing in 36 views. With cart, horse, a traveler and a fire at the camp: 135,000.
Counted on a computer without a graphics card. Never tried on a real phone, a graphics card or in VR.

## Take care

- Flowers are discs, cups, balls, spikes and clouds of dots. Never draw four or five petals: from afar that is a cross.
- `rnd()` of `light.gdshaderinc` is a pattern for soft fades. Flowers laid out with it stand in rows; `speck()` does not.
- Black ink lines round a thousand small cards make a dark tree: blossom, hawthorn, fennel and all grass are drawn after the ink (`AFTER_INK`, `render_priority` 109 to 111).
- Yellow and white get loud quickly. Their colours are on purpose duller than in a photo.
- Clouds: look at the whole sky after changing the seed. A near heap over a far one was a mushroom of smoke, one with a dark hollow a mouth (taken out by hand in `heaps()`).
- Crown imperials, the hanging bells of these hills, were tried three times and looked like bunches of carrots. They are out.
- No beehives: a stack of clay tubes looks like barrels.

## Missing

Walking into things, borders, rain, squares for the big map (the way, pool, swing and `bloom.gd` would have to learn them). Nobody has listened to the sounds yet; they are the game's own recordings of wind, birds and crickets.
