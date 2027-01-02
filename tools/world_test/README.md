# The planet trick and a very big map, tried out

A test for the great world, made in the night of 2027-01-01. **Nothing in here is part of the game.** Everything works on a copy of `game/` (the test map of claude/project-thread-43ozh0 with its two packs). Questions: can the land be drawn round, can far land come without popping, Forward+ or Compatibility, and does a map 300 km round work, also with friends.

## The answers
1. **Round: yes.** One line at the end of a vertex shader (`planet.gdshaderinc`): what is d metres away is drawn d²/2R lower, R = 47,746 m for 300 km. 1 km away that is 10 m, 4 km 168 m, 10 km 1,047 m. Ground, feet, physics and what friends send stay flat. Same triangles, same draws. Shadow maps (also those of the camp's and the village's own lamps and sun), a sea with waves and the sky go along.
2. **Far land that doesn't pop: yes**, if the change depends on the distance and never on the moment something was loaded. Our test map today: 14,541 of 230,400 dots change in one frame when the green valley arrives (a patch of 2,721 dots), and until then its cliffs are plain grey boxes. With `soft_lands.py` and `skyline.gd`: at most 195 single dots per 10 m, biggest patch 22, and the cliffs are the real ones from as far as one sees.
3. **Forward+ can look the same** (`forward.py`), but nothing here needs it, except a double precision engine. Its speed can't be measured without a graphics card.
4. **300 km round: yes, with a moving centre** and the official engine. Double precision works perfectly in Forward+ and not at all in Compatibility, needs an engine of our own, and Steam's and Epic's add-ons would have to be built anew.

5. **A deep wood to the horizon: yes**, see below. Nothing pops in it, and the trees take no room on the disk.

## Decided by the director, 2027-01-01
Round with R = 47,746 m. Moving centre with the official engine. Places as two doubles. Compatibility until Hassan's PC has been measured (`speed/`). This branch stays by itself and is not merged into the world system.

