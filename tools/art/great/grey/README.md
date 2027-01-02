# The grey ride
One Windows program in which one rides the real 6.6 km land of World 8 in plain grey, to judge distances and places. Throwaway: nothing in `game/` is changed, it only takes the
horse, cart, fire and picture from there. Brief: project files `world-system/first-forest/1-grey-ride.md`.

Made in this order (about 3 minutes):

    python3 land.py TOOLS_WORLD LAND land.npz          # LAND: world-system/ground/land-world8-246_1209
    python3 places.py land.npz REPO TOOLS_WORLD places.json
    python3 pack.py land.npz LAND WORLD places.json data       # WORLD: world-system/offers/runs/world8
    python3 shapes.py data; python3 squeeze.py data small
    ride/pack.sh REPO/game small WORK OUT               # OUT/win/GreyRide.exe

- `ride/land.gd` is what feet ask, `ride/grey.gdshaderinc` what the picture asks: the same tables, the same sums. Change both or neither.
- `ride/view.gd`: nine rings of ground, real trees to 112 m, then pictures of the same trees to 0.5, 1.1, 2.3 and 4.7 km by rank, and under them the ground rises into the crowns.
- Checks without hands: `ride/test.gd` (whole road, 280 places, popping, pictures, film). Run with `--headless --fixed-fps 30 -- test ...`.
- Place of a bridge: one comes onto it only at its ends. Legs and posts never stand in one line, so no wood crosses.
- `ride/mount.gd`: the horse plans its way exactly as it will really lean into the turn, sees banks too steep to climb (over 0.95) like walls, and deep water little by little. `test wood fast|slow SEED RIDES`
  counts the stops and says where. 42 gallops of 40 s (seeds 1 to 3, 14 each): 9 with a stop before, 3 now, two of them at water too deep to cross.
- Under the bridges `pack.py` takes the earth away, else it pokes through the planks where the bank is higher than the road.
