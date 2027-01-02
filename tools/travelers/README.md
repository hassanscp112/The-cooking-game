# The travelers

Hooded travelers with no face, only darkness in the hood, and an emoji that shows what they think of the food (Hassan, 2026-12-24).
The four earlier ones (witch, gnomes, hunter, miller) are shelved on branch `claude/project-thread-0o87j5`; their designs are not used here.

How the figures look: "Design several hooded figures" and "Design knights and other faceless travelers". Skeleton, movement, white faces, reactions and sounds: "Make the hooded travelers".
**Hassan's rule for every figure: no cross (not even two seams or straps that meet), nothing of crusaders, monks, priests or magic. The list of traps is in `faceless/README.md` under "Not in this game".**

## In the game (`game/travelers/`)
- `guests.gd` who comes, which bowl is for whom, and the messages between players. A piece of the kitchen, like the soup and the cuts.
- `traveler.gd` what one of them does: arrive, order, fetch, accept, taste, settle down, eat up, give back, pay, leave. `moods.gd` how it shows what it thinks of the food, `puff.gd` smoke or steam out of the hood, `ware.gd` how things are held and eaten.
- `crowd.gd` when the next one comes: a cook must never stand idle (Hassan, 2026-12-25: "customers are too little / they should be more and more"). It counts who wants something now (on the way, ordering, waiting) and calls the next one as soon as that is less than `wanted(day, part, cooks, meals)`. No clock, no penalty: a slow cook simply gets fewer. All numbers are at its top.
- `berth.gd` nobody goes through anybody: where and when each of them walks. `same_way.gd` tells friends. See "Nobody goes through anybody".
- `little.gd` a child: a small Traveler that keeps to its parent. See "Families".
- `body.gd` how it carries itself: walking without sliding feet, sitting, looking, holding. `puppet.gd` moves the bones, whatever the size.
- `face.gd`, `face.gdshader` the face in the hood: thin white pixel lines, as in Hassan's first concept picture but "only white". The coloured round ones are in `archive/`. `taste.gd` is the only place that turns food into a face; its limits are a first guess.
- `figure.gd`, `traveler.gdshader` the figures, one line each in `Figure.KINDS`: see "A new figure". `clothes.gd` moves what hangs: cloak, skirt, hood tip, bag.
- Sounds: in `traveler.gd` under "what one hears of it". Cloth sounds by itself, as loud as it moves; the cuts (`boot rustle leather gulp slurp ember`) come from `tools/sound/cut.py`. Picked by picture and measured against fire and wind, **nobody has listened to them yet**.
- `runner.gd` how friends see a cook: it reads the friend's head, view and hands and works out the rest (running, sprinting, jumping with the arms up, a wobble when shoved, a skid only when it stops dead out of a sprint). How much it tips, nods, sways and squashes is one number, `FUNK`: 1 was the first try, which Hassan found "a bit too much funky". `core/cook.gd` calls `wear`, `follow`, `shoulder`, `shoved`, and `core/hand.gd` calls `threw(hand)` and `caught(hand)`. A hand that holds or does something is never touched. It has no speeds of its own, so `core/stride.gd` can be tuned freely; only `FLAT_OUT` should be about the sprint's.
- Fast and funny is Hassan's wish (2026-12-24: "i want it fast and funky like funny friend games"). How lively travelers are: `LIVELY` (pace) and `TEMPO` (pauses) at the top of `traveler.gd`. A visit takes about 85 seconds from the end of the map to the other, without the waiting.
- `stand_in.gd` a plain grey figure to try movement on, in any size (`Guests.figure = StandIn.build.bind(high, broad)`).
- `paths.gd` seats, the road in and out, and ways round the fire and the logs, all read from `Clearing.camp()`: nothing to change here when a log moves. `soft.gd`, `way.gd` following and moving in curves.

The faces are drawn cell by cell in `tools/travelers/faces.py`.

