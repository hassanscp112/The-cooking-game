# The travelers

Hooded travelers with no face, only darkness in the hood, and an emoji that shows what they think of the food (Hassan, 2026-12-24).
The four earlier ones (witch, gnomes, hunter, miller) are shelved on branch `claude/project-thread-0o87j5`; their designs are not used here.

**Now: the first traveler is modelled after Hassan's second concept picture and sits, tastes and reacts in the game. Hassan judges still pictures of it first; more travelers come after that.**

## In the game (`game/travelers/`)
- `guests.gd` who comes, which bowl is for whom, and the messages between players. A piece of the kitchen, like the soup and the cuts.
- `traveler.gd` what one of them does: arrive, fetch, accept, taste, react, settle down, eat up, give back, leave.
- `body.gd` how it carries itself: walking without sliding feet, sitting, looking, holding. `puppet.gd` moves the bones, whatever the size.
- `face.gd`, `face.gdshader` the face in the hood: thin white pixel lines, as in Hassan's first concept picture but "only white". The coloured round ones are in `archive/`. `taste.gd` is the only place that turns food into a face; its limits are a first guess.
- `figure.gd`, `traveler.gdshader` the real figure; `Figure.build(cloak, tunic)` tints its two cloths, so other travelers can come from the same model. `clothes.gd` moves what hangs: cloak, skirt, hood tip, bag.
- `stand_in.gd` a plain grey figure to try movement on (`Guests.figure = StandIn.build`).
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

## Not decided or not there yet
- The model and its look, sounds, what counts as good food (`taste.gd`), when travelers come by themselves (`Guests.coming` is off).
- Every traveler looks the same so far, and they walk through each other if two want the same spot.
- Speed: about 0.05 ms of script for one traveler on the cloud machine. Never measured on a phone.
