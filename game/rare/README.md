# What hardly anybody finds

Hassan, 2027-01-01: "There are very rare ingredients that are found in very hard places that only adventurers find it." These five are real, and each comes from one such place. No crate holds them, no gift brings them, no shop sells them: only people who were there carry them here, see `fame/`.

| | Where it is from | On the fire |
|---|---|---|
| `desert_truffle` | under hot sand, in a spring after good rain | firm like a potato, browns gently, never falls apart. Its broth is pale gold |
| `honeycomb` | wild bees under a cliff | gives way as soon as it is hot and runs out as honey. Goes brown and at last burns where it stays on hot iron |
| `red_prawn` | deep sea, where no light gets | a shrimp, larger and red from the start. Curls up when it is done, its head fat colours the soup |
| `cloudberry` | bogs of the far north, one berry on a stalk | keeps its shape for a moment, then gives way to a thick amber sauce (`slow` in the larder). Left alone on a hot pan it burns |
| `vanilla` | a climbing orchid, high up in the trees | hardly changes, but all it is in smells of it. Never melts |

They behave like every other food, on every station, because they only say what they are like: a line in `cooking/larder.gd`, one in `foods` in `part.gd`. Two words are new in `cooking/nature.gd`: `slow` (this many times longer until it gives way) and `clean` (what melts of it is gone with its juice and leaves no mush).

## Where things are
- `part.gd` cards, how the knife goes through, chalk pictures, how they colour a soup. `shapes.gd` the solid shapes of the cut pieces
- `tools/art/rare.py` makes `rare.glb` and the pictures: `python3 tools/art/rare.py SCANS game/rare`
- cloudberries are strewn by the handful, like olives: a line in `pizza/strewn.gd`, the berry itself in `tools/art/toppings.py`
- the red prawn uses `seafood/shrimp.gd` with `big` on its card

## A new one
It has to exist, and one has to go somewhere hard to get it. Never anything of a pig, never anything with alcohol. Then the steps of every food (`meats/README.md`, "A new one"), without a crate, and somebody in `fame/specials.gd` who carries it. `tests/behaves.tscn -- NAME` and `tests/taking.tscn -- check NAME` have to be fine, and no cut may show a cross.
