# The grey ride
One Windows program in which one rides the real 6.6 km land of World 8 in plain grey, to judge distances and places. Throwaway: nothing in `game/` is changed, it only takes the
horse, cart, fire and picture from there. Brief: project files `world-system/first-forest/1-grey-ride.md`.

Made in this order (about 3 minutes):

    python3 land.py TOOLS_WORLD LAND land.npz          # LAND: world-system/ground/land-world8-246_1209
    python3 places.py land.npz REPO TOOLS_WORLD places.json
    python3 pack.py land.npz LAND WORLD places.json data       # WORLD: world-system/offers/runs/world8
    python3 shapes.py data; python3 squeeze.py data small
    python3 map.py land.npz LAND places.json small      # the map in the corner, and how far the sea is from everywhere
    ride/pack.sh REPO/game small WORK OUT               # OUT/win/GreyRide.exe

- `ride/land.gd` is what feet ask, `ride/grey.gdshaderinc` what the picture asks: the same tables, the same sums. Change both or neither.
- `ride/view.gd`: nine rings of ground, real trees to 112 m, then pictures of the same trees to 0.5, 1.1, 2.3 and 4.7 km by rank, and under them the ground rises into the crowns.
- Checks without hands: `ride/test.gd` (whole road, 280 places, popping, pictures, film). Run with `--headless --fixed-fps 30 -- test ...`.
- Place of a bridge: one comes onto it only at its ends. Legs and posts never stand in one line, so no wood crosses.
- `ride/mount.gd`: the horse plans its way exactly as it will really lean into the turn, sees banks too steep to climb (over 0.95) like walls, and deep water little by little. `test wood fast|slow SEED RIDES`
  counts the stops and says where. 42 gallops of 40 s (seeds 1 to 3, 14 each): 9 with a stop before, 3 now, two of them at water too deep to cross.
- Under the bridges `pack.py` takes the earth away, else it pokes through the planks where the bank is higher than the road.
- `ride/play.py` plays the FINISHED program with a real mouse and real keys, puts another window in front, and closes it. Run it before anybody gets a file:
  `xvfb-run -a -s "-screen 0 640x360x24" python3 ride/play.py OUT_DIR PROGRAM --audio-driver Dummy`. `ride/test.gd` goes past mouse, window and closing, and so three faults reached Hassan's PC:
    - The mouse turned nothing: `main.gd` is a Control over the whole window, and such a one keeps every movement for itself. It must ignore the mouse and read `_input`, not `_unhandled_input`.
    - It crashed while it closed: `Paint.part()` of the game keeps the model it takes its pieces from outside the tree. Whoever borrows `look/paint.gd` calls `Paint.forget()` in `_exit_tree`.
    - It worked half the graphics card while minimized: `_rests()` stops all drawing when the window is not in front. A click or a key wakes it too, in case the window doesn't say that it is back.
- `test memory N` jumps round the six places: after the first round nothing may grow. 72 jumps with pictures, 240 without: nothing does. The whole program holds about 1.1 GB here, where the
  pictures (324 MB) lie in the same memory because there is no graphics card.
- `ride/map.gd`: brooks under 7 m are left out and the road is a row of dots that pauses at every river, so that no two lines cross.
