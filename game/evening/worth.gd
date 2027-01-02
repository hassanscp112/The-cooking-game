class_name Worth
## Every number of the evening in one place: what a meal pays, what things cost, how many come. Change them here and nowhere else.

## coins for one dish that is what they asked for and delicious. Only how it was made counts, see "what" in cooking/dish.gd
const PRICE := {drink = 3, tea = 3, soup = 5, bread = 5, cold = 5, warm = 5, boiled = 6, noodles = 6, fried = 6, steamed = 7, kebab = 8, rice = 8, dolma = 8, masgouf = 9, roast = 9, pizza = 10}
const WORKED := ["soup", "cold", "warm", "boiled", "noodles", "fried", "steamed", "rice", "roast", "grilled"]
const MOST_WORK := 3
const USUAL := 5                          # and for what nobody has written down yet
const SIDE := 2                           # extra from everybody who takes a cup out of the pot over the campfire, if it is good; a child pays half
const SIDE_CUP := 220.0                   # millilitres in such a cup
const SIDE_LEAST := 450.0                 # grams: with less in it nobody dips
const SIDE_REST := 7.0                    # seconds a cook must have left it alone
const NEW_DISH := 3                       # extra, the first time somebody loves a dish
const ORDER := 2                          # extra for exactly what somebody has ordered, see orders.gd
const ORDER_LONG := 3                     # and when that were four foods or more
const FAR := 8                            # and extra from those who have walked very far for one meal, see fame/specials.gd
const NEARLY := 0.75                      # of the price, when one thing of it is missing and the rest is right

## how many come, and when: travelers/crowd.gd

## from which day on a slip may hold so many wishes at once
const TWO_FROM := 4
const THREE_FROM := 9

## salt in grams for 100 g of food, as agreed for all food (cooking/)
const SALT := {bland = 0.4, right = 0.6, much = 1.2, too_much = 1.6}
const RAW := 0.25                         # more than this share still hard
const BURNT := 0.10                       # or black
const MUSH := 0.60                        # or fallen to pieces
const MUDDY := 0.6                        # tastes that fight each other
const COLD := 38.0                        # degrees
const HOT := 82.0
const FEW := 45.0                         # grams: that was a spoonful, not a meal. One fried egg is a small one, 54

## what the words on the slips mean, measured on the soups one can cook (evening/tests/probe.gd); a bowl holds 800 grams
const THICK := [0.40, 1.0]                # two loaves in a pot
const THIN := [0.0, 0.16]
const CLEAR := [0.0, 0.52]                # few things in much water
const BRIM := [560.0, 99999.0]
const SMALL_BOWL := [0.0, 260.0]
const BIG_PIECE := [3.0, 99.0]            # centimetres
const SMALL_PIECE := [0.0, 1.8]
const SOFT_PIECE := [0.0, 2.5]
const WARM := [42.0, 200.0]               # degrees
const STEAMING := [62.0, 200.0]
const LUKEWARM := [38.0, 60.0]
const MILD := [0.0, 0.9]                  # grams of salt in 100

