# The first real land: how the green forest gets built

Written 2027-01-02 by the director of the world system, for whoever builds it. **Hassan picked World 8 on 2027-01-02 13:30 UTC.** Camp, village, sun, weather and the jobs of the first three threads: `/mnt/project-files/world-system/first-forest/` (start with 0-read-this-first.md).

## What Hassan has said about it
- "i want the first place to be the current endless mode biome and feel / i dont want to give the good stuff at the start". So: quiet oak and beech wood, the camp and its stream, the village near by. No spectacular sights yet.
- "i want the world built that will make people who play the game go / DAMN THE DEV EVEN THOUGHT OF THAT".
- The bar for everything later is "the first final version of the first biome". No second biome before Hassan calls this one final.
- About the twenty test lands: "the world is so dull and only the pictures are good"; "they are not enough in quality and detail and enviroment and graphics"; "the far sillhoutes are place holders and when i get near it disappears". These are the three faults to beat.
- "zero clipping", no faces on living things, and the firm content rule of the project (no cross shapes, also not seen from above, no pork, alcohol, magic, statues).
- PC and console only, so no phone limits. The endless mode keeps its own small map for phones and is not touched.

## What is ready
| | where |
|---|---|
| Real ground, 6.6 x 6.6 km, a point every metre, round the forest's best spot | `/mnt/project-files/world-system/ground/land-<world>-<row>_<col>/`, how to read it: GROUND.md |
| Places for the camp and a cart's way through the land | `camp.json`, `camp.png`, `way.png` in the same folder |
| The 25 things one notices first, with numbers and hours | `/mnt/project-files/world-system/details/green-forest.md`; `steps/s9_ground.py` `on_made(folder)` puts them on that ground |
| Weather by month, day and hour at the spot | `python3 -m steps.s5_words WORLD LAT LON` |
| Round land, moving centre, far view without popping, a deep wood to the horizon | branch claude/project-thread-k60djc, `tools/world_test/README.md`. Copy what is needed |
| Shared tools for lands (squares, paints, plants) | `game/lands/README.md` on claude/project-thread-6esy0e and, newer, claude/project-thread-43ozh0 |
| Camp, pond, stream, village as they are in the game | `game/world/`, `game/village/`; notes bigger-map, roadside-camp, village in the project's memory |

## The order, with Hassan's judgement after each step
1. **Grey ride.** The ground of the chosen world in plain grey with plain trees, water level, the horse from `game/ride/`, round land and moving centre. Camp at its place, village as boxes. About 2 km2 that one can't leave by accident, the far land real behind it. Hassan rides and judges: distances, size, where one wants to go. The size of the whole world is fixed after this.
2. **Speed.** `world-tests/speed/SpeedTest.exe` on Hassan's PC before any real plant is made. It decides how many trees may be fine and how far the shade goes.
3. **Twenty metres at final quality.** One piece of wood, 20 x 20 m, as close as a player's eye gets: ground, roots, moss, dead wood, two kinds of tree with their own narrow shapes, light. Nothing wide before Hassan says this is the bar.
4. **The whole wood by rule**, from that one piece: trees by age and light, clearings, dead wood, pits and mounds, paths to water, the brook with pool and rush.
5. **Far view and air**: the wood from the hill, mist in the hollows, weather, the day.
6. **Places by hand**: camp, village, road, bridge, about 25 small places worth finding. Hassan decides what is there.
7. **Life and answers**: birds that fall silent, deer at the edge, mushrooms after rain, smoke that shows the weather, sounds.
8. **The honest test**: ride every road, stop at 20 random spots, show those and not the best views.

## What is not known or not good yet
- Frame rate on a real graphics card: unknown.
- The test's trees are pulled thin out of the farm meadow's. Own trees are the biggest single piece of work.
- The land tools let the sun stand in the north. World 8's forest lies in the northern half, so it has to stand in the south.
- Falling water and bare rock were not in the ground; brief 6 (first-forest/6-rocks-and-falling-water.md) adds them. Caves and overhangs are still missing.
- The village was built for its own small land: road, ravine and bridges have to find their place on the new ground, or the ground is shaped to them by hand.
- The map's top and bottom edge need pack ice put there by the game.

## How to split it
Hassan: "each stage and milestone is separate thread, so quality is maximum". Steps 1 and 3 can run side by side once the world is picked. Step 4 waits for 3, step 6 for 1.
