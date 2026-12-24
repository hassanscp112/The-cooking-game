# The travelers

Hooded travelers with no face, only darkness in the hood, and an emoji that shows what they think of the food (Hassan, 2026-12-24).
The four earlier ones (witch, gnomes, hunter, miller) are shelved on branch `claude/project-thread-0o87j5`; their designs are not used here.

**Now: Hassan finds the first traveler "decent but not enough". How the figures look belongs to the thread "Design several hooded figures"; skeleton, movement, white faces, reactions and sounds belong to "Make the hooded travelers".**

## In the game (`game/travelers/`)
- `guests.gd` who comes, which bowl is for whom, and the messages between players. A piece of the kitchen, like the soup and the cuts.
- `traveler.gd` what one of them does: arrive, fetch, accept, taste, react, settle down, eat up, give back, leave.
- `body.gd` how it carries itself: walking without sliding feet, sitting, looking, holding. `puppet.gd` moves the bones, whatever the size.
- `face.gd`, `face.gdshader` the face in the hood: thin white pixel lines, as in Hassan's first concept picture but "only white". The coloured round ones are in `archive/`. `taste.gd` is the only place that turns food into a face; its limits are a first guess.
- `figure.gd`, `traveler.gdshader` the figures, one line each in `Figure.KINDS`: see "A new figure". `clothes.gd` moves what hangs: cloak, skirt, hood tip, bag.
- `stand_in.gd` a plain grey figure to try movement on, in any size (`Guests.figure = StandIn.build.bind(high, broad)`).
- `paths.gd` seats, the road in and out, and ways round the fire and the logs, all read from `Clearing.camp()`: nothing to change here when a log moves. `soft.gd`, `way.gd` following and moving in curves.

The faces are drawn cell by cell in `tools/travelers/faces.py`.

## Try it
    godot --headless --fixed-fps 60 --path game res://travelers/tests/run.tscn          # the rules
    game/travelers/tests/two.sh                                                         # four players see the same, two of them come late
    godot --fixed-fps 30 --path game res://travelers/tests/film.tscn -- OUT_DIR 15 "come; until waiting; soup 0.5; empty"

`film.gd` lists all its commands at the top.

## For the model
- `traveler.py`: the hooded traveler, model and picture (`python3 tools/travelers/traveler.py game/assets/travelers/`). `game/travelers/tests/turn.tscn` shows it alone from all sides.
- `kit.py`: figures with bones, cloth and one picture from Python. `scans.py`: small tiles from the shared CC0 photo scans.

## A new figure
1. `game/assets/travelers/NAME.glb` and `NAME.png` (512 x 512, one material, painted; vertex colour: r shade, g which cloth 0 / 0.5 / 1, b how much the face lights it). It stands on y = 0, looks to -Z, metres, no bone turned at rest.
2. One line in `Figure.KINDS`: `"name": {file = "NAME"}`. From then on it comes by itself, no two alike at one fire as long as there are enough, and every player sees the same one.
3. **Bones it must have:** `hips spine chest neck head`, and with `_R` and `_L`: `collar arm elbow hand thigh knee foot toe`. Any bone that begins with `finger_` or `thumb_` and ends in `_R`/`_L` closes with the hand.
4. **Bones that hang, all optional:** `cloak_0_0` to `cloak_2_2` (column, row; row 0 on the chest), `hem_R/_L`, `tail`, `tip` (of the hood), `bag`. More hanging things: ask the movement thread, or make them ride on one of these.
5. Its measures come from its bones: legs, arms, height and width may differ. What bones can't tell goes into the same line, see `USUAL` in `figure.gd`: where the face floats and how big, pace, how bent, how thick its bottom, belly, back, skirt and thighs are.
6. Limits the movement was tried with (plain figures, `_sizes`): 0.80 to 1.15 times the first one's height, 0.9 to 1.35 times its width. The table is 1.0 m high, seats about 0.45 m.
7. Look at it: `film.tscn` with `who NAME; seat; ...`, and alone from four sides with `turn.tscn -- OUT.png 3.4 0.9 0.35 NAME`. Check: hood over the face when it drinks, cloak on the log, sleeves with raised arms, skirt when it sits.

## Not decided or not there yet
- More figures, sounds, what counts as good food (`taste.gd`), when travelers come by themselves (`Guests.coming` is off).
- There is only one figure so far. Travelers walk through each other if two want the same spot.
- Speed: about 0.05 ms of script for one traveler on the cloud machine. Never measured on a phone.