## What travelers bring, one after the other; two are always waiting by the road. What isn't in the game yet is left out.
##   id      its word in the save: never change one that is out there
##   look    its bundle (tools/art/gifts.py)            say     what is on the note, by hand
##   parts   the pieces of the kitchen it is, by title  makes   what one can cook with it, as in cooking/dish.gd
##   foods   sacks: what lies in the crates from then on (pantry/pantry.gd)
##   things  [kind, x, z, degrees, how much higher (a pile)] on the counter       cozy    only nice to look at, see cozy.gd
##   at      where it is set up: see PLACES in gifts.gd
##   after   not before that one, or those
##   shop    a shop of the village sells it, or all that is in it (see WARES below): travelers don't bring it any more. Bought, it is the same gift
##   brought what came along with it as long as travelers brought it. Now the butcher has that
##   in evening/kits.gd stands what belongs to those that are pieces of the first kitchen: a second board, a tray, the pots on the cart. A new cart hasn't got them
##   gone    nobody brings it any more, but older saves know it. Its line stays: the numbers of all things in crates are counted from here
## A cook earns about 60 coins on the first day and 150 to 250 later on: something small every few meals, something big about once a day.
const GIFTS := [
	{id = "beef", price = 5, look = "Sack", foods = ["meat"], at = "pantry", say = "Beef. It asked no questions, so I carried it."},
	{id = "bread", price = 5, look = "Crate", counter = "basket", say = "Two loaves and a bowl. I slept on one of them."},
	{id = "blades", price = 10, look = "Crate", at = "rest", say = "A cleaver and two knives. They make people so polite."},
	{id = "tray", price = 8, look = "Crate", parts = ["Trays"], at = "tray_stand", say = "A tray. Soup doesn't stay on my hood."},
	{id = "jug", price = 6, look = "Kettle", journey = true, at = "jug", say = "A jug and two bowls. The jug is the thirsty one."},
	{id = "saddle", price = 12, look = "Crate", journey = true, at = "saddle", say = "A saddle with two baskets. I carried it the wrong way round."},
	{id = "coals", price = 25, look = "Rice", counter = "pot", say = "A pot for your cart, and coals. They are still awake."},
	{id = "sack_1", shop = true, price = 5, look = "Sack", foods = ["black_pepper", "garlic", "potato", "oil"], at = "pantry", say = "Garlic, pepper, potatoes, oil. My eyes are still wet."},
	{id = "tea", shop = true, price = 20, look = "Kettle", parts = ["Tea"], makes = ["tea"], at = "tea", say = "A kettle and glasses. Too quiet for me alone."},
	{id = "bowls", shop = true, price = 8, look = "Crate", things = [["bowl", 1.255, -0.02, 40, 0.028], ["bowl", 1.255, 0.17, 100, 0.028], ["bowl", 1.255, 0.36, 200, 0.028]], at = "bowls", say = "Three more bowls. One of them wobbles."},
	{id = "mortar", shop = true, price = 40, look = "Mortar", parts = ["Mortars"], makes = ["cold"], at = "mortar", say = "A mortar. It is heavier than I am."},
	{id = "sack_2", shop = true, price = 12, look = "Sack", foods = ["spinach", "parsley", "lemon"], at = "pantry", say = "Something green, and lemons. I ate one like an apple."},
	{id = "cushions", price = 15, look = "Crate", cozy = true, at = "logs", say = "Cushions. The log is hard."},
	{id = "baskets", price = 10, look = "Crate", at = "baskets", say = "Baskets, one in the other. I forgot how many."},
	{id = "cream", price = 12, look = "Kettle", counter = "jug", say = "Cream. I walked very slowly."},
	{id = "second_board", price = 35, look = "Crate", at = "cutting", say = "A whole table with everything on it. I didn't dare to clear it."},
	{id = "sack_8", price = 18, look = "Sack", foods = ["aubergine", "dill", "pomegranate"], at = "pantry", say = "A purple one. And knock on the red ones, they rattle."},
	{id = "manqal", shop = true, price = 70, look = "Manqal", parts = ["Manqal"], makes = ["kebab"], brought = ["lamb", "tail_fat"], at = "manqal", say = "A manqal, for kebab. You need to fan it."},
	{id = "rods", price = 15, look = "Crate", parts = ["Fishing"], at = "pond", say = "Rods, for the pond. The fish and I don't talk any more."},
	{id = "pan", shop = true, price = 80, look = "Pan", parts = ["Frying"], makes = ["fried"], at = "pan", say = "A pan, and eggs. None of them hatched."},
	{id = "sack_3", shop = true, price = 18, look = "Sack", foods = ["lentils", "rice", "peas", "chickpeas", "turmeric"], at = "pantry", say = "Lentils, rice, peas, chickpeas. I counted them on the way."},
	{id = "lanterns", price = 25, look = "Crate", cozy = true, at = "lanterns", say = "Two lanterns. The third one is mine."},
	{id = "second_pot", price = 40, look = "Rice", at = "stoves", say = "One more pot, with its own table. Mine was lonely."},
	{id = "saws", price = 12, look = "Crate", at = "trunk", say = "Two saws, for the trees that fell over there."},
	{id = "barrow", price = 15, look = "Crate", at = "barrow", say = "A wheelbarrow, in pieces. I rode in it until the hill."},
	{id = "flour", shop = true, price = 110, look = "Flour", parts = ["Bakery"], makes = ["bread"], foods = ["flour"], at = "flour", say = "Flour. Do not sneeze."},
	{id = "board", price = 12, gone = true, things = [["board", 0.05, 0.20, 90], ["knife", -0.32, 0.30, 180]]},
	{id = "bowls_2", shop = true, price = 20, look = "Crate", things = [["bowl", 1.065, 0.36, 70, 0.028], ["bowl", 1.255, -0.02, 10, 0.053], ["bowl", 1.255, 0.17, 130, 0.053], ["bowl", 1.255, 0.36, 250, 0.053]], at = "bowls", say = "Four more bowls. The rain washed them."},
	{id = "sack_4", shop = true, price = 22, look = "Sack", foods = ["tomato", "beetroot", "chili", "pepper"], at = "pantry", say = "Everything red I could find."},
	{id = "sack_7", shop = true, price = 24, look = "Sack", foods = ["cucumber", "aubergine", "dill", "pomegranate"], at = "pantry", say = "Cucumbers, and a purple one. Knock on the red ones, they rattle."},
	{id = "tannour", price = 150, look = "Oven", parts = ["Tannour"], makes = ["bread"], at = "tannour", after = "flour", say = "A clay oven. Bread sticks to its wall. So did I."},
	{id = "saj", price = 180, look = "Saj", parts = ["Saj"], makes = ["bread"], at = "saj", after = "flour", say = "A bread iron. I wore it as a hat."},
	{id = "rice", price = 190, look = "Rice", parts = ["Dolma"], makes = ["rice", "dolma"], foods = ["rice"], at = "rice", say = "Rice, and the widest pot I ever carried."},
	{id = "cloths", price = 30, look = "Crate", cozy = true, at = "cloth", say = "A cloth for your cart. It was my curtain."},
	{id = "masgouf", price = 220, look = "Masgouf", parts = ["Seafood"], makes = ["masgouf"], foods = ["carp", "shrimp"], at = "masgouf", say = "An iron ring and a tray, for a whole big fish."},
	{id = "sack_5", shop = true, price = 30, look = "Sack", foods = ["chicken", "bone"], at = "pantry", say = "Chicken, and bones. A cat followed me the whole way."},
	{id = "roast", price = 250, look = "Spit", parts = ["Roast"], makes = ["roast"], at = "roast", say = "A pole, a cord and a leg of lamb. Give it a spin."},
	{id = "mittens", price = 35, look = "Crate", cozy = true, at = "mittens", say = "Mittens, a colour for each of you. I only have one hand left."},
	{id = "sack_6", shop = true, price = 35, look = "Sack", foods = ["pumpkin", "honey", "flour"], at = "pantry", say = "A pumpkin and honey. The bees know where I live."},
	{id = "oven", price = 360, look = "Oven", parts = ["Oven", "Pizzas"], makes = ["pizza", "bread"], foods = ["sujuk"], at = "oven", after = "flour", say = "An oven. My back wants to talk to you."},
]


