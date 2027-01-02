# The first forest's floor: 20 x 20 m by the brook, the bar for the great world
Middle: land metres (2494, 4950) of world 8, 48 m south of the camp. x east, z south, heights count from the water. Not judged by Hassan yet.

    python3 tiles.py; python3 green.py; python3 roof.py; python3 sound.py; python3 land.py     # from this folder, land.py 12 s; `land.py map OUT.png` draws a plan
    godot --path game --import
    godot --path game res://great/floor/look.tscn -- OUT "hour 11; cam 1.5 -6 3 .3 4 1.65 66; shot a"      # pictures
    godot --path game res://great/floor/walk.tscn                                                          # walk in it
    ./pack.sh WORK_DIR                                                                                       # a Windows file of it

`tiles.py` ground, leaves and bark out of CC0 scans. `green.py` leaves. `roof.py` the gaps in the roof, the waves. `forms.py` shapes. `land.py` shapes the ground and decides what lies where.
`game/great/floor/floor.gd` (ForestFloor) puts it up: `hour`, `wet`, `rain`, `wind`, `feet`, `high(xz)`. The shaders share `light.gdshaderinc`. project.godot holds its `[shader_globals]` (wood_*).

## What makes a wood real, and where today's camp wood falls short
1. The floor is made of leaves, not of brown with leaves on it. Camp: bare earth with a few single bright leaves.
2. Leaves gather: thick in hollows and against roots and logs, thin on ridges and ways. Camp: evenly strewn.
3. They have many browns and lie in layers with dark gaps. Camp: orange and yellow, one layer.
4. Moss sits where leaves slide off: roots, logs, stones, the north foot. Camp: green stain painted on the ground.
5. Growth stands in bunches with gaps between. Camp: single plants at even distance.
6. Roots go in and out of the ground. Camp: they end.
7. Sun comes in many small torn spots, in shade that is full of light. Measured, middle = 1: darkest tenth .4 to .6, sunniest tenth 2.5 to 3.2; the first version had .3 to .4 and 3.3 to 3.9.
8. Old things: a fallen trunk with young trees on it, the pit it left, leaves that were eaten. Camp: a log, new.
9. One sees far between straight trunks until haze takes them. Camp: fog after 20 m.
10. Water shows its stones, and cuts one bank while it lays gravel on the other. Camp: a flat pale band.

## Rules, so that the same floor can cover the land
- Everything follows from five tables: height, damp, metres to the water, how hollow, what stands there (`full`). No place is set by hand but the trees, the log, 8 stones and the deer's way.
- litter: hollow and beside things up, slope and trodden down. Moss: humps, foot, things, damp; never on thick litter. Fern damp and noise, grass and sedge where the sky looks in, sorrel on moss.
- `busy` keeps every two things apart; twigs all lie along the storm's way, so none cross.
- Ground pictures are taken from another place for each patch, so nothing repeats.
- A shell of moss hides single corners by staying at height 0, never by throwing them away (they pull curtains).
- Unshaded materials write picture values in Compatibility: put light through `shown()`.

- Load: REACH in floor.gd says up to where each shape of a thing stands (`name`, `name~1`, `name~2`); they change dot by dot, so no step shows. Crowds lie in squares of 8 m. Only the plain shape throws shade, and only up to 32 m.
- visibility_range counts to the middle of the whole box: a crowd of trees has it 12 m up, so its height must be counted in, or trunks turn to a net of dots.
- Water: `over` (ground minus water level) decides what is wet, never the height alone, because the water slopes.
- The ink line on a crest is lifted by noise and gets paler with the haze, or it looks like cut paper.
- Trees far out: old ones apart, some of middle age between, the young in groups of one age; one real gap (GAP in land.py). Boughs are laid out of the grown beech's own sprays; leaves in even rows left and right look like fir.
- A tree's top must sit in leaves, and the crown must follow the bow of its trunk: a bare top with one bough through it draws a cross on the sky.

## Measured
Triangles in the view plus shade (without a graphics card, so no frame rate): most views 0.9 to 1.5 million together, the heaviest found 1.28 + 0.42 (evening, place 3 of the measure), 490 to 780 draws. First version: about 3 + 4 million.
In the walk, P stands at four places in two picture sizes and writes `speed.txt` beside the program: pictures a second, the slowest in a hundred, the graphics card's own time, triangles.

## Not good yet
- Never run on a graphics card or on real Windows. 700 draws are many; squares of 12 m for the small things would be the next step.
- Trees round about and the oak are stand-ins. Toadstools grow only on the log. The crown throws no shade of its own, the roof is a picture.
- Rain has no sound, there is no CC0 recording of it in the project yet. Loose leaves give way, the painted ones under them don't, and nothing stays pressed.
- floor.bin (37 MB) is made by land.py; commit it rarely. The bend of the round world is not in these shaders.
