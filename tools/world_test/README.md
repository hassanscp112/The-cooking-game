# The planet trick and a very big map, tried out

A test for the great world, made in the night of 2027-01-01. **Nothing in here is part of the game.** Everything works on a copy of `game/` (the test map of claude/project-thread-43ozh0 with its two packs). Questions: can the land be drawn round, can far land come without popping, Forward+ or Compatibility, and does a map 300 km round work, also with friends.

## The answers
1. **Round: yes.** One line at the end of a vertex shader (`planet.gdshaderinc`): what is d metres away is drawn d²/2R lower, R = 47,746 m for 300 km. 1 km away that is 10 m, 4 km 168 m, 10 km 1,047 m. Ground, feet, physics and what friends send stay flat. Same triangles, same draws. Shadow maps (also those of the camp's and the village's own lamps and sun), a sea with waves and the sky go along.
2. **Far land that doesn't pop: yes**, if the change depends on the distance and never on the moment something was loaded. Our test map today: 14,541 of 230,400 dots change in one frame when the green valley arrives (a patch of 2,721 dots). With `soft_lands.py`, while ground and trees come: at most 232 single dots per 10 m, biggest patch 8. While the walls come (115 m of way): at most 5,457 dots per 10 m, biggest patch 22. So nothing jumps, but for those seconds the walls look finely meshed.
3. **Forward+ can look the same** (`forward.py`), but nothing here needs it, except a double precision engine. Its speed can't be measured without a graphics card.
4. **300 km round: yes, with a moving centre** and the official engine. Double precision works perfectly in Forward+ and not at all in Compatibility, needs an engine of our own, and Steam's and Epic's add-ons would have to be built anew.

## Rules for the real world that come out of this
- A place on the map is two doubles (GDScript's own floats), x from 0 to 300,000 and round again. Engine places (Vector3) only ever count from the moving zero (`globe.gd`). It moves by whole 256 m once the player is 512 m from it, in one frame, 1 to 3 ms. In the camp it stays where it is while one cooks, so the cooking code need not know of it.
- Whoever remembers a place in a script variable has a `shifted(by)`. Guessing by the size of a number is not enough: a friend near the zero stood 256 m away for some frames.
- Friends send their zero (two numbers) and ordinary Vector3 from it.
- Patterns in shaders must repeat in whole parts of 300 km (7,500, 1,500, 300 m), or the edge of the map shows a seam.
- Distances and sides over the edge: `Globe.short_way`.
- Bend with `MAIN_CAM_INV_VIEW_MATRIX[3]`, never `CAMERA_POSITION_WORLD`: in a shadow pass that one is the sun's.
- A ground whose height comes from the vertex shader needs its NORMAL there too, or the sun's shadow covers it with stripes.
- Whatever gives way and what takes its place ask the same question with the same distance (`dotted`), so every dot shows exactly one of them.
- Each land needs a far shape of its walls and rocks that looks like them (colour and streaks of the real wall, painted onto the far land). Today plain grey slopes stand there until the whole land is loaded, and that is the last big change one still sees.
- The sky blends two lands. Where three meet, the second one's share has to be nothing before the third takes its place, or all clouds change in one frame (`leans_much` in `soft_lands.py`).
- Whoever widens the culling margin of things for the bend must never make the sky's smaller: it has 16,384 m, and with less it is left out from some places on.
- Every haze ends in exactly the colour of the sky behind it. Then no edge can show.

## Tools
Order, always on a copy: `forward.py`, `clash.py COPY fix`, `bend_lands.py`, `centre_lands.py`, `soft_lands.py`. Each says what it does at its top.
- `unpack.py` takes a pack apart. `real_lands.gd` looks at the real lands (`tests/planet.tscn`), `roam_words.txt` are words for riding tests (`globe`, `round`, `log`, `hold`, `on_the`).
- `pops.py` the popping meter: the camera stays, only who the land is drawn for goes on. What changes then is popping and nothing else.
- `bent_village.tscn` the camp and the village, flat or bent: `hour 10; cam X Y Z X Y Z FOV; round 300; shot NAME`.
- `tremble.gd` a hand, a board and tomatoes at any distance from zero. `together.py` compares where two players see each other.
- `disk.py` how much room a map takes.
- `speed/` a small Windows program (`pack.sh`) that measures the round world and four lands on a real graphics card, in Compatibility and then in Forward+, and writes `speed.txt`.
- `globe_world/` a whole world of 300 km from the heights of the real Earth, 150 lines of shader for the ground and nothing loaded while one goes: `pictures.py WORLD OUT`, then `globe_world.tscn`. Takes any world of tools/world.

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
No graphics card: no frame rate (that is what `speed/` is for), nothing about heat, drivers or stutter when shaders are first used. Nothing about VR. Friends were on one machine, without a real network's delays.