## Rules for the real world that come out of this
- A place on the map is two doubles (GDScript's own floats), x from 0 to 300,000 and round again. Engine places (Vector3) only ever count from the moving zero (`globe.gd`). It moves by whole 256 m once the player is 512 m from it, in one frame, 1 to 3 ms. In the camp it stays where it is while one cooks, so the cooking code need not know of it.
- Whoever remembers a place in a script variable has a `shifted(by)`. Guessing by the size of a number is not enough: a friend near the zero stood 256 m away for some frames.
- Friends send their zero (two numbers) and ordinary Vector3 from it.
- Patterns in shaders must repeat in whole parts of 300 km (7,500, 1,500, 300 m), or the edge of the map shows a seam.
- Distances and sides over the edge: `Globe.short_way`.
- Bend with `MAIN_CAM_INV_VIEW_MATRIX[3]`, never `CAMERA_POSITION_WORLD`: in a shadow pass that one is the sun's.
- A ground whose height comes from the vertex shader needs its NORMAL there too, or the sun's shadow covers it with stripes.
- Whatever gives way and what takes its place ask the same question with the same distance (`dotted`), so every dot shows exactly one of them.
- The order in which dots come and go is blue noise, 64 x 64 (`Globe.noise`). A table of 4 x 4 shows as a grid.
- On ground seen flatly the far one gives way 60 m later than the near one comes, or there are holes.
- **Great shapes do not come and go at all** (`skyline.gd`): walls, towers, mesas, waterfalls and the clouds on them, everything higher than 18 m, of every land stand from the beginning, the same shapes in the same paint. The engine draws them with fewer triangles far away. The green valley's walls: 8 meshes, 18,834 triangles, 5.4 MB of pictures. Nothing has to be baked and nothing can look different. The far land is cut out where such a wall stands.
- A name of a uniform must not be the name of a variable in an included function (`low`, `dots`): Compatibility takes it, Forward+ doesn't.
- The sky blends two lands. Where three meet, the second one's share has to be nothing before the third takes its place, or all clouds change in one frame (`leans_much` in `soft_lands.py`).
- Whoever widens the culling margin of things for the bend must never make the sky's smaller: it has 16,384 m, and with less it is left out from some places on.
- Every haze ends in exactly the colour of the sky behind it. Then no edge can show.

## Tools
Order, always on a copy: `forward.py`, `clash.py COPY fix`, `bend_lands.py`, `centre_lands.py`, `soft_lands.py`. Each says what it does at its top.
- `unpack.py` takes a pack apart. `real_lands.gd` looks at the real lands (`tests/planet.tscn`), `roam_words.txt` are words for riding tests (`globe`, `round`, `log`, `hold`, `on_the`).
- `pops.py` the popping meter: the camera stays, only who the land is drawn for goes on. What changes then is popping and nothing else.
- `bent_village.tscn` the camp and the village, flat or bent: `hour 10; cam X Y Z X Y Z FOV; round 300; shot NAME`.
- `noise.py` makes the blue noise.
- `tremble.gd` a hand, a board and tomatoes at any distance from zero. `together.py` compares where two players see each other.
- `disk.py` how much room a map takes.
- `speed/` one Windows file to double click (`pack.sh`): green valley, a wide view from a mountain over the wood, and deep in the wood, in Compatibility and then in Forward+. Shows the numbers big and writes `speed.txt` beside itself.
- `forest/` the deep wood, on the round world of `globe_world/`. Words at the top of `forest.gd`.
- `globe_world/` a whole world of 300 km from the heights of the real Earth, 150 lines of shader for the ground and nothing loaded while one goes: `pictures.py WORLD OUT`, then `globe_world.tscn`. Takes any world of tools/world.

## The deep wood (`forest/`)
435 trees a hectare, oak and beech, as far as one sees, everywhere. Four ways to draw a tree, and every change is one of single dots:

| | how far | what | in the picture, deep in the wood |
|---|---|---|---|
| fine | up to 22 m | the test map's own trees, about 5,000 triangles each | 77 trees, 408,000 triangles |
| plain | up to 90 m | their plainer shape, about 550 | 583 trees, 309,000 |
| picture | 1,000 m all, 2,200 m every 4th, 3,800 m every 16th, 6,000 m every 64th | two triangles that face the eye, 36 pictures (3 kinds, 4 sides, from 0, 25 and 50 degrees up) | 473,000 |
| roof | from 200 m on | the ground itself rises into the crowns, painted with the same trees seen from above | 0 |

| seen from | triangles | draws, Compatibility / Forward+ | and for the sun's shade |
|---|---|---|---|
| a mountain, over the crowns | 0.94 million | 714 / about 300 | 1.07 million |
| deep in the wood, with 1,230 ferns | 1.48 million | 812 / about 300 | 1.28 million |

- Popping, for one step of 1 m: over the crowns 1,225 dots, biggest patch **4**. Deep in the wood 2,555 dots, biggest patch **12**. The same wood with hard changes: patches of 1,267 and 502 dots.
- Which tree stands where is worked out of the number of its place (every 4 m, 7 of 10 taken), by the same sum in the shader and in the script. So a wood of any size takes nothing on the disk and nothing in memory. The card needs 196 MB for everything (Compatibility).
- Script: 0.3 ms a frame, and every 2 m once 6 ms for the squares and 3 ms for sorting the near trees. In the real world that has to be spread over several frames or done beside the game (a thread, or C++).
- The pictures and the roof are made at the start from the very same shapes, so they fit in colour (within 5 of 255 from band to band). Leaves that throw shade on each other have to be in them: what lies deeper in the crown is darker.
- Gaps in the crowns are one pattern along the sun's way, so light falls in spots on the ground without a single open tree.
- The shade is the dearest part, and it is there only up to 135 m. First thing to cut if a card is too slow: `full` (90 m), then shade from every second tree.
- The trees are the farm meadow's, made narrower by pulling them, so their leaves look drawn out. A real wood needs its own narrow trees. Dead wood, young trees and bushes are missing. Nobody has measured the speed yet.

## Numbers
Ground good enough for feet on all land of a 300 km world (15,000 km², if it has the Earth's share of land): 8 m steps 0.09 GB, 4 m 0.27 GB, 2 m 1.06 GB, 1 m 3.3 GB, packed. The finished squares of the test map take 13 MB a km², which would be 0.2 TB for everything: so the rule makes the land, and only what is changed by hand is stored.

Trembling, a hand that hangs still on the eye, dots that change per frame in its corner: near zero 203, 2 km out 244, 8 km 314, 32 km 713, 150 km 972. Forward+ double precision at 150 km: the same as at zero. Compatibility double precision at 150 km: 3,861, worse than before.

Two players with their own moving zeros, 24 m/s over the edge of the map, 60 frames a second, over a real connection on one machine: one sees the other 0.2 m behind the truth (as without any of this), and when a zero moves the error changes by at most 0.06 m.

Forward+ beside Compatibility after `forward.py`, mean difference of 255: desert 1.0, snow 2.7, canyon 2.1, meadow at night 5.7, green valley 11.2, rainforest's shafts of light weaker. What is see-through or added up needs tuning by hand.

## Faults of today's test map found on the way (branch claude/project-thread-43ozh0, mended only in the copy)
- `realm.gd`: far pieces shared by three lands copy their copies along and are drawn twice. Without that: 22 of 358 draws and 30,000 of 522,000 triangles fewer at one place in front of the green valley.
- `realm.gd`: where three lands meet and all have a like share, the third land's clouds take the second's place in one frame. Found by reading, not seen in a film.
- Two far lands lie at nearly the same height as the near one: see `clash.py`.

## What can't be judged here
No graphics card: no frame rate (that is what `speed/` is for), nothing about heat, drivers or stutter when shaders are first used. The Windows file has never run on real Windows. Here its Linux twin ran from start to end, both halves and the big numbers. The Windows file itself ran under Wine: the whole Compatibility half with the big screen and the text file, and all three places in Forward+ when started in that half directly. What was not seen on Windows is the one starting the other: under Wine 9 the second program fell over from a fault of Wine, and the screen then said "did not run", as it should. Nothing about VR. Friends were on one machine, without a real network's delays.

Films and pictures in the project's files have about 6 KB more than the ones made here: the folder adds a mark of origin to mp4 and png. The picture data is the same.
