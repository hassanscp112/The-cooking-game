# The stages

Which layers a step makes and their units: `LAYERS` in `world.py`. "Proof" is what you show at the end.

## Shape the continents and oceans: `steps/s1_continents.py`
Makes plate, crust, crust_age, edge, push, base, thick, torn, hot, place and `plates.json` (motions, hot spots, list of continents). Needs nothing.
- Plates on a globe that drift and turn over hundreds of millions of years: they collide, dive under each other, tear apart. Continents get their outlines out of that history (torn coasts that fit each other, bays, peninsulas, arcs of islands, inland seas), never out of round noise. Ocean floor by its age: ridges, deep plains, trenches, shelves. Chains of islands over hot spots.
- **Five continents, two more kept for later** (`place` 11 and 12: real land for heat and wind, but the player will find only sea there until Hassan opens them), and islands, among them one lonely dry one far out, a place for something like Socotra. Open sea all the way round somewhere, so that the map's edge lies in water. Continents must lie in different climates: at least one wide belt of land between 35 and 60 degrees (the first land, Hassan's green forest), one across the equator, one in the dry belt.
- Each run has a seed. Hassan will choose between several worlds, so make ten that are really different and all good. Ours must not look like the Earth.
- Proof: sizes, coast lengths and share of land and shelf beside the Earth's numbers; ten worlds on one sheet.

## Raise the mountains and set the rocks: `steps/s2_mountains.py`
Makes raw, uplift, rock, hard, volcano. Needs step 1: above all thick, edge, push, torn and hot, which hold the played-out history.
- Few and long ranges where plates meet, with plateaus behind them, foothills and a basin in front; old round mountains inside the continents where older collisions were; volcanoes in chains above diving plates and over hot spots; rift valleys. Rock by history: granite hearts, folded belts, limestone from old shallow seas, sandstone and clay in basins, basalt fields, salt.
- Proof: height curve of the whole world beside the Earth's, lengths and widths of ranges beside the Andes, Alps and Urals.

## Work out heat, seasons and sea currents: `steps/s3_heat.py`
Makes sst, ice, current, tide; `sun(lat, month)` (daily mean sunlight, length of the day), and `sky.json` for the game: how high sun, moon and stars stand for every latitude and season. Needs height, land, wind (test: the real ones).
- A heat balance with seasons: sun, reflection (snow and ice), heat stored in the sea and in the ground, heat carried by air and sea. Currents out of the wind and the shape of the basins: warm ones along the east sides of continents and across to the far north-west coasts, cold ones along the west sides with cold water welling up. Sea ice. Tides from the depth and the shape of bays.
- It also has to run before there is any wind (first round): then with a simple wind by latitude.
- Proof: sst and ice against the real ones by month; the warm water off Norway and the cold off Peru and Namibia come out by themselves.

## Make the winds blow: `steps/s4_wind.py`
Makes wind, wind_up, pressure, air, rain_rough, storms. Needs height, land, sst, ice (test: the real ones).
- First choice: a real weather model instead of rules of thumb. The open JAX-GCM (`pip install jcm`, Apache licence) with its SPEEDY physics runs on a CPU and takes any land and mountains. It needs `jax==0.10.2 jaxlib==0.10.2 flax==0.12.10`; its T30 and T63 data of the Earth are inside the package, the rest it would fetch from huggingface.co, which our network doesn't allow. Mean of several years after one or two to settle. Land surface (reflection, wetness, snow) must come out of our layers and not out of the Earth's files, or it won't work on our worlds. Notes of the first try: `/mnt/project-files/world-system/notes/wind.md`.
- Keep a light way of your own in the same file (pressure from heat, wind from pressure and turning), for quick looks and as a check.
- Proof: wind, pressure and air against the real ones by month; the monsoon turns round over India, trade winds and westerlies lie where they should.

