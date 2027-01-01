# Labels cut into stations and containers

Hassan: "in world labels like a carved on the wood not a ui label", for "Stations and look-alike containers". And: "one texture, not the carved area a different texture", so a label never brings a board, a peeled patch or any other surface with it. Each one is a small picture and one short word. The picture carries the meaning: at 360 lines a small word can only be read from close by. Food and tools that everybody recognises have none.

A label is no thing and no mesh. The shader of the thing itself looks at `look/carved.gdshaderinc` and darkens what is cut away, so it costs no draw, fits every bulge, and goes wherever the thing goes: carried, moved, seen by friends.

| material | how | where |
|---|---|---|
| wood and bark | cut in with a knife, dark down in the cut | mortar, shawarma, kebab |
| dark old bark | cut through to the pale wood | mince |
| old boards | burnt in with a hot iron | pantry, meat, cut, fish, trough |
| floury board | cut in, and flour has settled in the cuts | dough |
| wet clay | pressed in with a thumb | dolma, bread, pizza, lemon, tahini, yogurt, honey |
| stone | chiselled through the soot, pale where the iron went | roast, pans |
| copper | chiselled, dark | soup |
| glaze | scratched through to the pale clay | water, cream, sauce, oil |
| sacking | painted on | rice, lentils, peas, chickpeas, flour |

## A label for something new
1. **Picture**: a function in `tools/labels/draw.py`, in a box from -1 to 1. One line in `STATIONS` or `THINGS` of `tools/labels/make.py` gives it a word, a size in metres and how it is made. Then `python tools/labels/make.py LOOK.png`, look at it, and let Godot import again: sheet and `sheet.json` only fit together.
   It has to stand out by light and dark: dark in dark (sooty stone, wet wood) could not be read at all, so there the cut is the pale part.
2. **Place**: one line in `labels.gd`. A station goes into `STATIONS` (the mesh, the middle, where it looks, and `round` if the surface is). A container goes into `THINGS` by its kind, with how many degrees round it the label sits, so that it looks at the cook where the thing has its place. One thing of its own goes into `NUMBERS`.
3. **Shader**: `look/world.gdshader` is swapped by itself for `look/world_carved.gdshader`. A shader of your own needs three lines, they are at the top of `look/carved.gdshaderinc`. Things that are drawn many in one go (`mortar/rows.gd`) use `world_carved_many`, each has its cell in its custom data. After a new or changed shader: `bash tests/paints.sh`.

## What a picture must not look like
Seen only at 360 lines, so squint. No lines across each other, no two round things side by side, no three rounds round a middle, no round thing in a wedge (an eye), no glass on a stem, no paw print. All of these happened here once.

## Check
    godot --headless --fixed-fps 60 res://labels/tests/run.tscn
