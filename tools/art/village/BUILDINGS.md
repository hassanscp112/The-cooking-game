# One building of the village: how to make it, and what to leave alone

## The bar (Hassan, 2026-12-30)
"i want the final version of the game to beat skyrim immersion / so buildings and the world needs to be well built". "i still want immersion in stuff that are effortless to the
player / and for the buildings too". "polish everything in the village / and the shops and stuff needs to be bigger".
So a building is finished when it is solid and believable from 40 m, from the street and with the nose on its wall; when somebody lives or works in it and one sees it; when one walks
in without pressing anything, has room inside (1.2 m between things, 2.1 m under beams) and something answers: a door swings, a lamp sways, a cat looks up, a curtain moves.
Every building is held against this before it is joined.

## Your files. Nobody else edits them, and you edit nobody else's
| what | where |
|---|---|
| shape from outside | `tools/art/village/house_NAME.py`: `outside(h)` gives a `Pile` in the house's own frame. If you like also `yard(p)` (things round it, in metres of the world, gives back the bars feet run into) and `leaf(p, o, wide, high, side)` (your own door leaf) |
| its measures | `tools/art/village/house_NAME.json` (below) |
| its inside | `tools/shops/room_NAME.py`: `HOUSES['NAME'] = dict(...)` and `build()`. `python tools/shops/make.py NAME [--quick]` writes `game/shops/NAME.glb` and `.json`. It is hung into the house by itself, a home's too |
| what moves, burns or lives | `game/village/NAME/NAME.gd`, extends Node3D, its zero is the house's own. `var about` gets the house's entry of village.json, `lit(night)` is called once for your paints. Own .glb, paints, sounds beside it. Everything goes by the clock (`Day`, `Night`), so that all players see the same |