## Try it
    godot --headless --fixed-fps 60 --path game res://travelers/tests/run.tscn          # the rules; `-- _legs _faces` only these. All of them at once, each in its own Godot, take about a minute
    godot --headless --fixed-fps 60 --path game res://travelers/tests/run.tscn -- _real_soup       # with the real soup, always alone
    godot --headless --fixed-fps 20 --path game res://travelers/tests/room.tscn -- 5 170 6 14 4 1 10 14      # does anybody go through anybody? See "Nobody goes through anybody"
    game/travelers/tests/two.sh                                                         # four players see the same, two of them come late
    godot --fixed-fps 30 --path game res://travelers/tests/film.tscn -- OUT_DIR 15 "come; until waiting; soup 0.5; empty"
    godot --fixed-fps 30 --path game res://travelers/tests/friends.tscn -- OUT_DIR 3 "friend 1 -3 2 0; beside 1 2 1.2 2.4 0.95 42; fast 1 6.6; off 1 3 2; hop 1; gap"

`film.gd` and `friends.gd` list all their commands at the top.

## For the model
- `../../archive/travelers-first-figure/`: the first hooded traveler ("wool"), replaced by the slimmer ones. `game/travelers/tests/turn.tscn` shows a figure alone from all sides.
- `kit.py`: figures with bones, cloth and one picture from Python. `scans.py`: small tiles from the shared CC0 photo scans.

## The hooded ones (`hooded/`)
Five that stay (Hassan's "yes", 2026-12-24): `wanderer.py` (giant spoon on the back), `lantern.py` (its light hangs from its own hood, beside the face so the cook can read it), `sleeper.py` (quilt and mattress), `door.py` (took its front door along), `nest.py` (straw, a bird's nest on the hood). The one with two heads was turned down: `archive/travelers-two-in-one-cloak/`. No second one like it.
`cooks.py N`: what the players look like to each other, 0 to 3: yellow dough, red pepper, blue pancake, green pudding cloth. In `Figure.KINDS` with `cook = true`, so they never come as guests (`Figure.travelers()`). They have the travelers' skeleton and no arms or hands of their own: those are the player's.

    cd tools/travelers && python3 hooded/lantern.py ../../game/assets/travelers/        # one figure: glb and png, 10 to 40 s; then godot --headless --path game --import
    python3 hooded/cooks.py ../../game/assets/travelers/ 2                              # one cook

- `tailor.py`: how they are made. A `Folk` gives the body, its bones and slim measures. Each piece of cloth starts as a net round the body, falls on it (`f.fall`, `drape.py`), is thinned out and painted (`f.wear`). From the inside out; a cloak falls before the cape that lies on it. Falls are kept in `/tmp/tailor`.
- `common.py`: hoods, sleeves, trousers, boots, mittens, belts and bags they share.
- About 3,100 to 3,900 triangles, one 512 picture and one material each.
- Look at one from four sides, at the counter, drinking, and on the log from the front and from behind. Is the face free as seen from the cart?

## The people of the first village (`village/`)
Six grown-ups and two children who live there, and two who come with a cart: `grocer.py` (vegetables took root in its sack), `butcher.py` (wears a fleece so that the sheep don't get suspicious), `stove.py` (sells stoves and has tried them all on), `raker.py` (a heap of leaves with somebody in it), `carrier.py` (wears the bucket that has a hole), `knitter.py` (took the cosy off its own teapot), `children.py ... lamb|sprout`, `trader.py` (pulls a handcart and wears the cart's own cover; one boot, one clog), `farmer.py` (walks beside the horse of a big cart; a straw hat as wide as a table, half the field on its feet).
- `python3 village/grocer.py ../../game/assets/travelers/` builds one in 5 to 30 seconds. `--parts` says what every part costs. A quick look from four sides goes to `/tmp/s/NAME.png` (make that folder first).
- What they share is in `village/people.py`: aprons, leaves, wool, knitting, clogs, what dangles from a belt. The rest is `hooded/common.py`.
- What they hold (watering can, whetstone, mallet, dented pan, crochet hook, wool basket, rake, bucket, hoop, stick) is one file: `python3 village/things.py OUT_DIR/` makes `village_things.glb` and `.png`; the game takes its parts by name in `game/villagers/things.gd`.
- In `Figure.KINDS` they say `village = true`: they never come along the road as guests.
- The trader's `hang_a` is the kettle at the back end of its hood, `hang_b` the purse. It was tried with shafts 0.66 m apart at 0.86 m and with a crate before the chest: `show.tscn`, `puts trader X Z DEGREES; holds 0.66 0.86 0 0.25; goes X Z` and `holds 0.44 1.0 0.36 -0.05`.
- The farmer's `hang_a` to `hang_f` are the onions and garlic round its hat, none of them before the face (`HANG`). The brim is 0.84 m wide: keep 0.45 m free round the head. Tried with `leads 0.35 1.15` (the horse's rope in the right hand) and with a crate before the chest.
- `stove_door` is a bone of its own, drawn open; `hang_ear_R/_L`, `hang_a` to `hang_d` and `tip` swing by themselves.
- Neckcloths take `dip`: so much lower in front, or they look into the hood.

