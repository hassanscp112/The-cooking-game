# The people of the village

They have a traveler's body (`game/travelers/`), a place of their own, and something to do there all day. Every device plays them for itself; nothing is
sent. Where the carrier and the children are follows from the clock of the day, so friends meet them at the same corner.

| | |
|---|---|
| `villager.gd` | what all have in common: things in their hands (`has`, `puts`, `fist`), a nod, who is near, the clock (`round_of`) |
| `keeper.gd` | a shopkeeper: what the shop tells it, one act after the other |
| `grocer.gd` `butcher.gd` `gear_seller.gd` | what each does when nobody buys, and how it is glad |
| `neighbour.gd` | who has no shop: out from morning to evening, greets, goes home. Nobody ever sees one go in: with a hand on the door it waits until you look away |
| `knitter.gd` `raker.gd` `carrier.gd` `chase.gd` | crochets by the oven, rakes leaves and rests on the bench with the view, brings water, two children and a hoop |
| `villagers.gd` | moves them all in |
| `lanes.gd` | the way from one place to another, round the houses, from `Clearing.room_at()`. No numbers of the village in there |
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
- Farther than `sight()` from the eyes they are neither drawn nor moved. When you come near again they are where the clock says. So they are when the clock
  is set (a friend came, the night is over).
- What lies about at somebody's place (the heap of leaves, the basket) goes through `leaves_out()`, then it stays there at night.
- The two children only run while both are where the clock says. If one falls behind, both come together at the start of a round and wait for the next.
- The carrier's walk is reckoned out beforehand (`_road` in carrier.gd: one line per house, there and back, with the places where it rests), and `_metres` says how far along it the clock wants it. It walks a little quicker or slower until it is there (`_hurries`), and looks back at the door a little shorter when it came late. So a friend whose machine stood still for a moment while coming in soon sees it where the others do. Give it no way of its own (`way_to`) on this line. If you change how long it kneels, rests or pours, measure again and change the numbers at the top.
- What two players should see alike must not come from `_luck` or `beat`, those run differently on every machine. Take `clock()`, or a seed from the number of the round.
- Somebody new: a class that `extends Neighbour`, its day in `_day(run)`, and after every `await` a look at whether it is still `run`.
- A thing in a fist: zero in the middle of the grip, +Y out at the thumb's side, -Z where the knuckles look. If a wrist has to bend too far, turn the thing
  in the fist (`_round()` of the grocer, `_across()` of the raker), not the hand.

## Look and test

    godot --fixed-fps 30 --path game res://villagers/tests/show.tscn -- OUT "hour 11; shop butcher; cam 0 1.6 2 0 1.2 0 40; wait 3; tell paid; every 0.3 12 a"
    godot --fixed-fps 30 --path game res://villagers/tests/show.tscn -- OUT "hour 12; village; who raker; on 20 1.0 3.6; wait 2; turn a 0.9 3; every 1 12 b"
    godot --headless --fixed-fps 30 --path game res://villagers/tests/run.tscn -- grocery       # also: butcher, gear, morning, afternoon, rest, evening, far, comes
    game/villagers/tests/two.sh                                                                 # two players, the second one comes later. Alone on the machine
    BUY="grocery honey 30" godot --write-movie OUT.avi --fixed-fps 30 --path game res://villagers/tests/film_buys.tscn       # buying, the way the player sees it

What they cost, measured in the grey village at noon from three places: 8 to 11 draws and 4,500 to 7,500 triangles, of a limit of 300 and 200,000 for everything (`cost NAME` in show.tscn).
