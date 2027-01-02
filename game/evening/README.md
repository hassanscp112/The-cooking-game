# One day at the cart

Travelers come down the road, lay a slip with a wish on the counter, eat what a cook puts beside it, answer on the same slip and pay. Coins go into the clay jar. Some travelers bring something tied up; whoever tips enough coins into its bowl may cut the rope and set it up. What somebody loved gets a page in the notebook. The approved plan has the why; this is where things are.

| File | What it is |
|---|---|
| `worth.gd` | **every number**: prices, how many come and when, salt limits, what everything costs that travelers bring |
| `wishes.gd` | every wish: its words, what it wants, from which day on, who says it |
| `orders.gd` | meals somebody orders by name, this pizza or that burger: the list, who may order what, how close a dish comes |
| `judge.gd` | the two questions (is it good? is it what I asked for?) and every answer |
| `kids.gd` | children: their wishes, their drawings, what they don't like, their answers, what they pay |
| `meal.gd` | what a dish is called and when two are the same one |
| `evening.gd` | who comes when, slips, pay, pages, the end of the day, begin and save. The host decides, `_all` tells everybody |
| `purse.gd` | coins and the jar. Put down where no coin gets to it (at the road), the jar is back on the counter after 4 seconds; beside the cart it stays. `papers.gd`, `paper.gd`: slips and the one before your eyes |
| `gifts.gd` | bundles: brought, paid, cut loose, carried, set up. `cozy.gd`: cushions, lanterns, cloths, mittens |
| `kits.gd` | what a new cart hasn't got yet of the first kitchen, and which gift brings it |
| `saved.gd` | the save on the host's device, old carts (each can have a name, `rename()`; `throw_away()` is for good), pages one takes home from a friend's cart |
| `../input/jobs/evening_*.gd` | the hands: sweep coins, tip the jar, cut the rope, set down a bundle, turn a lantern down |

## A new dish, wish or thing to buy
- A dish is judged by its summary (`cooking/dish.gd`), never by its recipe. Two questions, both yes: full price and it bounces. One yes: half. None: nothing. Not to be eaten at all: spat out.
- A simple dish made well earns everything: long cooking makes a soup and vegetables better, meat, fish and egg dry out over a fire ("dry"), noodles and dumplings turn to mush in water ("mush"). Which food does what: `stews` in `cooking/larder.gd`. `table.tscn` cooks 90 dishes by numbers and says who loses coins after a change.
- Another folder brings its own lines in its `part.gd`, nothing here changes. No class of the game may be named in a `part.gd`: it is read before all of them are there.

```gdscript
var makes := ["burger"]                     # words its eats() gives as "what"
var dishes := {burger = {coins = 8, word = "a burger", names = ["Stack", "Bun"], wishes = {
	smash = {say = "Something flat that was round before."},
	high = {say = "As high as it goes.", want = {what = ["burger"], least = 4}, from = 3}}}}
var gift := {id = "burger", price = 130, look = "Crate", say = "An iron plate. I sat on it.", stands = Vector3(1.1, 1.0, -0.4), makes = ["burger"]}
```

- `after = "pan"` or `after = ["pan", "manqal"]`: nobody brings it before the cart has those. `parts = ["Spit", "Shawarma"]` if it is more than the folder it stands in.
- `foods = ["marinated_beef"]`: what lies in the pantry from then on. A new crate in the pantry has to come with somebody, or an empty cart never gets it; `rules.tscn` says which one was forgotten.
- A new food that is meat, an egg, something green ... also belongs in `Judge.GROUPS`, or nobody who asks for meat counts it.
- What the shops of the village sell stands in `WARES` in `worth.gd`, and no traveler brings it any more. Those bring cozy things, food from far away and the big stations, until there are bigger places that sell them. See `market/README.md`.
- `id` is its word in the save: never change one that is out there. Nobody shall bring it any more: `gone = true`, and the line stays. `look` is one of the bundles in `art/gifts.json`.
- A piece of the kitchen that wants to be remembered with a new version of the game has `keep()` and `kept(what)`.
- Things have fixed numbers here: 39600 the jar, 39601 to 39639 what comes out of crates, 39640 and 39641 the bundles.

