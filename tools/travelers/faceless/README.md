# Travelers without a hood

Customers whose face is hidden by something else. Nobody ever has a face: black behind the opening, white pixel lines for what they think of the food.
First version, still waiting for Hassan's word on the look.

| kind | who | the face sits |
|---|---|---|
| `knight` | the knight of the snail, so slow that his crest is alive | eyes deep in the slit, the mouth is made of lit breathing holes (`faces.py`, own sheet `faces_knight.png`) |
| `squire` | wears his master's old armour, all of it too big, one shoulder plate lost | in the window under the pushed-up visor |
| `soldier` | still walking home from a war that ended long ago; nobody told him about the arrow | between hat brim and mail |
| `beekeeper` | an old straw hive against the stings, and the bees moved back in | in the door of the hive |
| `hatter` | the hat seller wears the whole stock, and every scarf nobody bought | between the lowest brim and the scarves |

## Build and look
    python3 tools/travelers/faceless/NAME.py game/assets/travelers/        # NAME.glb and NAME.png, a few seconds
    python3 tools/travelers/faceless/faces.py game/assets/travelers/       # the knight's own faces
    godot --path game res://travelers/tests/turn_plain.tscn -- OUT.png NAME delighted                # alone, four sides, plain light
    godot --fixed-fps 30 --path game res://travelers/tests/lineup.tscn -- OUT_DIR 0 "who knight; seat; who squire; seat; wait 3; say knight hot; near knight 0.35 1.3 -2 0.86 40; shot knight"

`lineup.gd` is `film.gd` for more than one traveler: its extra commands are at its top. Python needs numpy, scipy, trimesh, scikit-image, pillow, fast-simplification.

## How it is made
- `smith.py` shells with real openings, ropes, paints for iron, mail, straw, felt, wood; `SLIM` is an ordinary grown-up, `measure()` brings a figure to its own size.
- `dress.py` gown, sleeves, legs, boots, mittens, gauntlet cuffs, belts. A leg under a long gown begins below the knee (`high` above 1), or it looks out when its wearer sits.
- `base.py` is a copy of `../traveler.py` for any list of parts. The hooded figures' `../tailor.py` came later and has falling cloth; move over to it when these five are approved.
- `scans/` small tiles from CC0 photo scans, see SOURCES.md there.
- Bones: `helm` on the knight goes up for drinking, the dark under it stays. `visor` on the squire is drawn open; 0 is open, about -1.3 is shut. `tip` carries the upper four hats and the squire's feather.

## Open
- When the helm is up, the face stays on the head: it should ride on `helm`, or be off while drinking.
- Ideas, not built: steam from the breathing holes when the soup is too hot, the snail draws in its horns at bad food, the squire's visor falls shut by itself, the pile of hats sways, bees that fly.
- Never seen on a phone. 4,400 to 5,200 triangles each.