static func gift(id: String) -> Dictionary:
	if id.begins_with(BOUGHT):                               # a food from a shop, see WARES
		var w: Dictionary = WARES.get(id.trim_prefix(BOUGHT), {})
		return {id = id, price = w.price, foods = [id.trim_prefix(BOUGHT)]} if w and not w.has("gift") else {}
	for g: Dictionary in gifts():
		if g.id == id:
			return g
	return {}


## What the shops of the small village sell, see market/. More places will come, and more shops: then a gift moves in there, `shop = true`.
##   price   for everything one press takes. It never changes
##   lot     how much that is: pieces of what lies in a crate at the cart (a kilo, a bunch), or the grams and millilitres in a bag, a flask or a bowl
##   says    the word under the dot: "A kilo of tomatoes". It says honestly how much it is, look at `mass` on the food's card
##   gift    a station or bowls from the list above, sold once; it waits at the cart, tied up and paid. `called`: the word on its tag
##   tag     what no basket holds: one buys its tag, again and again, and it lies at its station then
## On a journey one gets exactly what one carries home, and comes again when it is used up (Stock.counts). In the endless game the first one paid fills its
## crate for good. Once bought, a food is kept as "food_garlic" beside the gifts: then the cart has a crate for it.
## The order of places: the beginnings here, the rest in a larger village, a town and the capital
const BOUGHT := "food_"
const WARES := {
	onion = {shop = "grocery", price = 1, lot = 3, says = "A kilo of onions"}, carrot = {shop = "grocery", price = 1, lot = 4, says = "A kilo of carrots"},
	potato = {shop = "grocery", price = 1, lot = 4, says = "A kilo of potatoes"}, beetroot = {shop = "grocery", price = 1, lot = 4, says = "A kilo of beetroot"},
	tomato = {shop = "grocery", price = 1, lot = 4, says = "A kilo of tomatoes"}, cucumber = {shop = "grocery", price = 1, lot = 4, says = "A kilo of cucumbers"},
	pepper = {shop = "grocery", price = 2, lot = 6, says = "A kilo of peppers"}, lemon = {shop = "grocery", price = 2, lot = 5, says = "A kilo of lemons"},
	mushroom = {shop = "grocery", price = 2, lot = 9, says = "A kilo of mushrooms"}, pumpkin = {shop = "grocery", price = 2, lot = 1, says = "A pumpkin"},
	garlic = {shop = "grocery", price = 1, lot = 5, says = "A string of garlic"}, chili = {shop = "grocery", price = 1, lot = 6, says = "A handful of chilies"},
	spinach = {shop = "grocery", price = 1, lot = 3, says = "A bundle of spinach"}, parsley = {shop = "grocery", price = 1, lot = 3, says = "A bundle of parsley"},
	lentils = {shop = "grocery", price = 2, lot = 500.0, says = "A bag of lentils"}, peas = {shop = "grocery", price = 2, lot = 500.0, says = "A bag of peas"},
	chickpeas = {shop = "grocery", price = 2, lot = 500.0, says = "A bag of chickpeas", thing = "chickpea_sack"},
	flour = {shop = "grocery", price = 2, lot = 500.0, says = "A bag of flour"}, salt = {shop = "grocery", price = 1, lot = 300.0, says = "A bowl of salt"},
	black_pepper = {shop = "grocery", price = 2, lot = 100.0, says = "A bowl of pepper"}, turmeric = {shop = "grocery", price = 2, lot = 100.0, says = "A bowl of turmeric"},
	oil = {shop = "grocery", price = 3, lot = 380.0, says = "A flask of oil"}, honey = {shop = "grocery", price = 4, lot = 620.0, says = "A pot of honey"},
	# what has its place at a station, and is no crate of the pantry: pan/store.gd
	egg = {shop = "grocery", price = 1, lot = 6, station = "Frying", says = "Six eggs"}, dihn = {shop = "grocery", price = 2, lot = 10.0, station = "Frying", thing = "butter_pot", says = "A pot of butter"},
	mortar_box = {shop = "grocery", price = 4, lot = 1.0, station = "Mortars", thing = "mortar_box", brings = ["lemon_juice"], says = "A box for the mortar"},
	charcoal = {shop = "grocery", price = 2, lot = 45.0, station = "Manqal", thing = "charcoal", says = "A basket of charcoal"},
	bone = {shop = "butcher", price = 1, lot = 3, says = "A kilo of soup bones"}, tail_fat = {shop = "butcher", price = 2, lot = 2, says = "Half a kilo of tail fat"},
	meat = {shop = "butcher", price = 4, lot = 1, says = "A big piece of beef"}, lamb = {shop = "butcher", price = 3, lot = 1, says = "A piece of lamb"},
	chicken = {shop = "butcher", price = 3, lot = 2, says = "Two pieces of chicken"},
	chicken_fillet = {shop = "butcher", price = 2, lot = 2, says = "Two chicken fillets"}, liver = {shop = "butcher", price = 2, lot = 1, says = "A piece of liver"},
	beef_shank = {shop = "butcher", price = 3, lot = 1, says = "A slice of beef shank"}, lamb_shank = {shop = "butcher", price = 3, lot = 1, says = "A lamb shank"},
	sausage = {shop = "butcher", price = 3, lot = 1, says = "A ring of sausage"},
	bowls = {shop = "gear", price = 8, gift = "bowls", called = "Three bowls"}, bowls_2 = {shop = "gear", price = 20, gift = "bowls_2", called = "Four bowls"},
	tea = {shop = "gear", price = 20, gift = "tea", called = "Tea kettle"}, mortar = {shop = "gear", price = 40, gift = "mortar", called = "Mortar"}, manqal = {shop = "gear", price = 60, gift = "manqal", called = "Kebab grill"},
	pan = {shop = "gear", price = 80, gift = "pan", called = "Frying pan"}, flour_table = {shop = "gear", price = 110, gift = "flour", called = "Baking table"},
	# from far away. Travelers bring it the first time, and after that the trader has it on the cart, and the farmer leaves a box of one or two of these in the
	# village (trader/rounds.gd). Only what the camp has a place for already. `meat`: that one lies at the butcher's
	aubergine = {shop = "trader", price = 2, lot = 3, says = "A kilo of aubergines"}, dill = {shop = "trader", price = 1, lot = 3, says = "A bundle of dill"},
	pomegranate = {shop = "trader", price = 2, lot = 2, says = "Two pomegranates"}, rice = {shop = "trader", price = 2, lot = 500.0, says = "A bag of rice"},
	cheese_block = {shop = "trader", price = 4, lot = 1, says = "A block of cheese"}, shrimp = {shop = "trader", price = 3, lot = 12, says = "A scoop of shrimp"},
	tea_tin = {shop = "trader", price = 3, lot = 600.0, thing = "tea_tin", says = "A tin of tea"}, sugar_bowl = {shop = "trader", price = 1, lot = 500.0, thing = "sugar_bowl", says = "A bowl of sugar"},
	cardamom = {shop = "trader", price = 2, lot = 120.0, thing = "cardamom", says = "A bowl of cardamom"}, cinnamon = {shop = "trader", price = 2, lot = 150.0, thing = "cinnamon", says = "A bowl of cinnamon"},
	noomi = {shop = "trader", price = 2, lot = 240.0, thing = "noomi", says = "A bowl of dried limes"}, sumac_bowl = {shop = "trader", price = 2, lot = 150.0, thing = "sumac_bowl", says = "A bowl of sumac"},
	tahini_jug = {shop = "trader", price = 3, lot = 270.0, thing = "tahini_jug", says = "A jug of tahini"}, yogurt_jug = {shop = "trader", price = 2, lot = 270.0, thing = "yogurt_jug", says = "A jug of yogurt"},
	rub_bowl = {shop = "trader", price = 2, lot = 200.0, thing = "rub_bowl", says = "A bowl of spice rub"}, bbq_pot = {shop = "trader", price = 3, lot = 620.0, thing = "bbq_pot", says = "A crock of barbecue sauce"},
	# what belongs to the big stations: the fish grill, dolma, pizza, noodles and shawarma
	tamarind_bowl = {shop = "trader", price = 2, lot = 190.0, thing = "tamarind_bowl", says = "A bowl of tamarind"}, amba_bowl = {shop = "trader", price = 2, lot = 190.0, thing = "amba_bowl", says = "A bowl of amba"},
	onion_bowl = {shop = "trader", price = 1, lot = 1300.0, thing = "onion_bowl", says = "A bowl of sumac onions"}, pickle_bowl = {shop = "trader", price = 2, lot = 1300.0, thing = "pickle_bowl", says = "A bowl of pickles"},
	sauce_pot = {shop = "trader", price = 2, lot = 760.0, thing = "sauce_pot", says = "A pot of masgouf sauce"}, sauce_jug = {shop = "trader", price = 3, lot = 3060.0, thing = "sauce_jug", says = "A jug of dolma sauce"},
	saffron_cup = {shop = "trader", price = 3, lot = 70.0, thing = "saffron_cup", says = "A cup of saffron water"}, sauce_crock = {shop = "trader", price = 3, lot = 2300.0, thing = "sauce_crock", says = "A crock of tomato sauce"},
	scallions = {shop = "trader", price = 1, lot = 500.0, thing = "scallions", says = "A bowl of spring onions"}, bun_bottom = {shop = "trader", price = 1, lot = 4, thing = "bun_basket", says = "A basket with four buns"},
	marinated_beef = {shop = "trader", price = 6, lot = 1, meat = true, says = "Marinated beef for the spit"}, marinated_chicken = {shop = "trader", price = 5, lot = 1, meat = true, says = "Marinated chicken for the spit"},
	# and what they hand out piece by piece, see Stock.pile()
	dolma_basket = {shop = "trader", price = 4, lot = 1.0, station = "DolmaStation", thing = "dolma_basket", brings = [], says = "Leaves and more for dolma"}, pizza_basket = {shop = "trader", price = 4, lot = 1.0, station = "Pizzas", thing = "pizza_basket", brings = [], says = "Cheese and toppings"},
	flatbread = {shop = "trader", price = 1, lot = 6, station = "Bakery", thing = "bread_basket", says = "Six flatbreads"},
	lamb_leg = {shop = "trader", price = 6, lot = 1, meat = true, station = "Roast", says = "A leg of lamb for the cord"},
	# too big for a basket: its tag is, and the animal lies on the meat cart afterwards
	sheep = {shop = "trader", price = 15, lot = 1, meat = true, station = "Animals", tag = "Sheep", says = "A whole sheep"}, goat = {shop = "trader", price = 14, lot = 1, meat = true, station = "Animals", tag = "Goat", says = "A whole goat"},
	calf = {shop = "trader", price = 20, lot = 1, meat = true, station = "Animals", tag = "Calf", says = "A whole calf"}, hen = {shop = "trader", price = 6, lot = 2, meat = true, station = "Animals", tag = "Two hens", says = "Two hens"},
	duck = {shop = "trader", price = 4, lot = 1, meat = true, station = "Animals", tag = "Duck", says = "A duck"}, turkey = {shop = "trader", price = 7, lot = 1, meat = true, station = "Animals", tag = "Turkey", says = "A turkey"},
	tomahawk = {shop = "trader", price = 4, lot = 1, meat = true, says = "A tomahawk steak"}, short_ribs = {shop = "trader", price = 5, lot = 1, meat = true, says = "A piece of short ribs"},
	brisket = {shop = "trader", price = 6, lot = 1, meat = true, says = "A piece of brisket"}, lamb_rack = {shop = "trader", price = 5, lot = 1, meat = true, says = "A rack of lamb"},
	turkey_drum = {shop = "trader", price = 3, lot = 1, meat = true, says = "A turkey leg"}, quail = {shop = "trader", price = 3, lot = 1, meat = true, says = "A quail"},
	hen_wing = {shop = "trader", price = 2, lot = 4, meat = true, says = "Four chicken wings"}, venison = {shop = "trader", price = 4, lot = 1, meat = true, says = "A piece of venison"},
	camel = {shop = "trader", price = 6, lot = 1, meat = true, says = "A piece of camel"}, pastirma = {shop = "trader", price = 5, lot = 1, meat = true, says = "A piece of pastirma"},
	sujuk = {shop = "trader", price = 3, lot = 2, meat = true, says = "Two sujuk"},
	# what stands on the stall from far away, see east/
	ginger = {shop = "trader", price = 1, lot = 3, says = "A hand of ginger"}, cabbage = {shop = "trader", price = 1, lot = 1, says = "A Chinese cabbage"}, tofu = {shop = "trader", price = 2, lot = 2, says = "Two blocks of tofu"},
	rice_noodles = {shop = "trader", price = 2, lot = 4, says = "A pack of rice noodles"}, sesame_oil = {shop = "trader", price = 4, lot = 240.0, says = "A bottle of sesame oil"},
	star_anise = {shop = "trader", price = 2, lot = 12, says = "A bag of star anise"}, sichuan_pepper = {shop = "trader", price = 2, lot = 60.0, says = "A bag of Sichuan pepper"},
}