## A new cart has very little
Hassan, 2027-01-01: "there are too many stuff unlocked at the beginning. I want it minimal so the player feel every step, even the endless mode." So both modes begin with one empty pot over the fire, a board, a knife, a ladle, three bowls, one basket, axe and rake, and carrots, onions and salt (`Pantry.MORNING`). Nothing else stands or lies about.
- Everything else of the first kitchen comes in small kits, one after the other: `Kits.ALL` says which things, coals and tables belong to which gift, the line in `GIFTS` what it costs and where its flag stands. On a journey some of them don't exist (they come with the kitchen cart) and the order is the list in `Journey.next_gift()`. What a station stands on comes with it in both games: `Kits.ON`, and `Kits.on_road` for the tables a journey keeps.
- **A new thing for everybody must not simply be laid on the table, nor a new food put into `MORNING`.** Give it a gift of its own, a line in `Kits.ALL`, or a price in a shop (`WARES`).
- Who wants a table, a second pot or the coals on the cart asks whether they are there: `kitchen.tables`, `Liquids.embers.beds[i].visible`, `counter_pieces()`.
- Players may have moved a table, or put something where a later thing belongs. So `Kits` remembers a place on a table as seen from that table, and after a gift is set up the host looks for room (`Kits.finds_room`, `OnCart.finds_room`): coals, a pan or a rest go to the nearest free place and small things step aside, a jug or a basket is laid beside what stands there. That goes for every gift, also one of another folder. `PART=moved` and `small_four.sh elsewhere` check it.
- Each cook has a knife: when somebody comes to help and there are too few, the next one is laid into the rest.
- Nobody asks for what can't be: a wish with `least` needs so many different foods in the crates, see `Wishes.fits()`.
- A full cart has all kits. A save from before (no `kits` in `cart.gifts`) keeps everything it had. `small_start.tscn` goes through all of it.

## The rail
Slips stand in a wooden rail along the counter's front edge, up to ten (`SPOTS`: the first five far apart, the others fill the gaps; when all are taken `_free_spot()` is -1 and nobody else may come).
- `whose(place)`: whose slip a place on the counter is in front of, the nearest one wins. Whoever has eaten doesn't count.
- Everybody pays at the foot of its own slip (`coins_place()`): little stacks side by side, no wider than the slip, so one sees from the pot who has paid. More for the same slip lies one row nearer. A new slip goes where no coins lie. The hand that pays goes over the slip, never through it (`_over` in `travelers/traveler.gd`); `film_pays` shows and measures that.
- With food in the hand that slip comes up a little (`Papers.offered`) and is before your eyes. Pointing at a slip itself, though it is out of reach, puts the food down before it (`goes_to`, asked by `kitchen.goes_to()`).
- `kitchen.strips`: hands put nothing down in the rail.

## Words on a slip
Hassan: "the entire theme is pixelated, but it needs to be read it." All of it is in `paper.gd`.
- Before your eyes: the name of the dish is the largest thing, all foods below it have one size, the answer is never larger than the name. A name too long for its line takes two.
- In the rail (`small`) a slip is a thumb high, so it has no words: the dish or a child's drawing, whose it is (its hood), and lines. The red one means it has answered.
- A new handwriting: a plain, open one with a heavy stroke, joined letters can't be read at this size. Lay it into `art/`, name it in `HANDS-LICENSE.txt`, and give it its lines in `TALL`, `DEEP`, `TIGHT`, `BIG` and `FIRM`; `BIG` makes its small letters as high as everybody's. Look at it with `film_orders.tscn`.