## A new figure
1. `game/assets/travelers/NAME.glb` and `NAME.png` (512 x 512, one material, painted; vertex colour: r shade, g which cloth 0 / 0.5 / 1, b how much the face lights it). It stands on y = 0, looks to -Z, metres, no bone turned at rest.
2. One line in `Figure.KINDS`: `"name": {file = "NAME"}`. From then on it comes by itself, no two alike at one fire as long as there are enough, and every player sees the same one.
3. **Bones it must have:** `hips spine chest neck head`, and with `_R` and `_L`: `collar arm elbow hand thigh knee foot toe`. Any bone that begins with `finger_` or `thumb_` and ends in `_R`/`_L` closes with the hand.
4. **Bones that hang, all optional:** `cloak_0_0` to `cloak_2_2` (column, row; row 0 on the chest), `hem_R/_L`, `tail`, `tip` (of the hood), `bag`. A bone `lantern`, or any that begins with `hang_`, falls straight down from its parent and swings. A bone with any other name (a pack, a spoon) rides along with its parent.
5. **Armour:** a bone `helm` (on `head`) is lifted a little for drinking, a bone `visor` opens. A helmet with a visor: hang `visor` on `helm`, else it stays behind when the helmet goes up. How far: `helm` (metres) and `visor` (radians, up is positive) in the figure's line. A mesh `Face` goes up with the helmet. A loose visor that is drawn open says `visor_falls = -1.3` (radians to shut): it falls when its wearer sits down or nods off, and a hand pushes it up again.
6. **Its own place for the face:** a mesh called `Face` in the glb is used instead of the flat square. Its points are given from the head's joint, its picture coordinates 0 to 1 cover one face. `faces = "NAME"` in the line takes `assets/travelers/NAME.png`: two moments side by side, six faces below each other in the order of `Face.FACES`; the cells may be any size.
7. Its measures come from its bones: legs, arms, height and width may differ. What bones can't tell goes into the same line, see `USUAL` in `figure.gd`: where the face floats and how big, pace, how bent, how thick its bottom, belly, back, skirt and thighs are. `carries = false`: no room on its back for something big. `sleepy`: 0.35 nods off three times as fast. `stoop`: so far (metres) it bends its knees under the cart's roof; `_under_the_roof` in the checks tells whether it must.
8. Limits the movement was tried with (plain figures, `_sizes`, `_legs`): legs from 0.65 to 0.93 m, shoulders from 0.15 to 0.28 m off the middle, a slim one with long legs among them. Stride, pace, the distance of the feet and how far it sits behind them come from the bones. A slim figure should also say `arms` (how far hanging arms stand off), `back`, `skirt`, `thigh` and `lap` in its line, since the usual values are for thick cloth. The table is 1.0 m high, seats about 0.45 m.
9. Look at it: `film.tscn` with `who NAME; seat; ...`, and alone from four sides with `turn.tscn -- OUT.png 3.4 0.9 0.35 NAME`. Check: hood over the face when it drinks, cloak on the log, sleeves with raised arms, skirt when it sits.

## Something new to eat

