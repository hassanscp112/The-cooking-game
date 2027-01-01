# The horse

Hassan, 2026-12-24 and 25: "make a horse / but somehow i want you to apply the rule of no living faces", "give an actual hood / not a sock XD", "its face doesnt need to show not even emojis / make overhanging hood that will hide it entirely", "it pulls the cart and also travlers might come with horses".

So: a cloth hood that hangs over the whole head with nothing but darkness under it, its own ears out through two slits (one of them hangs), four odd socks. It has **no face at all**, no white lines either; those are for the travelers. What it thinks it says with ears, neck, tail and hooves.

- Ours is brown, stands at `Places.at("horse")` with its pulling collar and an evening blanket. It pulls the cart (`game/travel/`), and one can ride it alone (`game/ride/`), with a saddle once a traveler has brought one.
- About every third traveler (`SHARE` in `stable.gd`) brings one: grey, dun or black, with bags, led on a rope to `Places.at("guest_horse")` and taken home again. Never two at once.

Not on a horse, look for it from every side after a change: a cloth over head and body as in a tournament, plates, crests, emblems, a strap or a seam that crosses another one. The rolled bed once lay across the back and made a cross with the tail; it lies along the back now. The hood has no line down its front.

## Make it
    python3 tools/horse/horse.py game/assets/horse/              # 30 s: horse.glb and the brown picture
    python3 tools/horse/horse.py game/assets/horse/ grey         # another look, see LOOKS: only one more picture for the same shapes. After a change of the shapes make all of them again
    python3 tools/horse/saddle.py game/assets/horse/             # the saddle, a mesh of its own on the same bones. After a change of horse.py make it again
    godot --headless --path game --import

`body.py` is the skeleton and the bare horse, `horse.py` hood, socks, collar, blanket and packs. They use `tools/travelers/tailor.py` like the travelers. Meshes: Horse 5135 triangles, Collar 1068, Packs 894, Blanket 504. The first hoods and the white face are in `archive/horse-white-face/`.

Sounds: `hoof clop snort breath` in `tools/sound/cut.py`, all from CC0 recordings.

## In the game (`game/horse/`)
- `part.gd`, `stable.gd` a piece of the kitchen named "Stable": which horses there are, what they look at, eat and like (`LIKES`, `HATES`), the messages between players, their shade on the ground.
- `horse.gd` how it carries itself: `stand_at`, `walk(path, facing)`, `pace`, `feel(mood)`, `paw`, `nod`, `shake`, `chew`. Hooves stay where they come down. `horse_bones.gd` moves the bones, `horse_body.gd` is what one bumps into.
- `visit.gd` a traveler and a horse on the road, `rope.gd` the rope between them. The horse is in the group `passes`, so the gates of the road wait until it is through.
- `input/jobs/feed.gd`, `pet.gd` the hand: hold food out to its mouth, or stroke it with an empty hand.

## Check it
    godot --headless --fixed-fps 60 --path game res://horse/tests/run.tscn       # 54 checks, 4 minutes. `-- _visits` only these: _ours _food _visits _late_friend _lost, several at once are quicker
    game/horse/tests/two.sh                                                      # three players see the same horses, one comes in the middle
    godot --path game res://horse/tests/turn.tscn -- OUT.png "10,1.0,2.2,30,1.05,-.6 90,1.6,2.8,34,1.35,-.6" Packs     # alone in plain light, from these sides, without the packs
    godot --path game res://horse/tests/strip.tscn -- OUT.png walk 0.8 0.1 8 90   # how it moves, picture by picture, and how far a hoof slides

In `tests/play.tscn`: `horse mouth`, `horse bring grey`, `horse home`, `horse say`.
