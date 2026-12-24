# The game (Godot 4.8)

First step of the plan: the hands test. One table in the forest, two to four cooks, and everything on it can be taken, carried, tipped, pressed and handed over.

## Play
| | Mouse | Finger |
|---|---|---|
| Move the hand | move the mouse | drag |
| Take, hold, press | hold the left button | keep the finger down |
| Tilt | hold the right button and move | slide a second finger |
| Nearer, farther | wheel | |
| Other hand (this one keeps its hold) | Q | hands button |
| Stand up, lean in | Space | person button, or tap |
| Walk | WASD | left thumb while standing |
| Menu | Esc | three lines |

Together: one player presses Start cooking. The others, on the same Wi-Fi, pick that kitchen from the list or type its number.

## How it is built
- `core/` the kitchen. A hand is only a place in space (`Hand.aim`) and how hard it closes (`Hand.squeeze`). Mouse, finger, network and later a VR controller all set just those two.
- `input/` turns a point on a flat screen into a hand. Helps that only a flat screen needs (rising over a rim, finding the middle for a lid) live in `flat_hands.gd`.
- `core/cards.gd` one card per thing: weight, simple shape, where a hand can hold it.
- `core/dough.gd` dough that keeps its shape and its amount.
- `core/net.gd` finding and joining on the same Wi-Fi. Can be replaced by an online service without touching the kitchen.
- `look/` the pixel look: 360 lines, ink outlines, colour steps.
- `ui/` start sign, hints, menu, speed check. `sound/`, `world/` as named.

Whoever holds a thing moves it, and the others see it. Dough is sent as presses, not as shapes.

## Test
    godot --headless --fixed-fps 60 res://tests/run.tscn     # the rules of the kitchen
    tests/two.sh                                             # two players, then compares their tables
    godot res://tests/play.tscn -- OUT_DIR "start; wait 1; shot a"   # plays by itself and takes pictures

## Build
    godot --headless --export-release Windows build/CookingHands.exe
    godot --headless --export-release Android build/CookingHands.apk

Android needs `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` and `_PASSWORD`. Always sign with the same key, or phones refuse the update. Keys never go into this repository.

## Pictures, models and sounds
Everything in `assets/` is made by the scripts in `tools/art/`. The cart comes from `art/cart/`. Fonts: Grenze Gotisch and Alegreya Sans, both under the SIL Open Font License 1.1.
