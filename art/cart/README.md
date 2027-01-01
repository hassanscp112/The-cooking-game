# The food cart

Hassan's design (2026-12-24): dark wood in dark oak and spruce colours, no paint, a straw roof.
The game uses the light files in `phone/` on every device.

| File | What it is |
| --- | --- |
| `cart.blend` | The full cart with every part as its own object. Open this to look around or change things. |
| `cart_base.glb` | The flat table cart alone, with named slots, for the game engine. |
| `cart_kit.glb` | The stove, pots and cooking gear, for the game engine. |
| `phone/cart_phone.glb` | The same cart for phones: 10,800 triangles, one material, 12 pieces. |
| `phone/kit_phone.glb` | The same cooking gear for phones: 12,800 triangles with everything out, one material plus its glow. |
| `phone/cart_far.glb` | The whole laid cart as one piece, for when it stands far away: 11,600 triangles, 3 draws. |
| `archive/` | Older versions, kept and never to be used again (bread, lanterns and cloth there carry crosses): `painted/` (yellow, red and blue), `photo-trial/` (the same colours from photo scans), `wood-roof/` (dark wood cart with a roof of split boards). |
| `textures/` | Colour, shine (`orm`: green is roughness, blue is metal) and bump (`normal`) pictures. |

Sizes are real metres. The counter is 1.0 m high, 3.44 m long and 1.48 m deep. The straw roof is 4.6 x 2.65 m, its lowest tips hang at 2.06 m.

## The thin cart

Hassan, 2026-12-27, after playing in VR: "make the cart thinner so it becomes reachable from anywhere / keep this cart i might have an
idea for it later so copy it and adjust it". So there are two carts now. Everything above is the wide one, which stays as it is.
Two days later, after playing with it: "the cart is way too small", about a longer one: "not longer but a bit wider / in a realstic way",
and in the evening, about this one and the open cart it follows on the journey: "make both 1.4m".

The thin one lies in `thin/`, looks the same as the wide one and has a counter of 3.44 x 1.40 m, 1.0 m high, under a roof of 4.6 x 2.18 m
(top at 3.25 m, flags at 3.69 m). It is as long as the wide cart, with stouter posts, counter and wheels and a body that hangs lower.
In VR a cook reaches the middle only with a far lean, and a strip of 6 cm down the very middle not at all.
What a cook uses all the time belongs within 0.40 m of the cook's edge, served bowls within 0.60 m.
Three earlier ones wait in the archive: `archive/thin-3.44x0.74/` (`--cart slim` builds it), `archive/thin-4.30x0.82/` (`--cart long`) and
`archive/thin-3.44x1.20/` (`--cart mid`).

| File | What it is |
| --- | --- |
| `thin/cart_phone.glb` | The cart for the game and for phones: 12,400 triangles, one material, 19 pieces. Each piece has its own turning point. |
| `thin/cart_far.glb` | The same as one piece, for when it stands far away. |
| `game/assets/cart/thin*` | What the game loads, made from it by `tools/art/prepare_thin_cart.py`. `game/world/thin_cart.gd` puts it into the camp. |

