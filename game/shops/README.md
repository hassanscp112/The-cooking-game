# The insides of the village's three shops

`Shops.make("grocery")`, `"butcher"` or `"gear"` gives one node, `Inside_<name>`, with everything from the inner wall face inwards: walls, floor, roof, goods, lanterns,
collision and the empty marks others need. Its zero is on the floor in the middle, +z goes out of the front door, +x is right for somebody who looks at the front from the
street. A second argument `true` gives the grey version. Walls, roof and door leaves outside belong to the village.

| mark | what it is for |
|---|---|
| `keeper` `door` `counter` `work` `tool` `slate` `purse` | where the keeper stands, works and puts a tool down; free places on the counter |
| `plank`, on it `tray` and `bowl` | the balance: `plank` turns round its own z |
| `ware_<id>` `price_<id>` | where the topmost piece lies, where its price goes. The topmost piece of a heap is not in the room: `about.tops[id]` says how it lies |
| `rope_<id>` `tag_<id>` | barn: where a station hangs, where its wooden tag goes. `pile_<id>`: where a pile of bowls stands |
| `mini_<id>` `camp` | barn: the small station on the table with the carved camp |

- `lit(night)`: once, when the shop is hung into the world. Without it the room has no haze and always the same hour.
- `owned(id, yes)`: yes, the station is gone from its ropes and stands small on the carved camp; no, it hangs there. Call it on every device when the shop opens and
  whenever it changes. `lower(id, k)` lets one down on its ropes, k from 0 to 1.
- Goods that run out (rooms with `stock` in their json, today the grocery): `places()` names every place, `on_shelf(place)` says how many it holds, `piece(place, i)` how number i lies there (in the room's frame, 0 is the lowest and goes last), `left(place, n)` shows the first n. Call `left` on every device. Until it is called the last piece of each place is hidden, for a real thing that lies there (`about.tops`). The grocery's stand outside is part of it (`tomato_2`, `onion_2`, `lemon_2`, `pepper_2`, `beetroot_3`, `potato_3`, `pumpkin_3`, and the strings on the wall `garlic_4` to `garlic_6`, `onion_5`, `onion_6`, `chili_3`). Inside, strings hang on a rail: `garlic_2`, `garlic_3`, `onion_3`, `onion_4`, `chili_2`, `parsley_2`; strings have no slate of their own. `free_1` to `free_3`: empty boxes of about 30 x 30 cm on the green shelf for food that comes later; the mark is where the lowest would lie. How a room is made for it: "Goods that run out" in `tools/art/village/BUILDINGS.md`.
- `daylight` in the json (from `b.extra`): lights for real goods only, `[x, y, z, how strong, how far]`, where the painted ones lie in the light of a door and the real one would be darker.
- `paint` has `lamps`, `embers` and `open` (0: door and hatch shut, no daylight), each 0 to 1.
- What hangs on the butcher's hooks is a mesh of its own (`Swung`, places in `hooks` of butcher.json) and swings in `village/butcher/butcher.gd`; check: `village/tests/butcher.tscn`. New empty marks there: `basket` by the door, `bell` beside the bowl.

## How it is made: `tools/shops/`

`room_NAME.py` says where everything stands, one file for each house (`room.py` is what they share), `camp.py` carves the camp, `hand.py` and `parts.py` are the tools for it, `foods.py` brings the game's own foods with fewer triangles, `meat.py` makes what hangs at the butcher's: quarters of beef, rib roasts, shins (the sheep's own pieces read as bacon from the counter); `python3 meat.py --into` paints only their picture into tiles.png anew.

    python3 tiles.py /mnt/project-files/cc0/scans ../../game/shops/tiles.png     # only after changing a material or a food
    python3 piles.py grocery                                                    # only after changing or moving a heap: lets the food fall
    python3 make.py grocery butcher gear [--quick]                              # shape and light, 10 s each
    python3 walk.py                                                             # can one walk to everything?
    godot --headless --import                                                   # in game/
    shops/tests/look.sh OUT 17.6 real grocery butcher:door                      # pictures; `there` in place of `real`: in their houses in the village

- One shop is one mesh and one paint: the light of lamps, day and embers is worked out beforehand and lies in the corners, `room.gdshader` only says how strong each is now.
- What hangs in a room (`b.hang` in its `room_NAME.py`) is part of the same mesh, but swings: `hang` in the json says where each string is tied, how long it is and what it is called, `Shops.stir()` pushes it when a cook walks past, `brushed` tells who wants to be heard. Length 0: a leaf that falls from there, again and again.
- The `.import` files need `meshes/force_disable_compression=true`, or the numbers of the tiles come out wrong.
- No cross anywhere: nothing upright runs on over a rail or a board, odd numbers of spokes, no string tied crosswise.
