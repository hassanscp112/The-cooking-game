# The travelers

Hooded travelers with no face, only darkness in the hood, and an emoji that shows what they think of the food (Hassan, 2026-12-24).
The four earlier ones (witch, gnomes, hunter, miller) are shelved on branch `claude/project-thread-0o87j5`; their designs are not used here.

**Now: movement and reactions on a plain grey stand-in. The model waits for Hassan's concept image.**

## In the game (`game/travelers/`)
- `guests.gd` who comes, which bowl is for whom, and the messages between players. A piece of the kitchen, like the soup and the cuts.
- `traveler.gd` what one of them does: arrive, fetch, accept, taste, react, settle down, eat up, give back, leave.
- `body.gd` how it carries itself: walking without sliding feet, sitting, looking, holding. `puppet.gd` moves the bones, whatever the size.
- `face.gd`, `face.gdshader` the emoji in the hood, in normal emoji colours (Hassan: not thin glowing lines). `taste.gd` is the only place that turns food into a face; its limits are a first guess.
- `stand_in.gd` the grey figure. The real one needs the same bone names (see `puppet.gd`) and goes in at `Guests.figure`.
- `ground.gd` how high the ground is. `soft.gd`, `way.gd` following and moving in curves.

The faces are drawn cell by cell in `tools/travelers/faces.py`.

## Try it
    godot --headless --fixed-fps 60 --path game res://travelers/tests/run.tscn          # the rules
    game/travelers/tests/two.sh                                                         # four players see the same, two of them come late
    godot --fixed-fps 30 --path game res://travelers/tests/film.tscn -- OUT_DIR 15 "come; until waiting; soup 0.5; empty"

`film.gd` lists all its commands at the top.

## For the model
- `kit.py`: figures with bones, cloth and one picture from Python. `scans.py`: small tiles from the shared CC0 photo scans.

## Not decided or not there yet
- The model and its look, sounds, what counts as good food (`taste.gd`), when travelers come by themselves (`Guests.coming` is off).
- Two seats on the log, and the way through the clearing as it is now (`FOREST`, `SEATS` in `guests.gd`). They have to be set again for a new place.
- Speed: about 0.05 ms of script for one traveler on the cloud machine. Never measured on a phone.
