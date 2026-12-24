# The strange travelers: saved for later

Stopped on 2026-12-24. Hassan saw the film of the witch and said: "okay save it for later / this isnt my vision".
Nothing here is approved and nothing in the game uses it. Don't continue it before Hassan says what the travelers should be.

## What is here
- **The witch, finished except for sound:** two long hands with a skeleton. She arrives, waits, eats, shows what she thinks and leaves.
  Model `tools/travelers/witch.py`, files `game/assets/travelers/witch*`, movement `game/travelers/witch.gd` and `witch_hand.gd`.
- **The gnomes, only parts:** hats, boots, root hands and feet, tub, spoon. Model `tools/travelers/gnomes.py`, files `game/assets/travelers/gnomes*`.
  Built, but never looked at in the game. The picture test for them did not finish, and the cause was not looked for. No movement.
- **The hunter and the miller:** not started.

## Useful for other work
- `kit.py`: builds figures with bones, cloth and one picture from Python. Shapes in centimetres.
- `scans.py`: makes small tiles from the shared CC0 photo scans. Sources in `scans/SOURCES.md`.
- `game/travelers/tests/film.tscn`: plays a visit and saves pictures. `look.tscn`: pictures of a model from several sides.
- `game/travelers/figure.gdshader`: warm light from the counter, and fading into the dark higher up.

## To pick it up
    python3 tools/travelers/witch.py game/assets/travelers
    godot --path game res://travelers/tests/film.tscn --fixed-fps 30 -- OUT_DIR witch "arrive; wait 5; good; leave" 10

`Stage.bring(main, "witch")` in `game/travelers/stage.gd` puts her at the cart.

## Not tested
Real phones, speed, a second player, the picture with 520 lines, and the newer night light (6bcad33 on the hands branch).