## the bag, the flask or the bowl it is sold in, "" for what one takes as it is
static func vessel(id: String) -> String:
	return ware(id).get("thing", Pantry.lines().get(id, {}).get("thing", "")) if not tagged(id) else ""


## is it a tag that one lays on the plate for it?
static func tagged(id: String) -> bool:
	return ware(id).has("gift") or ware(id).has("tag")


static func meat(id: String) -> bool:
	return ware(id).get("shop", "") == "butcher" or ware(id).has("meat")


## Can one get more of this somewhere? Only then does it run out on a journey: nobody may stand before a jar that stays empty for ever. `what`: a food,
## or what is in a sack or a jar. Fish one catches
static func comes_again(what: String) -> bool:
	if _again.is_empty():
		_again = {carp = true}
		for id: String in WARES:
			_again[id] = true
			for k: String in Stock.own_of(Cards.all.get(vessel(id), {})).keys() + WARES[id].get("brings", []):
				_again[k] = true
	return _again.has(what)


static var _again := {}


## so many things a press takes off the shelf
static func pieces(id: String) -> int:
	return 1 if tagged(id) or ware(id).has("cut") or vessel(id) else maxi(1, int(ware(id).get("lot", 1)))


## and what so many of them cost. A part of a kilo costs as much as the kilo
static func cost(id: String, n: int) -> int:
	return ceili(n / float(pieces(id))) * int(ware(id).get("price", 0))


