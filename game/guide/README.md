# The guide: somebody shows you how to cook

For who has never cooked. Before every new cart, in both modes and on the phone, the pot asks "Do you want a tutorial?": TEACH ME or I CAN COOK. Later it is the line
"Tutorial" on the slate (`Settings.now.guide`). Everybody has their own; a friend who doesn't need it reads nothing.

What it does, and what it never does:

- It looks at what is really in the pot, on the board and in your hands, and says the next thing that is missing for a soup. There is no order to follow, nothing waits
  for it and nothing is locked. Vegetables first and then the water is fine.
- A sheet of paper in the upper left corner: a picture, at most seven words, and under them why. An arrow stands over the thing that is meant, or at the edge of the
  picture on that side.
- Six parts of a first soup: water, vegetables cut small, salt, time, a taste, somebody who eats it. In a journey it waits until the camp stands (`Steps.busy()`).
- Until then nobody asks for a clear broth or for meat: everybody wants something warm (`Wishes.EASY`), their children the same, so the first soup is always a right one.
- On a journey crates get empty. Then one kind of vegetable is soup enough, and with none at all it says where there are more.
- After that soup it only speaks up when something goes wrong before your eyes (it sticks, it burns, it boils away, too salty, the fire is low), when a traveler didn't
  like a dish (what to do about it, after they have said it), and when you hold a food for the first time. So it grows with what the cart has.
- What was learnt lies in front of the notebook, six things on two pages, as long as the guide is on.

| file | what |
|---|---|
| `basics.gd` | every word and picture. Only what is true in this game: the numbers are in `cooking/` and `liquid/stew.gd` |
| `guide.gd` | looks at the kitchen two or three times a second, decides what is said: `sheet` |
| `page.gd` | the paper, the tick and the arrow. `ui/hud.gd` has one |
| `learnt.gd` | the pages in the notebook |

**A new food** needs nothing if `Judge.GROUPS` or `Larder` (`risky`) already know what it is. If there is one thing a beginner has to know about it, it gets a line in
`FIRST` and its kind in `KINDS`. **A new fault** in `Judge.fault()` gets a line in `WRONG`. The check says when one is missing.

    godot --headless --fixed-fps 60 res://guide/tests/lessons.tscn -- _words _nobody _first_soup        # in parts: _first_dish _other_way_round _salt_first,
                                                                                                        # _goes_wrong _new_foods, _what_was_wrong _in_the_book _on_the_road
    guide/tests/two.sh                                                                                  # a friend who is shown how, and a host who isn't
    godot --fixed-fps 60 res://guide/tests/film.tscn -- OUT_DIR "set guide true; newcart; ..."          # with real hands and pictures, see film.gd
