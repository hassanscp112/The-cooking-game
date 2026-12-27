# The people of the village

They have a traveler's body (`game/travelers/`), a place of their own, and something to do there all day. Every device plays them for itself; nothing is
sent. Where the carrier and the children are follows from the clock of the day, so friends meet them at the same corner.

| | |
|---|---|
| `villager.gd` | what all have in common: things in their hands (`has`, `puts`, `fist`), a nod, who is near, the clock (`round_of`) |
| `keeper.gd` | a shopkeeper: what the shop tells it, one act after the other |
| `grocer.gd` `butcher.gd` `gear_seller.gd` | what each does when nobody buys, and how it is glad |
| `neighbour.gd` | who has no shop: out from morning to evening, greets, goes home. Nobody ever sees one go in: with a hand on the door it waits until you look away |
| `knitter.gd` `raker.gd` `carrier.gd` `chase.gd` | crochets by the oven, rakes leaves, brings water, two children and a hoop |
| `villagers.gd` | moves them all in |
| `things.gd` | what they hold: `village_things.glb`, made by `tools/travelers/village/things.py`. The butcher's cleaver and the water bucket are the game's own |

## A shopkeeper behind its counter

`Keeper.for_shop("grocery" | "butcher" | "gear", room, kitchen)` makes one and puts it where `room` has the empty node `keeper` (its -Z looks at whoever buys). It also
looks for `tray`, `bowl`, `work` (top of the chopping block) and `tool` (where the watering can stands, at least 0.6 m up); what is missing it does without.

Tell it on every device: `came_in(cook) weighs() coin() paid() short() back() lets_down(id) shut() open()`. It answers with signals:
`nodded`, `gave` (0.8 s after `paid`: the goods may be taken), `lowers(id, secs)` (now the station comes down, in three even pulls) and `down(id)`. `how_far_down()` says how far it is, 0 to 1.
Whatever it does for itself it drops as soon as it is told something.

## All the others

`Villagers.move_in(VillageLand.info(), kitchen)`, once, on every device. What it reads from village.json stands at the top of `villagers.gd`. It is a part of the kitchen
with `people()`, so cooks walk round everybody, the shopkeepers too.

- On the lane everybody keeps to the right, the children run left of the middle.
- Farther than `HIDES` from the eyes they are neither drawn nor moved. When you come near again they are where the clock says.
- Somebody new: a class that `extends Neighbour`, its day in `_day(run)`, and after every `await` a look at whether it is still `run`.
- A thing in a fist: zero in the middle of the grip, +Y out at the thumb's side, -Z where the knuckles look. If a wrist has to bend too far, turn the thing
  in the fist (`_round()` of the grocer, `_across()` of the raker), not the hand.

## Look and test

    godot --fixed-fps 30 --path game res://villagers/tests/show.tscn -- OUT "hour 11; shop butcher; cam 0 1.6 2 0 1.2 0 40; wait 3; tell paid; every 0.3 12 a"
    godot --fixed-fps 30 --path game res://villagers/tests/show.tscn -- OUT "hour 12; village; who raker; on 20 1.0 3.6; wait 2; turn a 0.9 3; every 1 12 b"
    godot --headless --fixed-fps 30 --path game res://villagers/tests/run.tscn -- grocery       # also: butcher, gear, morning, afternoon, evening