## Run the water cycle: `steps/s5_water.py`
Makes temp, rain, snow, evap, wet, runoff. Needs wind, wind_up, storms, air, rain_rough, sst, ice, height, land (test: the real ones; never use the real rain_rough as the answer, it is only there for the joining).
- The sea evaporates, the wind carries the water, it falls where air rises: at the meeting of winds, in storms, on slopes against the wind; behind the mountains it is dry. Forests give water back, so it gets far inland. Snow lies and melts, the ground fills and dries. Every drop is counted: what falls is what rose.
- Fine detail from the mountains on grid f: that is what makes rain shadows, wet slopes and dry valleys.
- Proof: rain and temp against the real ones, year and month, and the 60 places. The water balance closes.

## Give every land its weather: `steps/s5_weather.py`
Makes fog, thunder, dust, blizzard, cyclone, monsoon and `weather.json`: for every kind of land and month the sky, clouds, wind, rain and how a day goes, in words the game can play. Needs the winds and the water cycle.
- Each with its own reason: fog where warm air lies over cold water and in valleys on clear nights, sandstorms on dry loose ground in strong wind, thunder where wet ground is heated, and so on.
- Proof: against what is known (fog of Namibia and Newfoundland, thunder of the Congo, dust of the Sahara and Iraq, snowstorms of the steppe).

## Carve rivers, valleys and coasts: `steps/s6_rivers.py`
Makes height, land, flow, down, lake, glacier, sediment, form, shore, deep_water. Needs raw, uplift, hard, rock, temp, rain, evap, runoff (test: the real height, rain and temp; for the carving itself: a made-up raw range, because the real height is carved already).
- Rivers cut by how much water they carry, how steep they fall and how hard the rock is. Valleys join like a tree, mountains get real ridges, plains fill, deltas grow into the sea. Ice where it is cold enough: round valleys, fjords, lakes. Wind: dunes in dry basins. Lakes without a way out turn salt. Limestone: caves, sinkholes, stone towers. Coasts: cliffs, beaches, mud. Water under the ground, springs and oases.
- Proof: on the real Earth the 23 rivers of `places.json` run where they run and carry what they carry; on a raw range the network has the known numbers of real rivers (Hack, slope against area), and it looks real.

## Lay the soil and the slopes: `steps/s7_soil.py`
Makes soil, fertile, and functions the game's tools can ask for any single spot: how sunny, damp, warm, windy and deep the ground is, out of slope, side, height, distance to water. Needs rock, sediment, temp, rain, form, volcano.
- Proof: black earth of Ukraine, red earth of the tropics, podsol under northern pines, rich soil at volcanoes and rivers; sunny and shady side of one valley.

## Place the biomes and their life: `steps/s8_life.py`
Makes biome, realm, kind, and `life.json`: plants, animals and food of every biome in every realm, and the ways animals take through the year. Needs temp, rain, evap, wet, snow, soil, form, height, flow (test: the real ones).
- Biomes out of heat, cold, water and dry season, in the way ecologists do it, learned on the west and tested on the east. Then `kind`: our own lands (the 20 in `tools/art/lands`, notes in `/channel_private/biome-list.md`), rock lands by rock and form. Small wild spots are smoothed into wide lands, but a border keeps its natural reason.
- No neighbours that don't exist in nature: the measured table is in `/channel_private/real-biomes.md`.
- Life differs between lands that were long apart, as it does between Africa and South America. Food follows nature (no pork, no alcohol).
- Proof: biome map beside the real one, share right at the spot and within 300 km, east and west.

## Write the small details as rules: `steps/s9_details.py`
Makes `details.json` and functions: what is true at one spot at one hour. Moss on the damp side, mist in hollows, mushrooms after rain, animal paths to water, deer line on the trees, young forest after fire. Each with its source, the conditions, and how one sees it. Needs soil and slopes, biomes and life.

## People: later
Villages by water, fields, roads through passes, countries, stories. Hassan's own, with the director.
