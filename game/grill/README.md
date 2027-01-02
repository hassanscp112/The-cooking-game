# The barbecue: steaks, ribs, anything off the grate

Hassan, 2027-01-01: after roasting a whole animal "There's nothing to do with it. And sometimes it's undercooked." And: "prepare a system of meals so that we can prepare like bare ribs or sauced and spiced ribs ... meals dedicated to steaks, ribs, and barbecue".

So: whatever comes off a whole animal is a meal by itself, in one piece, from any fire. Nobody follows steps. The game looks at what lies there and says what it is.

| File | What it does |
|---|---|
| `part.gd` | the grate, turner, sauce, spice rub, boards; wishes, orders, the gift that brings it (90 coins, with ribs) |
| `grill.gd` | the place: its lantern, smoke, hissing, late friends, what fell between the bars, and how near one bends over it (`peeks`, `NEAR`) |
| `fire.gd` | the bowl of coals and the flames under dripping fat |
| `grate.gd` | what bars over coals do to food. Another `Skillet`, so `pan/frying.gd` does the rest (turner, pushing, friends) |
| `glaze.gd` | a brush on any meat, wherever it lies. Hand: `input/jobs/grill_brush.gd` |
| `cooking/steaks.gd` | what is a steak, ribs, a mixed board; rare, pink and done; the word under the dot |

## Rules
- **Heat**: fierce in the middle, 56 % along the hoop. Below the bars full, sideways 40 %, above 20 %: it has to be turned. Fat drips, and the fire jumps up under it. What is smaller than a gap (2 cm) falls through and burns.
- **Lines** belong to the side that lay still. Moved after they are dark, it gets no second set: crossing lines would be crosses.
- **Inside**: what is done at 0.20 is rare, from 0.45 pink, from 0.8 done. Beef, venison, camel (and lamb chops from 0.42) may be eaten pink if they are brown all over, everything else below 0.6 is raw. The word under the dot says it (`Names.inside`), also for every part of a whole animal, and for what lies over the turner (`HandJob.meant_one`). Anything can go back on any fire.
- **Places a fire never reached** (where a leg sits on its body) get done from round about, `RoastCrust._through`. They stayed raw for ever before.
- **Spices** are kept by name (`Morsel.rubbed`) and lie there as grains (`Morsels.strew`). **Sauce** is what the brush left (`Food.glazed`; on an animal's skin `RoastCrust.moisten`), counted in `soaked`. Sweet sauce burns sooner. On a journey bowl and crock run out (`rub_bowl`, `bbq_pot` in `Worth.WARES`), and the trader has more.
- A dish says besides `what`: `also`, `core`, `rub`, `sauce`, `sorts`. Judge and orders ask `Dish.is_a(dish, whats)`, so a steak off the grate is "grilled" too.

## Checks
    godot --headless --fixed-fps 60 res://grill/tests/hand.tscn [-- _lay _turn _brush _brush_limb _on_a_board _words _rub]     # by hand
    godot --headless --fixed-fps 60 res://grill/tests/eaten.tscn                                # pieces of a whole animal: taken, bitten, judged
    godot --headless --fixed-fps 60 res://grill/tests/cooks.tscn -- - short_ribs,meat:26 0,20,40 turn      # how long it takes
    xvfb-run -a godot --fixed-fps 60 --rendering-driver opengl3 res://grill/tests/cooks.tscn -- DIR short_ribs,meat:26 0,24,46 rubbed turn sauced 38      # and looks
    grill/tests/two.sh                                                                          # three cooks, alone on the machine
    godot --headless --fixed-fps 60 res://tests/behaves.tscn -- grill
    xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://grill/tests/film.tscn     # a film of it all

The iron and wood are made by `python3 tools/art/grill.py game/grill` (bars run one way only, the gap is the same number in `grate.gd` and `cutting/food_look.gdshaderinc`).