A thing says on its own card how it is eaten; nothing here has to be changed for it. `eaten = {how = "bite"}` from the hand, `"scoop"` from a plate, `"sip"` drunk. The other values (sizes, sound, colour of the inside, how many bites) are optional and written at the top of `game/travelers/ware.gd`.

- It is served when it lies on the fire's side of the counter (z over 0.20), isn't inside or on something else, and nobody has bitten it. Or a cook brings it, in the hand or on a tray (a card with `tray`): each takes one.
- A bite cuts the thing's own mesh back, with a ragged edge. A thing that can do this better has a function `eaten_to(share)`, 0 whole .. 1 gone; it is called on every device.
- Bread and skewers are gone when they are eaten. Plates, bowls and glasses come back to the counter, a glass with its saucer and spoon.
- Who has had soup stays for a tea when there is one, and the other way round, 60 seconds at most. Never two of the same kind.

`-- _biting _scooping _tea _from_the_tray` are the checks for it, `tests/things.gd` has a stand-in for each. To see it: `film.tscn`, `thing glass`, `thing plate`, `thing skewer`, `thing loaf_1`.

## A whole visit, and who may take part in it

`Guests` asks other parts, it never judges or pays by itself. A part that isn't there is simply skipped.

- **Orders** (`game/evening/`, node "Evening", only while its `on` is true). On the way in it takes its slip out of the bag (`paper_of(n)`), reads it, lays it down (`slip_place(n)`, then `lay_slip(n)`). The host asks `meant_for(n, thing)` and `judge(n, thing)`, which answers `{face, eats, coins, line}`. When the bowl is back it pays: `coins_in(n)`, `coins_place(n)`, then `lay_coins(n)` as the hand opens. Without an evening, `taste.gd` gives face and amount, and nobody pays.
- **Two moments:** the first bite shows why (`Moods.react`, one little scene for each face), then `eats` says how much: `spits`, `half`, `all`, or `bounce` (all of it, and a hop on the way out). What somebody left half full isn't served to the next one until a cook has had it in hand.
- **What `state` says:** coming, bringing, ordering, waiting, fetching, at_counter, taking, tasting, tasted, settling, eating, done, returning, giving, gave, paying, paid, staying, leaving, away.
- **Nodding off:** after `LATE` seconds without food (times the figure's `sleepy`). Any food that is meant for it wakes it with a start.
- **Something big on its back:** `guests.call_one("NAME")` on the host. Every device then asks the evening for `bundle(NAME)` (a Node3D, its zero on the ground under its middle, invisible until now) and `bundle_place(NAME)` (Transform3D in the world), and calls `lay_bundle(NAME)` when it stands there. Any size up to about 0.9 m; its flat side goes against the back. Only figures with `carries` bring things.
- **The fire** (`game/fire/`, node "Fire"): when `camp.flame` is under 0.36, somebody who sits and waits picks up a stick and throws it on, at most every two minutes: `gift(from)` on the host.
- **The gates** open by themselves for every Node3D in the group `passes` that comes within 5.4 m, and shut again. In through the East one, out through the West one. A horse only has to be in that group.
- **One big dish for several**: a tray whose card says `eaten = {how = "share"}` stays where it stands, and up to four gather round it, kneel at a low table (stand at a high one) and eat with their fingers; the top of `feast.gd` says what the part it belongs to must answer (`fish_on`, `bite`, and `next_bite`, `flat_spot`, `flake_colour`, `left` on the food). They come when it stands still, most of it isn't raw, and no cook's hand has been near it for 2.5 seconds. Everybody is judged once, at the first handful, with the tray: `judge(n, tray)`. Checks: `-- _together`; with the real fish `tests/two.sh fish`; to see it: `film.tscn`, `fish`, and `why` says why nobody comes.
- **Food that isn't a thing of its own** (rice, dolma on a plate or in a dry bowl): `food_in` asks `Dish.of`. A plate about which nobody knows anything is empty, and nobody takes it. While it is eaten, every part of the kitchen that has them is asked on every device: `eaten_from(thing, share)` and `handful(thing) -> Node3D`, see the top of `ware.gd`.
- **From hand to hand:** whatever is `eaten`, or a tray with it, held out by either hand of a cook. `guests.wants(t, it)` says whether this one would take it now, `guests.wants_at(t)` where (it moves with the traveler, so ask every frame). Within its reach and held still for 0.15 s, not while somebody still pours into it, its hands close round it, and only then `kitchen._unhold` empties the cook's hand, on every device. The cook's other hand is never touched, and it doesn't matter how the thing is turned (`Traveler._there`).
- **A habit for each kind** (`Moods.peers`, `minds`, `knocks`, `drops_off`): the door one knocks on its door before it orders, the lantern one looks for the bottom of the bowl, the sleeper drops off after a meal that made it `bounce`, the wanderer (small bowls) and the nest (eggs) show it when the evening's judge answers `why = "minds"`.
- **Things in the way:** `kitchen.blocks` (x, z, radius) is read all the time, so a station that comes during the evening is walked round.

Checks: `-- _slip_and_coins _how_much _asleep _gates _low_fire _something_big _habits _hand_to_hand _of_another_part`, and `tests/two.sh orders` for four players. To see it: `film.tscn` with `orders` (the real slips and coins), `judge FACE EATS COINS`, `late`, `low`, `gift 0.7 0.8 0.5`, `bring glass 1` (the cook's left hand holds it out), `loaded 2.4` (all who carry, in a row).

## Nobody goes through anybody
Hassan, 2027-01-01: "customers clip to each other because of the crowding make it never clip." And there should not be fewer of them.
- `berth.gd` (`Guests.berth`) is asked for every step: a traveler says where it wants to go (`walk`), the berth lays the way round all who stand, kneel or sit, and in time between all who walk. So they set off a moment later, wait half-way, or step aside where they are in nobody's way. Never move a traveler past it.
- How wide somebody is stands in its line in `Figure.KINDS`: `round` (with hat and cloak, on all sides), `side` (at the counter), `flies` (the cloak behind it while it walks; `clothes.gd` holds the cloth inside that), `ahead` (arms, legs, a lantern before it) and `juts` (something on its head that hangs far out when it bends over a low table). After making a figure or changing one: `ROOM_CSV=1` with `tests/room.tscn` prints how wide everybody really gets, by what it does. A bundle, a horse and children at the hand are counted by themselves (`Berth._more`).
- At the counter everybody takes the free place nearest to its slip that is wide enough for both neighbours, steps straight back before it turns, and keeps its elbows in beside others. Nobody waits for a place at its seat's cost: at most `QUEUE` stand about.
- On a log a grown-up has one seat; a child takes the free one beside its parent, and no stranger gets a seat half under it (`Guests._crowded`). Round a shared tray four find room, two on each long side (`Feast.APART`), one with `juts` only with somebody across the corner. They reach for the food one after the other (`Feast._its_turn`), or an arm goes through the one across; the neighbour of whoever leans over leans out of the way (`Feast.gives_way`), and elbows stay in. Don't make `APART` wider: then often only three fit. The check `_together` lets hands cross over the food, but no arm may be in a body.
- `tests/room.tscn` counts touches: `bulk.gd` takes what every traveler really fills, in slices 4 cm high, and lays it beside all others five times a second. Look at 20 and at 60 pictures a second.
- **Friends**: only the host lays ways. `same_way.gd` tells each of them to the friends, whose travelers walk that very line at that very time; what a traveler does besides walking every device still plays by itself. A friend's one that is late first walks to that line and hurries, and in the first seconds after a friend has come in it is put there. So a traveler must ask for its ways in the same order on every device. `two.sh` says how far apart they are for four players (a few centimetres; `QUICK=1 LONG=240` in front: as fast as the real game), and how often one had to find its way `alone`, which should be 0.
- The next one sets out when the last one has left the far end of the road (`may_come`): called in the same moment they stood in each other.
- Looking for a way is split over several pictures of the game, so that a weak phone that hosts a full camp doesn't stand still for it. Each `Search` goes on in pieces (`_go_on`): first where (`_round`), then when (`_trip` and `_when`), then the same round the others' ways, as narrow as it can, or to a place aside. One picture gets `PIECES` of them, counted and not timed, so that every run of a check is the same; `LOOKS` ways are looked at again. A piece looks at where everybody is just then, and a way that is found is taken in the same picture, so nothing goes stale. Friends still hear only of ways that were found. Whatever is added to a piece must be cheap: nothing that goes through all things in the kitchen.
- What it costs: `berth.spent`, printed by `tests/room.tscn` as "ways a picture" and "ways a piece" (how often, on average, the longest). A full camp on the cloud machine, 2027-01-02: 0.4 ms a picture, 99 of 100 under 4 ms, about 10 ms at most (before the split 71). Not measured on a phone.
- When somebody appears (`Guests.call_one`): 3 to 5 ms. The map of the camp for finding ways (`Paths._net`) is drawn anew whenever a station is moved, each thing marks the cells under it (0.5 ms). A cloak that is put down somewhere falls 40 times at once; at the far end of the road (`Guests._far_away`, `Clothes.unseen`) it falls while its owner walks.
- To find out why somebody waits: `WHY=1` in front prints every decision. `ROOM_KIDS=1` with `tests/room.tscn`: everybody brings two children. Without that a run may have had no family in it at all.

## Families
- Some travelers bring one or two children, never more than there are seats beside them (`Guests._children`, `FAMILY`, `TWO`; `Evening.may_bring()` says how many are allowed). Which child belongs to whom: `kid` in `Figure.KINDS`. For a test: `next_kids = ["kid_spoon"]`, or `[]` for nobody.
- A child is a figure like all others with `child = true`, built by `hooded/kids.py` at about two thirds of the size; `top` is where its hood ends. It walks at its parent's hand, hangs from the counter to order and to fetch its food (`UP`, `OVER`), tastes there with its face to the cook, climbs on the log and lets its legs dangle.
- A child walks beside its parent like the end of a line of people, `Little.apart()` from its middle (`will_be`); the parent makes room for both (`Berth._more`), turns more slowly and swings its shoulders less (`turns_round`, `twists`), and doesn't set off before each child stands beside it (`is_beside`). Who comes too late for that goes home alone. All of them set off at once and whoever is at the road first leaves room for the others: for its own family `Berth._round` keeps no more distance than holding hands needs, and a parent comes from behind its place, straight in between its children (`_calls_kids`). Check: `_who_is_first`, every parent, in every order.
- Hand in hand: the parent says where the two hands meet (`Traveler.meet`), never further from either shoulder than that arm reaches, and the child, who moves after it, puts its hand there (`met`). A tall one bends its knees for a small child (`bows`). Check: `_hand_in_hand` in `tests/run.gd`, also with `--fixed-fps 20`, and with `ALL=lantern,nest` in front for every child with these parents. Do that after making a figure or a child taller, smaller or with other arms.
- Everyone in a family has a slip, a meal and coins of their own. Who has eaten rests on the log (`resting`) until all have, then they go home together.

## A full camp
- Seats are read from the camp. One whose owner is eating up counts as free (`free_seat`), and who comes too early waits at the counter (`Traveler._until_free`). A cook's place on a log is left alone (`cook_near`).
- To save time, calm ones sitting farther than `CALM` metres from the camera move in every other picture, beyond `FAR` nobody throws a shade, and figures get simpler early (`lod_bias` in `figure.gd`). Ten of them at the fire: about 21,000 triangles and 18 draws more than none.
- `tests/whole_day.tscn` plays a day with a stand-in cook and says how long nobody was there to serve. With ten seats and a pot of six bowls in 170 seconds: 24 meals on day 1, 29 on day 5, 59 for two cooks, 105 for four.

## Not decided or not there yet
- Speed, on the cloud machine: moving one takes about 0.16 ms of script a frame, looking for food about 0.9 ms for all of them together (2026-12-25, with 217 things in the kitchen). `kitchen.riders`, and with it `food_in`, goes through all things: never call it for every traveler in every frame. Never measured on a phone.
- No wrist bends further than `Puppet.BENDS`; the checks say which pose asks for more.
