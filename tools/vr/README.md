# The VR test

A test, not the VR version: the cart in the evening, two real hands, cutting, stirring, pouring. `game/vr/` holds all of it; the flat game never opens it.

    cd game
    godot --headless --xr-mode off -s ../tools/vr/make_actions.gd         # the buttons of every sort of controller -> vr/actions.tres
    godot --headless --xr-mode off --export-release "Windows VR" build/CookingVR.exe      # opens vr/vr.tscn by itself, with Vulkan

- `vr/solid.gd` why nothing goes through anything: hand, forearm and what it holds are one body that follows the real hand by swept tests, slides, and shoves loose things. `vr/arm.gd` the elbow. A thing just taken stays where it lies, the hand turns to it, and both turn to where your hand is as soon as there is room.
- `vr/glasses.gd` headset and controllers. `vr/hands.gd` taking, holding, putting down, throwing. `vr/cook.gd` standing, walking, turning. `vr/kitchen.gd` which parts are there.
- The headset's picture is the small picture's own SubViewport with `use_xr`. Desktop window: only a few words, how it is going.
- Vulkan (`mobile`), not OpenGL: in Godot 4.8 OpenGL has no depth picture for two eyes (no ink), and drawn small it stays black. `vr/vulkan.gd` turns our paints so that they look as in OpenGL.
- Godot's own list of buttons knows neither HP's nor Microsoft's controllers, so we have our own. `target_api_version` 1.0.49, or a runtime may refuse HP's.
- Beside the game on the PC: `vr-test.txt` (headset, controllers, pictures a second), `vr-log.txt` (everything the engine says).

Without a headset:

- `tests/vr.tscn`: a script moves head and hands, words at the top of `tests/vr.gd`. Example:
  `xvfb-run godot --fixed-fps 60 res://tests/vr.tscn -- OUT "head -0.25 1.6 -0.95 180 -45; at 0 11 0 0 0 0.3 0.9 0.2 0 -0.2 -1; close 0; say; shot a"`
- A tray is taken by a handle or an edge, by either hand or both. What the other hand lets go of over it lies on it and rides along (`game/vr/tray.gd`), and so does what falls onto it. Tilted more than 18 degrees it keeps nothing new.
- After a change to hands: `mad 25 SEED 1.0; clip` (wild hands, how deep they ever were in something; a few single frames over 4 mm in 1500 are usual), and `throw`, `both`, `stir`, `path`. `DEEP=4` in the environment names every frame deeper than 4 mm. `from cutting` counts all places from that table (names of `TABLES` in `core/places.gd`), `from cart` again from the cart, `from cart 0 -0.1` from 10 cm nearer to you (when the counter gets wider, old scripts go on working). `lay` puts a thing somewhere, to make a mess on purpose. After a change to what a hand takes: `each` (18 of 190 take a neighbour, all in stacks). After a change to walking or to places: `ways` (0 of 3600 get caught). When things on the cart move: `reach -1.72 -0.70 1.72 0.70 0 -0.70` (half the counter's size, and the edge you stand at; what it can't take is mostly a lower bowl of a stack, or a hand that comes straight from above where a person would come from the side). `grab N ID` takes a thing as easily as a person would, `bring N X Y Z S` moves the hand until that thing is there, and says how long the arm gets. `trace 0` writes each frame of a hand.
- `tests/eyes.tscn`: what both eyes see, side by side. Needs a copy of the project with `xr/shaders/enabled=true`.
- Monado (`apt install monado-service`, `SIMULATED_ENABLE=1 SIMULATED_LEFT=wmr SIMULATED_RIGHT=wmr`) with `--xr-mode on --rendering-method mobile`, or the finished build with `--main-pack CookingVR.exe`: a whole simulated headset. It has Microsoft's controllers, not HP's.