## How they liked it
Every page of the notebook counts who has eaten that dish: `ate = [loved it, found it all right, didn't like it]`, the same three as full, half and no price. `Meal.hearts(page)` makes 0 to 5 hearts of it, all right counts half.
- The same dish is the one with the same `Meal.key`, so it counts when it went wrong, too: burnt or too salty is still that dish. Who came back for a page counts there as long as it is `Meal.near`.
- The host counts (`counts`), `_counted` tells everybody. A page without `ate` is from an older save: one loved it.

## The pot over the travelers' fire

Whatever is in the pot between the logs is for everybody; the cooks' own behind the counter isn't (`side_pot.gd`). Each traveler takes one cup of it, on the way from the counter or while it waits on its log, and sits down with it. Good: 2 coins on top of its own order (`Worth.SIDE`, a child half). Not good: none, the rest goes into the fire, and the steam over the pot draws what was wrong. **What it thinks of its own order never changes because of it.**

- "Good" is only the second question of `Judge`, is it delicious. Too hot doesn't count, it cools in the cup, and neither does "fallen to pieces".
- Nobody goes while a cook is at the pot or left it less than 7 seconds ago, when something in it is raw, when it is only water, or to something its slip says it doesn't want. Who didn't like it tries again when a cook has changed the soup. Who liked it has had its cup.
- Two at most stand there. Children stay on the log and drink from their parent's cup. How all of that moves is `../travelers/cup.gd`; the host tastes and takes out what is in the cup (`SIDE_CUP`).
- On the slip a little cup steams, or it is poured out (`slips[n].side`).
- That fire is small (`KEEPS` in `../tripod/camp_tripod.gd`): the soup only stirs, hardly any of it boils away and nothing burns. It gets less by what is drunk, about 75 cups; then cooks fill it again.

## Somebody comes back for a dish
A page of the notebook that can be cooked here today may be ordered again: by the kind of traveler who loved it, from the next day on, and more seldom by others who heard of it (`_known` in `wishes.gd`; `COMES_BACK`, `HAS_HEARD`, `NOT_AGAIN`). Only one at a time, all others stay loose words.
- `slips[n].page_asked` is the page's key on every device, `e.remembers(n)` its dish. The slip draws it (`Paper._remember`), and the book on the cart's column hangs open there.
- Somebody who has walked very far (`fame/`) writes its slip like an order, with a star and its own hood on it. `slips[n].far` is its meal, `slips[n].yes` what it says if that was right, and then it pays `Worth.FAR` more. `_arrivals` asks `Fame.sends()` first who comes.
- `Meal.rough(dish)` is all that is ever shown of it: what went in, one to three pictures for a bit, some or a lot. No steps, no grams, nothing to tick off.
- `Meal.near(dish, that one)` judges it: cooked the same way, with what it was mostly made of. The little things may be others, and something new in it is fine.

## Somebody orders one meal and no other
About every fourth or fifth grown-up knows exactly what it wants: a Margherita, a cheeseburger with onion, or a pizza it has put together itself (`orders.gd`). Never two in a row, at most one waiting for each cook, not before the fourth wish of the first day. All others keep their loose words.
- **A new meal is one line**, in `Orders.ALL` or in the `part.gd` of its own folder:

```gdscript
var orders := {ribs_sauced = ["Ribs with sauce", ["roast", "kebab"], ["lamb_ribs", "tomato_sauce"]]}
#              its id         its name on the slip    what: the ways to make it     the foods that have to be in it, four at most
```