Bridges: `bridge_roofed.py`, `bridge_ravine.py`, `bridges.json`, `game/village/bridges/bridges.gd` (that one in the world's frame). Bread oven: `bread_oven.py`, `game/village/bread_oven/bread_oven.gd`.

The lead ("Build the cozy first village") alone edits `layout.json`, `plan.py`, `build.py`, `things.py`, `craft.py`, `houses.py`, `village.gd`, `village_land.gd`, `doors.gd`. Need
something there? Ask. The straw (`Hood` in `shapes.py`) belongs to the long straw house's thread; everybody else uses it as it is, so all roofs are of one kind.

NEVER commit `game/assets/village/village.glb`, `village.json`, `sun.png`, `crowns.png`, `horizon.png`: you build them to look, the lead builds and commits them.

## house_NAME.json
- `inside` [wide, deep], `wall` (how thick), `walls_high`; `round` for the round one. `stands`: floor above the ground round it.
- `openings`: `side` front / back / left / right, `kind` door / gate / hatch / water, `from`, `to` (along that side, in the house's frame), `low`, `high`. A door or gate gets leaves that swing by
  themselves, away from whoever comes; over 1.6 m wide it gets two. `arch` for a round top, `stuff` for the wood.
- `open`: true if one can walk in. Set it when your inside is there. Then feet stop only at walls and at what your room's json calls solid.
- `steps`: [[x0, z0, x1, z1, y], ...] a step's top, or [.., y0, y1] a ramp from z0 to z1. `patch`: {x, z, cell, wide, long, high} heights one can climb over (hay).
- `keeper` [x, z, turn], `chimney`, `tree`, `posts` (no walls) as they are used today.

## Rules for everything
- Walls are as thick as `wall` says and shut. Frames fill the whole thickness (`craft.frame`). Look through every door and window from both sides: no daylight at an edge, no slit in the straw.
- Nothing floats, nothing stands without a reason to stand, stones of an arch touch each other and sit in the wall.
- Pale plaster and domes stay below the brightness of a lit road: this is not a bright game.
- No crosses, from no side: posts end under lintels, no window bars, no braces, no upright beam over a crossbeam above a door, no roof with four ridges. No faces, no statues, no
  white pointed hoods, nothing with pork or alcohol. Look from 40 m and straight from above too.
- Triangles: outside 14,000 near (grocery 16,000 with its tree, gear 18,000), 4,000 from 18 m on, 1,000 from 46 m on (made by themselves from yours, look at them). Inside: see "Insides" below, drawn only near the door. As few materials as today: one draw for a house, one for its inside, at most three for what moves.
- Your plot (`plot` in layout.json: metres right, left, front, back of the middle, in the house's frame) is yours: garden, wood pile, bench. Outside it is the lead's.

## Looking and trying
`tools/art/village/see.sh` without words tells how. `build quick`, then `near OUT NAME "a 16 0 12 0 0 0"` stands 12 m before the front and looks at it.
Then: `see.sh walk` must say "all good".

## Handing over
Branch off the lead's branch `claude/project-thread-hor9jh`, commit your files, send the lead the commit and three pictures: from the street, from inside, from 40 m.

## Insides: what counts since 2026-12-31

Hassan: "everything inside is low quality / DEPLOY THE TEAMS TO FIX ALL BUILDINGS INTERIOR", "what is this low effort models?", "i want proper stuff not this / i mean the windows".
The things were modelled round, but the bake left out corners by one number for the whole room, up to 4.2 cm, on a jug of 10 cm. And much was filler: one shape many times, nothing to look at twice.

**Detail.** Two shapes of every room, one for the PC and one for weak phones:
- PC: whatever the room needs to hold from half a metre, up to 120,000 triangles and 4 MB for the `.glb`. What is round has 14 sides or more where a hand would be, 20 where one looks from close by (jug, bowl, lantern, wheel). Edges of boards and stones are broken, not sharp. Lids have knobs and sit, handles are tubes and grow out of the thing, cloth has folds and a hem.
- Phone (`Village.weak`): the same things in the same places with at most 22,000 triangles. `make.py` makes it by itself from yours and calls it NAME_Weak (`thin.fairly` with a bigger share). You don't model it, you only look at it with PHONE=1.
- `thin.fairly` is the only way to thin what one can come close to: no thing is off by more than 1.2 % of its own length and 3.5 % of its own thickness (2.5 mm at most), food and metal never by more than 2 mm. Never one number for a whole room. `make.py` starts with a third of that and only gets rougher until the room fits.
- A room with a bake of its own: `make.add(glb, NAME, v, uv, c, w, tri, n=normals)` in place of `glb.add` writes NAME and NAME_Weak, `make.rougher(..., goal)` makes the one for the street. In the game `Village.shape(model, "Room")` gives the right one of the two.

**No filler.** Every thing in the room is there because somebody lives or works there, and one can say what it is from half a metre. Six well made things in a group say more than thirty blobs. Never the same shape twice side by side: the makers below take a `seed`.

**One set for all**, in `tools/shops/household/`, one file for each maker, so nobody edits the same file. Each function takes a `Bag` (hand.py), a place, a size and a seed, uses the tile names of tiles.py (a room with tiles of its own passes others). Need something of another maker? Take it from the set, ask the maker for what is missing, don't make a second one.
| file | maker | what |
|---|---|---|
| `lights.py` | bridge keeper | lanterns (iron, copper, clay; hanging, standing, burning or not), oil lamps, wicks, chains, hooks |
| `crocks.py` | grocery | jugs, jars, crocks, bowls, plates, cups, bottles, all in clay and wood, with lids; baskets, sacks, crates; bunches of herbs, strings of onions; all fruits and vegetables |
| `metal.py` | gear | pots, kettles, pans, ladles, knives, tongs, hammers and other tools, nails, barrels with hoops |
| `furniture.py` | long straw house | chairs, stools, tables, benches, shelves, chests, beds with pillows, blankets and quilts |
| `cloth.py` | washer | buckets, tubs, brooms, brushes, soap, towels, folded and hanging cloth, clothes, hoods, aprons |
| `home.py` | two neighbours | curtains, rugs, shoes, books and paper, toys, sewing things, plants in pots |
| `wax.py` | beekeeper | candles in every state, honey, wax, hives |
| `meat.py` | butcher | meat, sausages of beef and lamb, hides, butcher's blocks and hooks |
| `field.py` | hay barn | rakes, forks, scythes, ropes, harness, wheels, hay and straw on a floor |
| `craft.glass` | village lead | all windows: glass in lead, looked through from both sides. No room makes a pane of its own |

**Windows.** `glass(p, middle, along, w, h, kind, sash=..., wood=...)` in your `house_NAME.py` (or `window(..., panes=KIND)`), kinds round, brick, scale, tall, comb, plain. The game paints the glass from both sides. So the wall stays open there, outside AND inside: no horn, no `glow` tile, no board in the hole, and what stands behind it in your room is seen from the street: a curtain (`home.curtain`), a jug on the sill, a lantern. Bars never make a cross. An attic without a room: `behind=True`. Seen from afar the village puts a small lit room behind it by itself.

**Using it** (all of it is on this branch since 2026-12-31, 17:10 UTC). `from household import lights, crocks, metal, furniture, cloth, home, wax, meat, field`; the head of each file says how its things are placed, `SHOW` or `ALL` at its end has one call of each. What is round or thin tells the bake by itself (`Bag.round(groups)`), so a room never sets `b.fine = []` or `b.off`. Lamps: `lights.glow` and candles: `wax.glow` after `light.shine` (`make.py` does both). Loose straw: `Bag.fluff()`, drawn without ink by `game/shops/loose.gd`. Cloth over something: `falling.py`, cloth that hangs: `drape.py`.
Pictures of single things: `gallery.py MODULE OUT_DIR` (metal, crocks: SHOW as a list), `household/see.py furniture NAME`, `household/near.py OUT_DIR cloth NAME`, `household/look_in_game.py` (wax), `household/look.py lights.SHOW OUT.jpg`.
**Photo tiles.** One pile for all rooms, 58 pages (64 is the most): tiles.py says which. New since then: red, ochre, sage, brown (wool), pot, pour, buff, slip, honeyed (clay and glaze), weave, plait (willow), honey, comb, wax, lentils, peas, peppercorn, turmeric. Only the lead adds pages: ask.

First make your part of the set, at its best, look at it alone from 40 cm, send the lead the commit (at most an hour): it goes to everybody. Meanwhile build your room; what comes from others goes in last.

**Before you hand over**, eight pictures from half a metre at eye height, one for each wall, table and shelf, and look at each in full size: nothing with corners that should be round, nothing open or hovering, no daylight through roof or wall, nothing missing that still stops feet (`solid` in the json), no texture stretched. If you would not want to show one of them to Hassan, it isn't ready.

## Goods that run out (since 2027-01-01, the grocery is the example)

Hassan: "I told you to remove the fake vegetables", "Even the shop needs to have an actual stock". So what lies on a shop's shelf can be taken, piece by piece, and the heap gets lower. A room asks for it, all others stay exactly as they are:
- `b.stocked = True` in `build()`, before anything is sold. Then every `b.pile()` is stock: a box, a round basket, a flat tray, it is the same. `out=.045`: what comes to lie farther beyond the box than this is taken away.
- `stock.sell(b, 'oil', 'oil_cruet', place((x, y, z), turn))`: one pot more at the place `oil`. What is laid first is taken last. `tools/shops/stock.py` says the rest. At most 62 pieces a place, 62 places a room.
- Taken is always a piece nothing else lies on, so nothing ever hovers. What holds the goods is lit empty and full, and the game goes from one to the other.
- It costs no draw. The pieces cost triangles: the grocery has 454 (39,000 on the PC, 23,000 on the phone). `b.plain = True` is needed for the phone, and both rooms must sell the same pieces (make.py stops if not).
- Look at it full, half empty and empty: `LEFT=0.5 shops/tests/look.sh ...`, and the same with `PHONE=1`.
- Heaps hold whole kilos or bunches only: `LOTS` in `stock.py`, the same numbers as in the market. `piles.py` takes off what is over.
- What stands before the door can be for sale too: `tools/shops/porch_grocery.py` writes `front.json` beside its `.glb`, its places count from 50 on, and `shops.gd` (`BEFORE`, `also()`) puts both together.
- Round food (`BALLS` in `foods.py`) has its sides spread evenly. From about 24 degrees between two sides on the ink draws a line there, and a tomato looks speckled.
- Round food with a tip (`TIPPED`: onion, beetroot) is one smooth ball with a single corner, and nine others close round it (`RING`): with five the ink drew three or four lines to the tip, nearly a plus. Where several sides meet in a corner the ink gives a dot, and two dots and a line are a FACE. A beetroot has no stalks here: seen from the end they are a dark plus.
- Small bowls (`bowl()` in `foods.py`) are turned anew, and the small sacks wear the cloth of the real ones (tile page `bags`, `python goods.py bags`), as large as the one in the hand: `SMALL` in `stock.py` = `BAG` in `market.gd`.
- After every change of goods look at EVERY heap from up to three places, half a metre away, full and half empty: no face, no plus.
- What hangs can be for sale too: `crocks.braid`, `chilies` and `herbs` take `goods=`, and `strung()` in `room_grocery.py` hangs them so that every bulb, pepper or sprig is a piece. The cord stays when all is sold. Hang them between 1.3 and 2.0 m: what hangs higher can't be reached, and then it is only decoration.
- Nothing that looks like food and can't be taken, inside or before the door. Empty baskets and crates, tied sacks and flowers are fine.
- Parsley on the phone is one whole sprig (`foods.sprig`), thinned leaves look torn. If plain.py says "TOO MANY" the phone gets no room of its own.
- In the game: `places()`, `on_shelf(place)`, `piece(place, i)`, `left(place, n)` in `game/shops/shops.gd`.

## Small files

The finished game packs what Godot imports, so a building's size is decided in three places. Together with the harder packing in `project.godot` they made the village 21 MB smaller, and nobody can see it.
- The writer: `Glb(2048)` puts corners on whole 2048ths of a metre. For a `.glb` that is already there: `python3 tools/art/pack_glb.py FILE.glb`.
- The shape's `.import`: `generate_lods=false` and `create_shadow_meshes=false`. The village has its own plainer shapes (`_L1`, `_L2`), Godot's are only weight. Their corners get their shade from the fine shape (`same_light.py`, the last step of `build.py`), or a house jumps from dark to bright as one comes closer.
- Single leaves in a shop's room (`tools/shops`): the step that saves triangles leaves scraps of them or nothing. Put their group into `b.spared` and `make.py` and `plain.py` keep them whole. `sprout()` in `room_grocery.py` makes one: outline, folded rib, stalk, from green to dry.
- A picture's `.import`: `compress/mode=1` (lossy) with `compress/lossy_quality=0.9` for colours without see-through parts. Not for data (`sun.png`) and not for leaves and hair cut out by their see-through parts.