## these, and what other folders bring by themselves: `var gift := {id = "saw", price = 10, look = "Crate", ...}` in their part.gd
static func gifts() -> Array:
	if _gifts.is_empty():
		_gifts = GIFTS.duplicate()
		for p in Plugs.all():
			for g: Variant in [p.get("gift")] + (p.get("gifts") if p.get("gifts") is Array else []):
				if not (g is Dictionary and g.has("id") and g.has("price")):
					continue
				var more: Dictionary = g.merged({parts = [p.title], look = "Crate", say = ""})
				var i := 0
				while i < _gifts.size() and _gifts[i].price <= more.price:
					i += 1
				_gifts.insert(i, more)
	return _gifts


static var _gifts := []


## Today's cut: the one thing at the butcher's that is used up. One piece a day, always in this order, so one can plan for it. The foods are made
## in animals/part.gd. A good dish with enough of it in it pays CUT_PAYS more; one piece is enough for a full pot
const CUTS := [["cut_hen", 5], ["cut_lamb_ribs", 6], ["cut_duck", 6], ["cut_veal_shoulder", 8], ["cut_lamb_leg", 9], ["cut_goat_shoulder", 6], ["cut_goat_leg", 7]]
const CUT_PAYS := 2
const CUT_SHARE := 0.05                   # how much of the piece has to be in 100 g, see Larder.line()