- It can be ordered as soon as the first `what` is in `makes` and every food is in the crates (`Evening.can()`), or can be made out of what is (`Orders.FROM`: falafel, patties, noodles). Nobody orders anything else.
- Where that is not enough, a fourth list: `["Oven", "hen"]` means one of these stations or things has to be there too. On the cord hangs a whole hen, but no drumstick out of a crate.
- Foods are names of the larder, or a group of `Orders.GROUPS` when several are one and the same for it (`cheese`, `mushroom`). `WORDS` and `SHOWN` are for those that are written or drawn under another name. What may always be in it though nobody wrote it down is in `ALWAYS` and `WITH`.
- `Orders.compare(dish, order)` looks at `dish.seen`: what one sees in it. A patty in there is a patty and no beef, a broth made of a chicken is no chicken (`dish.juice`).
- All of it: the price and 2 coins more, 3 for four foods or more (`Worth.ORDER`). One thing more in it: the price. One thing missing, or two too many: three quarters (`Worth.NEARLY`). Anything else is judged like every dish: good, but not what it wanted, half. Burnt, raw or dull counts as always.
- The slip shows the dish and its foods, after the answer a tick or a stroke at each of them (`Paper._list`). Never a cross.
- `orders.tscn` cooks every meal of the list by numbers, leaves out each food once and looks at its picture. `film_orders.tscn` draws the slips: look at a new one there. `film_ordered.tscn` is the same in the running game, with a real burger for the one who wants one.

## Children
Somebody big may bring a child or two (`travelers/`; its kind begins with `kid_`). A child has its own slip, food and coins like everybody, but:
- Its wishes are lines of `Kids.ALL`, nobody else has them, and it never gets a grown-up's line, a dish out of the notebook or two wishes at once. `say` is written with a finger, `draws` is only a drawing (`kid_drawings.png`, made by `tools/art/kid_drawings.py`; a new one goes to the end of `Kids.DRAWS` and of that script's `ALL`).
- `same = true`: the same as the big one. That is the dish the big one has had and liked, and before that whatever would be right for it (`Evening._means`). No child copies a wish for something sour or spicy.
- `Kids.MINDS`: nothing spicy or bitter, no big pieces in a bowl. `Kids.LOVES`: sweet is right whatever it asked for. `Kids.FINE`: mush is fine.
- It pays half (`Kids.PAYS`), rounded up, and its first love for a dish makes a page like anybody's.
- `Evening.may_bring()` says how many children fit just now. Who rests (`state` "resting") has eaten and waits for its family: no new wish for that one.

## The save
Written every morning, every two minutes and when somebody leaves. It has two halves: the cart (day, coins, what was bought, pages) works with every version; the table exactly as it was only counts for the same version. **Raise `config/version` with every version that players get**, or an old table is read by a new game.

## Rules for everything one sees
Nothing here may look like a cross: ropes side by side, plain discs for wheels, round knots, stripes one way. Coins show a spoon. Nothing is drawn by lot: the next thing somebody brings is always the next in the list, its price stays the same, and nobody owes anything.

## Tests

	godot --headless --fixed-fps 60 res://evening/tests/rules.tscn      # wishes, judging, names, prices
	godot --headless --fixed-fps 60 res://evening/tests/table.tscn      # does what is made well earn everything, and what is made badly not?
	godot --headless --fixed-fps 60 res://evening/tests/cart.tscn       # visits, coins, the notebook, a day, the lantern
	godot --headless --fixed-fps 60 res://evening/tests/save.tscn       # stop and go on, broken files, old carts
	godot --headless --fixed-fps 60 res://evening/tests/gifts.tscn      # bundles from the road to their place
	PART=endless godot --headless --fixed-fps 60 res://evening/tests/small_start.tscn      # the first morning, and every kit one by one. Also PART=journey, PART=stations, PART=saves, PART=moved
	godot --headless --fixed-fps 60 res://evening/tests/orders.tscn     # everything one can order: is it recognised, who orders what, how often, what it pays
	evening/tests/claim_two.sh                                          # one takes an order, the other sees whose it is
	evening/tests/orders_two.sh                                         # do friends at the same cart read the same order, and the same answer?
	evening/tests/small_four.sh [journey]                               # four cooks on a cart that begins with very little
	evening/tests/friends.sh                                            # four cooks at one cart with real hands, compared at the end
	xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://evening/tests/film.tscn -- OUT_DIR
	    # also film_gifts, film_cozy, film_lantern, film_phone, film_papers, film_kids, film_again, film_back, film_pays; film_cost says what all of it costs a phone
