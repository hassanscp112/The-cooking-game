# The world system

Makes a whole world the way nature makes one: continents, mountains, heat, wind, water, rivers, soil, life. It lies outside the game; nothing here runs in it. Hassan's plan, ten steps: https://claude.ai/artifact/RYViJbemQ37dLMt1CqkisF . The thread "Create the great world and lore" directs, joins and answers questions; each step has a thread of its own. What each step has to do: `STAGES.md`.

## What it is for
Hassan wants a world of their own, made entirely of real scenes and biomes, with a water cycle as true as the Earth's, in which no two lands lie side by side that don't in nature. Few and very wide lands (many small patches on one island "feels like a fortnite map"). Players should say "damn, the dev even thought of that".

So every step is a law of nature and not a drawing, and **every step is proven on the real Earth**: given the Earth's mountains it has to find the Sahara, the Amazon and Siberia by itself.

## Files
- `world.py`: the grids, all layers with their units (`LAYERS`), reading and writing them. Read it first.
- `steps/sN_name.py`: one step, one file (helpers beside it: `sN_*.py`). It has `run(w)`, reads layers of steps before it with `w.get`, writes its own with `w.put`. It never writes a layer of another step.
- `score.py`: how near we are to the Earth. `look.py`: pictures of layers. `run.py`: the whole system, one world. `places.json`: 60 places and 23 rivers to check.
- `earth.py`: how the real data was made.

Data: `/mnt/project-files/world-system/worlds/` (`WORLDS`). `earth/real/`: height, land, biome, realm, temp, rain, rain_rough, air, wind, wind_up, pressure, storms, sst, ice, evap, snow, crust, crust_age (sea floor only), thick. `early2/`, `early3/`, `early5/`: first worlds of our own, continents only so far, throwaway, good for testing. `mirror/`: the Earth with east and west exchanged, height and land only. What you make lands in `~/.cache/worlds` (`WORLDS_MINE`), never in the shared folder: the director puts finished layers there.

## Working on one step
`w = World('earth', use='real')` gives you the measured Earth for everything before your step, so nobody waits for anybody. Where nothing was measured (rock, soil), use the newest version of that step or a plain guess, and say so.

1. Look up how nature and science do it (web search), choose a way, write it down in ten lines at the head of your file.
2. Build it, look at pictures of it beside the real Earth, measure with `score.py`, improve. Several rounds.
3. Check it on worlds it doesn't know: `mirror` (deserts must change sides, the wind doesn't), a sea without land, one square continent. Nothing may break, and you must be able to explain every result.
4. Hand over: your branch, the numbers, one picture ours beside real, what is still wrong and why.

## Rules
- **Tune on the west (the Americas), then look at the east.** Report both. No number for a single place, no "if the longitude is"; the system has to work on a map nobody has seen.
- Few knobs, each with a meaning and a unit. Put them together at the head of the file.
- All lengths are the Earth's. Heights in metres, 40,000 km round. Only at the very end the world shrinks to 300 km round and heights to about 1 : 8.
- Air and sea live on a globe (`w.cell()` of the Earth). Our own worlds are flat maps with square cells everywhere, so rivers, distances and areas go by `w.cell()`, `w.area()`, which know the difference.
- East and west meet. North and south end in ice.
- The same world twice gives the same result: every chance comes out of a seed.
- A step may take up to about 5 minutes on 4 cores, the winds up to 30. Python with numpy, scipy, numba, pillow. Anything else goes into `requirements.txt` with the reason.
- The code of this folder needs no other part of the game and no other part needs it.
- Firm rule of the whole game: no magic, no cross shapes, nothing else on the list in the project's notes.

## Branches
Start from `claude/project-thread-f31gnt`, work on your own branch, change only your own step's files. Need a change in `world.py` or a new layer? Ask the director, with the reason. When it is good, push and tell the director's thread: branch, commit, numbers, picture.

## Looking at a whole world
- `python3 paint.py NAME OUT.png [real|ours]`: the world as one sees it from space, 4096 x 2048, 40 s.
- `python3 globe.py MAP.png OUT.mp4 [seconds]`: the same picture as a turning planet.
- `python3 first.py NAME [real|ours]`: where the green forest of the endless mode belongs, and what lies around it in kilometres and hours of riding in the game. On the real Earth it picks the foot of the Carpathians, Burgundy and Ohio.