- It carries no gear of its own. What stands on the counter belongs to the game.
- For the road: `Cart_Flags` comes out, `Cart_Posts` and `Cart_Roof` slide down 0.87 m together (then 2.38 m high, the village's roofed bridge allows no more), `Cart_Shafts` is separate, every wheel turns
  round its axle, and two iron eyes at the end away from the shafts pull what rolls behind. `thin.json` says where: `axles`, `hook`, `eyes`, `sink`.
- By hand on the road: under the floor hang four iron rings for the horse's two poles (`loops`), in front stand two forks for their ends (`holders`), and at
  the foot of each post an iron tongue (`Catch_1` to `Catch_4`, pins in `catches`) lies in a notch and holds the roof. There are four notches, `lifts` says how
  far the roof is sunk in each; tipped up by `open` a tongue lets everything pass. The tongue ends with its cheeks and comes from one side: no cross.
- Between the wheels the body is as deep as the counter allows: boards towards the travelers, an open shelf towards the cook.
- Wheels and guards stay inside the counter's edge, so one can stand right against it.
- Its solid shapes are in `game/assets/cart/thin.json` and follow what one sees to about a centimetre (loose straw excepted), because a hand in VR stops at them.
- `THIN` in `tools/cart/config.py` holds what differs from the wide cart. `counter_y` is half the depth.
- `prepare_thin_cart.py ... --grey` writes a shape without paint; the game then shows it in plain grey by itself.

    python tools/cart/build_cart.py build_thin --cart thin --res 2048 --big Body,Counter,Roof --photo TILES_DIR --roof straw
    python tools/cart/phone.py build_thin art/cart/thin --cart thin --roof straw
    python tools/art/prepare_thin_cart.py art/cart/thin/cart_phone.glb art/cart/phone/kit_phone.glb game/assets/cart
    python tools/cart/checks/solid.py art/cart/thin/cart_phone.glb game/assets/cart/thin.json
    python tools/cart/checks/lowering.py art/cart/thin/cart_phone.glb game/assets/cart/thin.json      # does anything touch when the roof comes down
    godot --headless --path game res://tests/thin_cart.tscn        # how far an arm has to reach

## Rule for every part

A design rule for the whole game: no crosses, no magic, no alcohol and no pork. Nothing on the cart may cross in a plus, not even by accident:
bread has cuts side by side, lanterns have upright bars only, the ridge rods zigzag, rafters stand beside each other above
and below the plate, axle pins stick out on one side, the sign is a plain board and no shield, and the jug holds water.

## Changing it by hand

- The counter top is three equal bays, 0.88 x 1.06 m. Hide `Counter_Top_Left`, `_Centre` or `_Right` and a stove,
  grill, spit or oven of that size drops into the hole. In `cart.blend` the right top is hidden, because the stove stands there.
- Every part turns and moves around its own sensible point: wheels round their axle, posts from their foot, hanging tools from their hook.
- `Slot_...` empties mark where things attach: three bays, two burners, six counter spots, ten hooks, four lanterns, two shelf spots and the sign.
- `Cauldron_Soup` is a separate surface, so real liquid can replace it.
- The hooks belong to the hanging rails, so a tool comes off the rail without its hook.
- `Drawer` is hollow and slides half a metre out towards the cook (+y in Blender) without touching anything.
- Nothing here has collision shapes. The game adds its own simple ones.

## PC and phone

| | Triangles | Pictures |
| --- | --- | --- |
| PC, everything out | 100,000 | 6 sets, colour up to 4096 |
| Phone, everything out | 23,600 | 2 sets, colour 2048, bump and shine 1024 |

The phone files are sized for a Redmi Note 11S. Bevels, nails, hoops and gaps between boards are painted on instead of modelled.
Loose parts have the same names and the same turning points in both, so the game can swap one for the other. In the phone file
the fixed parts are joined into `Cart_Body`, `Cart_Counter` and `Cart_Roof`. Compress the pictures (ASTC) when they go into the engine.

## Changing sizes

All sizes are in `tools/cart/config.py`. After a change, build again (Python with `bpy` 5.2, `numpy`, `scipy` and `pillow`):

    python tools/cart/photo/make_tiles.py SCANS_DIR TILES_DIR
    python tools/cart/build_cart.py build --res 2048 --big Body,Counter,Roof --photo TILES_DIR --roof straw
    python tools/cart/finish.py build art/cart
    python tools/cart/phone.py build art/cart/phone --roof straw

Always paint into an empty `build` folder. `tools/cart/photo/SOURCES.md` lists the photo scans. Without `--photo` the old drawn
and painted look comes out, which is not used any more. `LIGHT` in `config.py` makes the whole cart lighter or darker.

`tools/cart/viewer/` is the page that shows the cart in the game's pixel look. It needs `straw.glb` (`phone_all.glb` from `phone.py`) beside it.

## Checks

`python tools/cart/checks/floating.py full` (or `light` for the phone cart) lists pieces that touch nothing. `same_plane.py` lists
faces that lie in the same plane and would flicker, and `see_through.py` looks for holes. Run all three after a change of shape (add `straw`, and `thin` for the thin cart). What is left today: a few millimetres
between fire logs and leaves, and the hidden top of the frame under the counter.