## which one it is on this day of the game
static func cut_of(day: int) -> String:
	return CUTS[posmod(day - 1, CUTS.size())][0]


## what a shop knows about one of its wares, {} if no shop has it
static func ware(id: String) -> Dictionary:
	for c: Array in CUTS:
		if c[0] == id:
			return {shop = "butcher", price = c[1], cut = true}
	return WARES.get(id, {})


## Where food runs out: what each way of cooking can't do without, one of every list. Names of foods, of groups (Judge.GROUPS), and of sacks and tins as they are
## in WARES. What isn't here can be made of whatever the forest and the pond give for nothing: soup always, and fish over the fire
const NEEDS := {
	tea = [["tea_tin"]], bread = [["flour", "dough"]], noodles = [["flour", "dough", "noodles", "rice_noodles"]], pizza = [["flour", "dough"]], rice = [["rice"]], dolma = [["rice"], ["dolma_basket"]],
	burger = [["meat"], ["bread", "flour"]], shawarma = [["marinated_beef", "marinated_chicken"]], kebab = [["meat"]], roast = [["meat"]],
	fried = [["egg", "meat", "fish", "root", "mushroom", "aubergine", "tomato", "pepper", "chickpeas", "cabbage", "tofu", "rice_noodles"]], cold = [["cucumber", "tomato", "chickpeas", "yogurt", "tahini", "aubergine", "root", "green"]],
	grilled = [["meat", "fish", "aubergine", "pepper", "mushroom", "tofu"]], ribs = [["lamb_ribs", "short_ribs", "lamb_rack"]], steak = [["beef", "venison", "camel"]], barbecue = [["meat"]],
}


static func can_make(what: String, foods: Array) -> bool:
	return NEEDS.get(what, []).all(func(one: Array) -> bool: return one.any(func(g: String) -> bool: return Wishes.there(g, foods)))


## what one can buy there. "" for all shops
static func for_sale(shop := "") -> Array:
	return WARES.keys().map(func(id: StringName) -> String: return String(id)).filter(func(id: String) -> bool: return shop in ["", WARES[id].shop] and (WARES[id].has("gift") or Pantry.lines().has(id) or Cards.all.has(WARES[id].get("thing", id if WARES[id].has("station") else ""))))


static func price(what: String) -> int:
	return PRICE.get(what, dishes().get(what, {}).get("coins", USUAL))


## What a dish is worth on top of that because somebody took trouble over it, whatever it is: 0 to MOST_WORK coins. Burgers, pizzas and dolma are paid for it already
static func work(d: Dictionary) -> int:
	if d.get("what", "") not in WORKED:
		return 0
	var many := Meal.foods(d).size()
	var w := int(many >= 4) + int(many >= 6)
	w += int(d.get("crisp", 0.0) > 0.35) + int(d.get("also", []).size() + maxi(0, d.get("parts", []).size() - 1) > 0)      # a crust, or two ways of cooking in one dish
	var form: String = d.get("form", "")
	if form:
		w += 0 if form in ["omelette", "custard", "piece of dough"] else 1 if form in ["pancake", "patty", "ball", "meatball", "loaf", "cake"] else 2
	return mini(w, MOST_WORK)


## What other folders can cook that isn't in here, in their part.gd. `what` is the word their eats() gives:
##   var dishes := {burger = {coins = 8, word = "a burger", names = ["Stack", "Bun"], wishes = {
##       smash = {say = "Something flat that was round before."}, high = {say = "...", want = {what = ["burger"], least = 4}, from = 3}}}}
## `names`: the second half of the names the notebook thinks of. `wishes`: as in wishes.gd; without `want` any of these will do
static func dishes() -> Dictionary:
	if _dishes.is_empty():
		_dishes = {"": {}}                                   # asked once
		_dishes.merge(Plugs.lines("dishes"))
	return _dishes


static var _dishes := {}

