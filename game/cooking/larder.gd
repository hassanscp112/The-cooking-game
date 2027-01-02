class_name Larder
## Every ingredient, one line each: how it tastes, how long it takes, what is in it. The same line counts in a pot, over coals,
## in a pan, in dough or raw on a plate. A new ingredient needs a line here and nothing else of the rules.
##
## tastes  what 100 g of it bring, done: salt in grams, everything else in units (1 unit in 100 g of a dish: clearly there, see Flavour)
## raw     the same while it is raw, where that is different (an onion bites). Mixed with `tastes` until it is done
## over    and when it is far overdone (spinach turns bitter)
## secs    until a piece 15 mm thick is done in boiling soup. Thin ones sooner, thick ones up to 1.7 times as long, see time().
##         Never more than 105: nobody waits longer than three minutes. 0: there is nothing to cook
## lasts   how many times as long it takes from done to falling apart. 99: it never goes bad
## fat     millilitres of fat in 100 g
## wet     millilitres of juice in 100 g
## risky   raw, it can't be eaten
## fills   how filling 100 g are: 0 water, 1 vegetables, 2 meat and bread, 3 lentils and rice
## soaks   how many millilitres of soup or oil 100 g can take up
## gives   what part of its taste goes into the soup by the time it is done
## falls   boiled longer than this (see Morsel.done: 1 is just right, 2 the end) it falls to pieces when somebody stirs, see Stew. 0: never
## fresh   good to eat without any cooking, on a plate; in a hot soup it still counts as raw
## stews   what long cooking does to it. "always": it only gets softer and sweeter, a soft onion is a good onion. "soup": as long as it swims in one,
##         meat falls off its bone and egg sets; over a fire it dries out. "": it turns to mush, so put noodles and dumplings in late.
##         What else is wrong with it then says its own taste (`over`), or it is black
## flows   it is poured: one gram of it is one millilitre in a Brew. Of everything else the soup only holds the juice
##
## How it looks and feels while it cooks (limp, melts, runs, renders, skin, curls, clear, rings, toasts) follows from these numbers. Where it doesn't,
## the word stands here as well: see cooking/nature.gd
##
## Never in here: pork, alcohol, vinegar, cloves, nutmeg, anything from the sea but fish with scales and shrimp.

const NOODLES := ["noodles", "rice_noodles"]
const PLAIN := {tastes = {}, raw = {}, over = {}, secs = 0.0, lasts = 2.5, fat = 0.0, wet = 0.0, risky = false, fills = 1.0, soaks = 0.0, gives = 0.6, falls = 0.0, fresh = false, stews = "always", flows = false}

const ALL := {
	# ---- cut with the knife
	carrot = {tastes = {sweet = 4.0}, falls = 1.75, secs = 45.0, wet = 60.0, fresh = true, limp = 0.30},
	onion = {tastes = {sweet = 4.0, savoury = 3.0}, raw = {spicy = 4.0, savoury = 2.0}, falls = 1.45, secs = 40.0, lasts = 2.0, wet = 70.0, gives = 0.8, fresh = true, limp = 0.95, clear = 1.0, rings = true},
	mushroom = {tastes = {savoury = 5.0}, secs = 30.0, lasts = 3.0, wet = 80.0, soaks = 10.0, fresh = true, limp = 0.45},
	potato = {tastes = {sweet = 0.5}, falls = 1.35, secs = 60.0, lasts = 1.8, wet = 40.0, fills = 2.0, soaks = 25.0, gives = 0.3, limp = 0.15},
	beetroot = {tastes = {sweet = 4.0, savoury = 1.0}, falls = 1.8, secs = 70.0, lasts = 3.0, wet = 60.0},
	tomato = {tastes = {sour = 3.5, sweet = 2.0, savoury = 2.0}, falls = 1.15, secs = 30.0, lasts = 1.8, wet = 85.0, gives = 0.9, fresh = true, limp = 1.0, melts = 0.62, skin = "splits"},
	pumpkin = {tastes = {sweet = 5.0}, falls = 1.3, secs = 50.0, lasts = 1.6, wet = 60.0, gives = 0.8, limp = 0.55},
	garlic = {tastes = {savoury = 14.0, sweet = 3.0}, raw = {spicy = 14.0, savoury = 8.0}, secs = 20.0, lasts = 3.0, wet = 40.0, gives = 0.9, fresh = true, limp = 0.35, clear = 0.6},
	chili = {tastes = {spicy = 36.0, sweet = 1.0}, secs = 20.0, lasts = 4.0, wet = 60.0, gives = 0.9, fresh = true, limp = 0.75, skin = "blisters"},
	pepper = {tastes = {sweet = 4.0, savoury = 1.0}, secs = 35.0, wet = 75.0, fresh = true, limp = 0.85, skin = "blisters"},
	spinach = {tastes = {savoury = 1.5, fragrant = 1.0}, over = {bitter = 4.0}, secs = 10.0, lasts = 4.0, wet = 80.0, gives = 0.7, fresh = true},
	parsley = {tastes = {fragrant = 10.0}, over = {bitter = 1.0}, secs = 6.0, lasts = 3.0, wet = 60.0, gives = 0.9, fresh = true},
	lemon = {tastes = {sour = 16.0, fragrant = 2.0}, over = {sour = 14.0, bitter = 4.0}, secs = 20.0, lasts = 4.0, wet = 60.0, gives = 1.0, fresh = true, limp = 0.35},
	aubergine = {tastes = {savoury = 1.5}, raw = {bitter = 3.0}, falls = 1.4, secs = 40.0, wet = 70.0, soaks = 45.0, limp = 0.90, skin = "blisters"},
	aubergine_flesh = {tastes = {savoury = 2.5, smoky = 3.0, sweet = 1.0}, falls = 0.6, secs = 20.0, wet = 75.0, soaks = 30.0, limp = 1.0, mashes = 0.95},
	zucchini = {tastes = {sweet = 1.5}, falls = 1.4, secs = 25.0, lasts = 2.0, wet = 85.0, soaks = 10.0, limp = 0.80, clear = 0.5},
	cucumber = {tastes = {fragrant = 1.0}, secs = 25.0, wet = 90.0, fresh = true},
	ginger = {tastes = {spicy = 9.0, fragrant = 16.0, sweet = 1.5}, raw = {spicy = 22.0, fragrant = 14.0}, secs = 35.0, lasts = 5.0, wet = 60.0, gives = 0.8, fresh = true, limp = 0.15},
	cabbage = {tastes = {sweet = 3.0, savoury = 1.0}, raw = {sweet = 1.0, spicy = 0.6}, over = {bitter = 1.0}, secs = 22.0, lasts = 3.5, wet = 85.0, gives = 0.6, fresh = true},
	star_anise = {tastes = {fragrant = 170.0, sweet = 22.0}, over = {bitter = 30.0}, secs = 60.0, lasts = 8.0, wet = 8.0, gives = 0.85, limp = 0.0},
	tofu = {tastes = {savoury = 1.5, sweet = 0.4}, secs = 9.0, lasts = 20.0, fat = 5.0, wet = 74.0, fills = 2.0, soaks = 22.0, gives = 0.2, falls = 3.2, fresh = true, stews = "always", limp = 0.10, mashes = 0.80},
	sujuk = {tastes = {savoury = 9.0, salt = 2.2, spicy = 3.5, fragrant = 3.0}, secs = 70.0, lasts = 3.0, fat = 30.0, wet = 45.0, fills = 2.2, fresh = true, stews = "soup", limp = 0.15, renders = 15.0, curls = 1.0},
	black_olives = {tastes = {salt = 2.4, savoury = 4.0, bitter = 1.5, fragrant = 1.0}, secs = 40.0, lasts = 6.0, fat = 14.0, wet = 60.0, fresh = true},
	green_olives = {tastes = {salt = 2.8, sour = 2.0, bitter = 2.0, savoury = 2.0}, secs = 40.0, lasts = 6.0, fat = 12.0, wet = 65.0, fresh = true},
	corn = {tastes = {sweet = 6.0}, secs = 20.0, lasts = 4.0, wet = 65.0, fills = 1.8, gives = 0.3, fresh = true, limp = 0.1, toasts = 0.5},
	basil = {tastes = {fragrant = 16.0, sweet = 1.0}, over = {fragrant = 4.0, bitter = 1.5}, secs = 6.0, lasts = 3.0, wet = 70.0, gives = 0.9, fresh = true},
	vine_leaf = {tastes = {sour = 3.0, fragrant = 1.0, salt = 1.5}, secs = 60.0, lasts = 3.0, wet = 40.0},
	pomegranate = {tastes = {sour = 5.0, sweet = 6.0}, secs = 50.0, lasts = 6.0, wet = 60.0, fresh = true, limp = 0.35},
	cloudberry = {tastes = {sour = 6.0, sweet = 9.0, fragrant = 7.0}, secs = 12.0, lasts = 99.0, wet = 85.0, gives = 0.9, fresh = true, runs = 0.9, slow = 3.2},      # soft berries: they give way to a thick amber sauce
	pomegranate_rind = {tastes = {bitter = 14.0}, secs = 40.0, lasts = 9.0, wet = 30.0},      # nobody eats that
	falafel = {tastes = {savoury = 2.5, fragrant = 1.0}, raw = {bitter = 1.0}, secs = 38.0, lasts = 2.5, fat = 3.0, wet = 45.0, fills = 3.0, soaks = 14.0, stews = ""},      # what it was mixed from counts, see Falafel.mix
	# ---- out of the forest
	chanterelle = {tastes = {savoury = 5.0, spicy = 1.5, fragrant = 2.0}, secs = 25.0, lasts = 3.0, wet = 70.0, limp = 0.5},
	penny_bun = {tastes = {savoury = 11.0, fragrant = 1.0}, secs = 35.0, lasts = 3.0, wet = 70.0, gives = 0.8, limp = 0.5},
	oyster_mushroom = {tastes = {savoury = 6.0}, secs = 20.0, lasts = 3.0, wet = 65.0, limp = 0.75},
	truffle = {tastes = {savoury = 12.0, fragrant = 14.0}, secs = 30.0, lasts = 3.0, wet = 50.0, gives = 0.8, fresh = true, limp = 0.1},
	desert_truffle = {tastes = {savoury = 11.0, fragrant = 20.0}, secs = 40.0, lasts = 4.0, wet = 55.0, gives = 0.7, fills = 1.4, fresh = true, limp = 0.14},      # from the desert, see rare/README.md
	scallion = {tastes = {savoury = 2.0, fragrant = 5.0, spicy = 1.5}, secs = 6.0, lasts = 3.0, wet = 70.0, gives = 0.9, fresh = true, limp = 1.0},
	mint = {tastes = {fragrant = 14.0}, over = {fragrant = 2.0, bitter = 2.0}, secs = 6.0, lasts = 3.0, wet = 60.0, gives = 0.9, fresh = true},
	dill = {tastes = {fragrant = 12.0}, over = {fragrant = 2.0}, secs = 6.0, lasts = 3.0, wet = 60.0, gives = 0.9, fresh = true},
	thyme = {tastes = {fragrant = 18.0, bitter = 1.0}, secs = 30.0, lasts = 8.0, wet = 30.0, gives = 0.9},
	wild_garlic = {tastes = {savoury = 6.0, fragrant = 6.0}, over = {savoury = 1.0, bitter = 1.0}, secs = 8.0, lasts = 3.0, wet = 70.0, gives = 0.9, fresh = true},
	sorrel = {tastes = {sour = 10.0, fragrant = 2.0}, secs = 8.0, lasts = 4.0, wet = 80.0, gives = 0.9, fresh = true},
	# ---- meat, fish, egg
	beef = {tastes = {savoury = 7.0}, raw = {savoury = 2.0}, falls = 1.6, secs = 90.0, lasts = 3.0, fat = 12.0, wet = 45.0, risky = true, fills = 2.0, stews = "soup"},
	marinated_beef = {tastes = {savoury = 7.0, sour = 1.5, salt = 0.9, spicy = 1.0, fragrant = 3.0}, raw = {savoury = 2.0, sour = 2.0, salt = 0.9, spicy = 1.0, fragrant = 3.0}, falls = 1.6, secs = 90.0, lasts = 3.0, fat = 14.0, wet = 45.0, risky = true, fills = 2.0, stews = "soup"},      # in yogurt, salt and spices, for the shawarma
	lamb = {tastes = {savoury = 8.0, fragrant = 1.0}, raw = {savoury = 2.0}, falls = 1.6, secs = 80.0, lasts = 3.0, fat = 16.0, wet = 45.0, risky = true, fills = 2.0, stews = "soup"},
	lamb_ribs = {tastes = {savoury = 9.0, fragrant = 1.0}, raw = {savoury = 2.0}, secs = 100.0, lasts = 5.0, fat = 22.0, wet = 35.0, risky = true, fills = 2.0, stews = "soup"},
	patty = {tastes = {savoury = 7.5, fragrant = 0.5}, raw = {savoury = 2.0}, secs = 62.0, lasts = 2.6, fat = 21.0, wet = 45.0, risky = true, fills = 2.0, stews = "soup", curls = 0.0},      # minced beef and a little fat of the tail
	tail_fat = {tastes = {savoury = 2.0, fragrant = 1.0}, secs = 40.0, lasts = 6.0, fat = 85.0, wet = 8.0, fills = 1.5, limp = 0.55, renders = 62.0, clear = 0.8},
	chicken = {tastes = {savoury = 6.0}, raw = {savoury = 1.0}, falls = 1.6, secs = 70.0, lasts = 1.8, fat = 7.0, wet = 55.0, risky = true, fills = 2.0, stews = "soup", skin = "crisps"},
	marinated_chicken = {tastes = {savoury = 6.0, sour = 1.5, salt = 0.9, spicy = 1.0, fragrant = 3.0}, raw = {savoury = 1.0, sour = 2.0, salt = 0.9, spicy = 1.0, fragrant = 3.0}, falls = 1.6, secs = 70.0, lasts = 1.8, fat = 9.0, wet = 55.0, risky = true, fills = 2.0, stews = "soup", skin = "crisps"},
	# ---- the other meats, see meats/ and animals/
	brisket = {tastes = {savoury = 8.0}, raw = {savoury = 2.0}, falls = 1.6, secs = 100.0, lasts = 4.0, fat = 18.0, wet = 45.0, risky = true, fills = 2.0, stews = "soup"},
	short_ribs = {tastes = {savoury = 8.5}, raw = {savoury = 2.0}, falls = 1.7, secs = 105.0, lasts = 5.0, fat = 24.0, wet = 40.0, risky = true, fills = 2.0, stews = "soup"},
	beef_shank = {tastes = {savoury = 9.0}, raw = {savoury = 2.0}, falls = 1.6, secs = 105.0, lasts = 5.0, fat = 10.0, wet = 50.0, risky = true, fills = 2.0, gives = 0.8, stews = "soup", renders = 8.0},      # its marrow goes into the soup
	lamb_shank = {tastes = {savoury = 8.5, fragrant = 1.0}, raw = {savoury = 2.0}, falls = 1.5, secs = 95.0, lasts = 5.0, fat = 14.0, wet = 48.0, risky = true, fills = 2.0, gives = 0.7, stews = "soup"},
	liver = {tastes = {savoury = 7.0, sweet = 1.0, bitter = 0.4}, raw = {savoury = 3.0, bitter = 0.5}, over = {savoury = 5.0, bitter = 4.0}, secs = 40.0, lasts = 1.7, fat = 4.0, wet = 60.0, risky = true, fills = 2.0, stews = "soup"},      # quickly, or it turns bitter
	turkey = {tastes = {savoury = 6.0}, raw = {savoury = 1.0}, falls = 1.6, secs = 75.0, lasts = 1.7, fat = 4.0, wet = 55.0, risky = true, fills = 2.0, stews = "soup", skin = "crisps"},
	quail = {tastes = {savoury = 6.5, fragrant = 0.5}, raw = {savoury = 1.0}, falls = 1.7, secs = 45.0, lasts = 1.7, fat = 8.0, wet = 50.0, risky = true, fills = 2.0, stews = "soup", skin = "crisps"},
	venison = {tastes = {savoury = 9.0, fragrant = 1.5}, raw = {savoury = 2.5}, falls = 1.7, secs = 80.0, lasts = 2.2, fat = 3.0, wet = 50.0, risky = true, fills = 2.0, stews = "soup"},      # lean: it dries out sooner
	camel = {tastes = {savoury = 8.0, sweet = 1.0}, raw = {savoury = 2.0}, falls = 1.7, secs = 100.0, lasts = 4.0, fat = 10.0, wet = 48.0, risky = true, fills = 2.0, stews = "soup"},
	sausage = {tastes = {savoury = 7.5, salt = 1.3, spicy = 1.2, fragrant = 2.5}, raw = {savoury = 2.0, salt = 1.3, spicy = 1.5, fragrant = 2.0}, secs = 55.0, lasts = 2.6, fat = 22.0, wet = 45.0, risky = true, fills = 2.2, stews = "soup"},      # fresh, of beef and lamb
	pastirma = {tastes = {savoury = 11.0, salt = 3.2, spicy = 2.5, fragrant = 6.0}, secs = 40.0, lasts = 5.0, fat = 10.0, wet = 25.0, fills = 2.0, fresh = true, stews = "soup", limp = 0.10, renders = 4.0, curls = 0.8},      # beef, salted, pressed and dried under a crust of fenugreek and paprika
	bone = {tastes = {savoury = 16.0}, secs = 105.0, lasts = 99.0, fat = 18.0, wet = 5.0, fills = 0.0, gives = 1.0, limp = 0.0, renders = 4.0},
	carp = {tastes = {savoury = 5.0}, raw = {savoury = 1.0}, falls = 1.05, secs = 25.0, lasts = 1.4, fat = 6.0, wet = 65.0, risky = true, fills = 1.8, gives = 0.4, stews = "soup"},
	shrimp = {tastes = {savoury = 6.0, sweet = 2.0, salt = 0.4}, raw = {savoury = 1.0}, secs = 15.0, lasts = 1.5, fat = 1.0, wet = 60.0, risky = true, fills = 1.6, stews = "soup", curls = 0.0},
	red_prawn = {tastes = {savoury = 10.0, sweet = 5.0, salt = 0.6, fragrant = 2.0}, raw = {savoury = 1.0}, secs = 22.0, lasts = 1.8, fat = 2.0, wet = 60.0, gives = 0.7, risky = true, fills = 1.8, stews = "soup", curls = 0.0},
	egg_white = {tastes = {savoury = 1.0, salt = 0.2}, secs = 12.0, lasts = 3.0, wet = 80.0, risky = true, fills = 1.5, gives = 0.1, stews = "soup"},
	soft_egg = {tastes = {savoury = 2.0, salt = 0.13}, secs = 15.0, lasts = 4.0, fat = 9.3, wet = 68.0, risky = true, fills = 1.7, gives = 0.15, stews = "soup"},      # opened into hot soup
	fried_egg = {tastes = {savoury = 2.0, salt = 0.13}, secs = 15.0, lasts = 4.0, fat = 9.3, wet = 68.0, risky = true, fills = 1.7, gives = 0.15, stews = "soup"},      # opened into the pan; its white and yolk are told as a mix, see pan/egg.gd
	egg_yolk = {tastes = {savoury = 4.0}, secs = 18.0, lasts = 3.0, fat = 28.0, wet = 45.0, risky = true, fills = 2.0, gives = 0.3, stews = "soup"},
	# ---- cheese: a white salty one, and one that runs
	cheese = {tastes = {salt = 2.5, savoury = 1.5}, fat = 20.0, wet = 50.0, fills = 2.0, lasts = 99.0, fresh = true, runs = 0.25},
	mozzarella = {tastes = {salt = 0.6, savoury = 0.8, sweet = 0.4}, fat = 18.0, wet = 60.0, fills = 2.0, lasts = 99.0, fresh = true, runs = 1.0},
	melting_cheese = {tastes = {salt = 1.2, savoury = 1.2}, fat = 25.0, wet = 45.0, fills = 2.0, lasts = 99.0, fresh = true, runs = 1.0},
	boiled_egg = {tastes = {savoury = 2.1, salt = 0.1}, secs = 20.0, lasts = 2.2, fat = 10.0, wet = 60.0, risky = true, fills = 1.8, gives = 0.05, stews = "soup"},      # see noodles/boiled_egg.gd
	# ---- out of sacks
	lentils = {tastes = {savoury = 2.5, sweet = 0.5}, secs = 60.0, lasts = 1.5, fills = 3.0, soaks = 180.0, gives = 0.6},
	rice = {tastes = {sweet = 0.4}, secs = 60.0, lasts = 1.6, fills = 3.0, soaks = 170.0, gives = 0.3, stews = "soup"},
	peas = {tastes = {sweet = 5.0}, secs = 30.0, lasts = 2.5, wet = 40.0, fills = 1.8, gives = 0.4},
	flour = {tastes = {sweet = 0.3}, raw = {bitter = 1.0}, secs = 15.0, lasts = 6.0, fills = 2.5, soaks = 90.0, gives = 1.0, stews = "soup"},
	bulgur = {tastes = {savoury = 0.8}, secs = 40.0, lasts = 2.5, fills = 3.0, soaks = 160.0, stews = "soup"},
	chickpeas = {tastes = {savoury = 2.0, sweet = 0.8}, raw = {bitter = 1.0}, falls = 1.6, secs = 80.0, lasts = 4.0, fat = 4.0, wet = 11.0, fills = 3.0, soaks = 30.0, toasts = 1.0, limp = 0.35},
	# ---- bread and what is made of flour
	bread = {tastes = {salt = 1.0, sweet = 0.8}, fat = 1.0, fills = 2.5, soaks = 220.0, gives = 0.6},
	flatbread = {tastes = {salt = 1.0, sweet = 0.6}, fat = 1.0, fills = 2.5, soaks = 120.0},
	dough = {tastes = {sweet = 0.6}, raw = {bitter = 1.0}, secs = 45.0, lasts = 3.0, wet = 35.0, fills = 2.5, soaks = 20.0, stews = ""},
	turnover = {tastes = {sweet = 0.6}, raw = {bitter = 1.0}, secs = 40.0, lasts = 2.6, wet = 40.0, fills = 2.4, soaks = 10.0, gives = 0.15, stews = ""},      # dough round something: what is in it counts, see Turnover.made
	clump = {tastes = {savoury = 1.0}, secs = 55.0, lasts = 2.6, fat = 6.0, wet = 50.0, fills = 2.2, soaks = 12.0, gives = 0.25, stews = ""},      # a handful of some mix, shaped by hand: what is in it counts, see Clump
	dumpling = {tastes = {sweet = 0.6}, raw = {bitter = 1.0}, secs = 30.0, lasts = 2.4, wet = 40.0, fills = 2.6, soaks = 25.0, gives = 0.3, stews = ""},      # what its dough was made of counts, see Dumpling.mix
	noodles = {tastes = {sweet = 0.4}, raw = {bitter = 0.6}, secs = 35.0, lasts = 1.6, fills = 2.8, soaks = 80.0, stews = ""},
	rice_noodles = {tastes = {sweet = 0.3}, secs = 32.0, lasts = 2.4, fills = 2.8, soaks = 120.0, stews = ""},      # thin as they are they need a third of it
	# ---- nuts, seeds
	walnut = {tastes = {bitter = 3.0, savoury = 2.0, fragrant = 1.0}, secs = 60.0, lasts = 20.0, fat = 62.0, fills = 2.5, gives = 0.4, toasts = 0.6},
	sesame = {tastes = {fragrant = 4.0, bitter = 1.0}, secs = 30.0, lasts = 10.0, fat = 50.0, fills = 2.0},
	tahini = {tastes = {bitter = 3.0, savoury = 2.0, fragrant = 2.0}, fat = 55.0, fills = 2.5, gives = 1.0, flows = true},
	# ---- poured
	water = {fills = 0.0, wet = 100.0, gives = 1.0, flows = true},
	broth = {tastes = {savoury = 0.7}, fat = 0.6, fills = 0.2, wet = 99.0, gives = 1.0, flows = true},
	glaze = {tastes = {savoury = 3.5}, fat = 3.0, fills = 1.0, wet = 96.0, gives = 1.0, flows = true},      # broth that boiled down to a fifth, see liquid/stew.gd
	mush = {fills = 1.5, gives = 1.0, flows = true},       # what has cooked to pieces thickens the soup. Its taste is counted where it came from
	old_green = {tastes = {savoury = 1.5, bitter = 4.0}, wet = 80.0, gives = 0.7},       # spinach and herbs that boiled too long
	cream = {tastes = {sweet = 1.0}, fat = 26.0, fills = 1.5, wet = 65.0, gives = 1.0, flows = true},
	yogurt = {tastes = {sour = 4.0}, fat = 5.0, fills = 1.2, wet = 85.0, gives = 1.0, flows = true},
	oil = {tastes = {fragrant = 0.5}, fat = 100.0, fills = 1.0, gives = 1.0, flows = true},
	sesame_oil = {tastes = {fragrant = 9.0, savoury = 1.0, bitter = 0.5}, fat = 100.0, fills = 1.0, gives = 1.0, flows = true},      # pressed out of roasted seeds
	dihn = {tastes = {savoury = 1.0, fragrant = 1.5}, fat = 100.0, fills = 1.0, gives = 1.0, flows = true},
	honeycomb = {tastes = {sweet = 40.0, fragrant = 12.0}, secs = 7.0, lasts = 99.0, wet = 10.0, gives = 1.0, fresh = true, limp = 0.5, melts = 0.94, clean = true},      # the wax gives way, and the honey runs out of it
	honey = {tastes = {sweet = 45.0, fragrant = 3.0}, fills = 1.0, gives = 1.0, flows = true},
	tamarind = {tastes = {sour = 26.0, sweet = 10.0}, fills = 0.5, gives = 1.0, flows = true},
	tomato_sauce = {tastes = {sour = 3.0, sweet = 2.5, savoury = 3.0, salt = 0.6}, wet = 85.0, gives = 1.0, flows = true},
	tomato_paste = {tastes = {savoury = 9.0, sour = 8.0, sweet = 6.0}, fills = 0.6, gives = 1.0, flows = true},
	saffron_water = {tastes = {fragrant = 8.0, bitter = 0.4}, fills = 0.0, wet = 100.0, gives = 1.0, flows = true},
	sour_red = {tastes = {sour = 5.0, savoury = 2.5, sweet = 2.5, salt = 0.6}, fat = 2.0, fills = 0.2, wet = 90.0, gives = 1.0, flows = true},      # tomato, pomegranate molasses and lemon over the dolma
	starch = {fills = 0.5, wet = 60.0, gives = 1.0, flows = true},                                    # what washing takes off the rice
	pomegranate_molasses = {tastes = {sour = 26.0, sweet = 22.0}, fills = 0.6, gives = 1.0, flows = true},
	amba = {tastes = {salt = 2.5, sour = 14.0, spicy = 4.0, fragrant = 6.0}, fills = 0.4, gives = 1.0, flows = true},      # sour mango with turmeric
	masgouf_sauce = {tastes = {salt = 0.8, savoury = 5.0, sour = 4.0, sweet = 3.0, fragrant = 1.0}, fat = 6.0, fills = 0.5, gives = 1.0, flows = true},
	bbq_sauce = {tastes = {sweet = 13.0, sour = 8.0, savoury = 6.0, spicy = 2.5, fragrant = 3.0, salt = 4.0}, fills = 0.5, gives = 1.0, flows = true},      # tomato, date syrup and pomegranate, boiled down
	# ---- sprinkled. So little of it is used that it needs no cooking
	salt = {tastes = {salt = 100.0}, fills = 0.0, gives = 1.0},
	sugar = {tastes = {sweet = 50.0}, fills = 0.5, gives = 1.0},
	sugar_grains = {tastes = {sweet = 50.0}, fills = 0.5, gives = 1.0},
	caramel = {tastes = {sweet = 40.0, bitter = 3.0, fragrant = 5.0}, fills = 0.5, gives = 1.0},
	roux = {tastes = {sweet = 0.3, savoury = 0.4}, fills = 2.5, gives = 1.0},
	thick_cream = {tastes = {sweet = 1.8, savoury = 0.5}, fat = 45.0, fills = 2.4, gives = 1.0, flows = true},
	sichuan_pepper = {tastes = {fragrant = 70.0, spicy = 26.0, sour = 5.0}, fills = 0.0, gives = 1.0},      # husks: it hums on the tongue more than it burns
	black_pepper = {tastes = {spicy = 90.0, fragrant = 40.0}, fills = 0.0, gives = 1.0},
	turmeric = {tastes = {bitter = 20.0, fragrant = 60.0}, fills = 0.0, gives = 1.0},
	onion_sumac = {tastes = {sour = 6.0, spicy = 2.5, savoury = 2.0, fragrant = 5.0}, wet = 80.0, fills = 0.6, gives = 0.6, fresh = true},      # raw rings rubbed with sumac
	pickles = {tastes = {salt = 1.8, sour = 9.0, spicy = 1.0}, wet = 90.0, fills = 0.5, gives = 0.6, fresh = true},      # turnip and cucumber out of salt water, pink from beetroot
	sumac = {tastes = {sour = 60.0, fragrant = 20.0}, secs = 20.0, lasts = 9.0, fresh = true, fills = 0.0, gives = 1.0},
	meat_rub = {tastes = {salt = 24.0, fragrant = 45.0, spicy = 16.0, sweet = 8.0, savoury = 8.0}, fills = 0.0, gives = 1.0},      # paprika, cumin, black pepper, dried garlic and salt
	cumin = {tastes = {fragrant = 130.0, bitter = 15.0}, fills = 0.0, gives = 1.0},
	coriander_seed = {tastes = {fragrant = 90.0}, fills = 0.0, gives = 1.0},
	cardamom = {tastes = {fragrant = 220.0}, fills = 0.0, gives = 1.0},
	vanilla = {tastes = {fragrant = 420.0, sweet = 30.0}, secs = 14.0, lasts = 99.0, wet = 12.0, fills = 0.0, gives = 1.0, fresh = true, limp = 0.6},
	cinnamon = {tastes = {fragrant = 140.0, sweet = 15.0, bitter = 10.0}, fills = 0.0, gives = 1.0},
	saffron = {tastes = {fragrant = 700.0, bitter = 40.0}, fills = 0.0, gives = 1.0},
	dried_lime = {tastes = {sour = 45.0, fragrant = 50.0, bitter = 20.0}, fills = 0.0, gives = 1.0},
	lemon_juice = {tastes = {sour = 26.0, fragrant = 2.0}, fills = 0.1, wet = 100.0, gives = 1.0, flows = true},
	dried_chili = {tastes = {spicy = 150.0, fragrant = 20.0}, fills = 0.0, gives = 1.0},
	tea_leaves = {tastes = {bitter = 34.0, fragrant = 60.0}, fills = 0.0, gives = 1.0},
	# ---- what they make of water: a gram of leaves is in 30 ml of it. Stewed: left on a strong fire
	tea = {tastes = {bitter = 1.1, fragrant = 2.0}, fills = 0.0, wet = 100.0, gives = 1.0, flows = true},
	stewed = {tastes = {bitter = 6.0, fragrant = 0.3}, fills = 0.0, wet = 100.0, gives = 1.0, flows = true},
	# ---- whatever it was
	burnt = {tastes = {bitter = 30.0, smoky = 6.0}, fills = 0.0, gives = 1.0},
	food = {tastes = {savoury = 1.0}},
}

## what is called differently somewhere in the game. Parts add theirs: `var same := {veal_leg = "beef"}` in their part.gd
static var SAME := {meat = "beef", curd = "egg_white", chicken_bone = "bone", loaf_1 = "bread", loaf_2 = "bread", loaf = "bread", bun_top = "bread", bun_bottom = "bread", cheese_block = "melting_cheese", beet = "beetroot", duck = "chicken", green = "parsley", falafel_crumb = "falafel", carp_open = "carp", bunni = "carp", small_fish = "carp", shabbout = "carp"}

const CALLED := {roux = "flour", thick_cream = "cream", sugar_grains = "sugar"}      # what has only changed while it cooked: a line of its own, but one still says flour

static var _lines := {}


static func _static_init() -> void:
	Plugs.add_to(SAME, "same")


static func has(kind: String) -> bool:
	return ALL.has(SAME.get(kind, kind))


## the whole line, with everything filled in that it doesn't say. Never change what comes back
static func line(kind: String) -> Dictionary:
	var name_: String = SAME.get(kind, kind)
	var cut := kind.begins_with("cut_") and name_ != kind
	if cut and _lines.has(kind):
		return _lines[kind]
	if not _lines.has(name_):
		if not ALL.has(name_):
			push_warning("no line in the larder for \"%s\"" % kind)
		var l: Dictionary = PLAIN.duplicate()
		l.merge(ALL.get(name_, {}), true)
		l.make_read_only()
		_lines[name_] = l
	if cut:                                                  # today's cut from the butcher: nobody tastes that it is one, but it can be told, even in a soup it fell apart in.
		var c: Dictionary = _lines[name_].duplicate()        # However big it is, all of one brings ten units of "cut", see CUT_SHARE in evening/worth.gd
		for t: String in ["tastes", "raw", "over"]:
			if t == "tastes" or c[t]:
				c[t] = c[t].merged({cut = 1.0 / float(Cards.all[kind].mass)})
		c.make_read_only()
		_lines[kind] = c
		return c
	return _lines[name_]


## how much of today's cut so many kilos of it are: all of it is ten
static func cut_in(kind: String, kilos: float) -> float:
	return float(line(kind).tastes.get("cut", 0.0)) * kilos * 10.0


## seconds until a piece this thick (metres) is done in boiling soup
static func time(kind: String, thick: float) -> float:
	return float(line(kind).secs) * clampf(thick / 0.015, 0.35, 1.7)      # nobody waits longer for a whole chunk


## how much further it gets in `dt` seconds: 0 raw, 1 done, 2 as far gone as it can be.
## `strength`: 1 in boiling soup, 0 where it doesn't cook. Coals, pan and oven have their own idea of that
static func cook(kind: String, done: float, thick: float, strength: float, dt: float) -> float:
	var l := line(kind)
	if l.secs <= 0.0 or strength <= 0.0:
		return done
	var secs := time(kind, thick) * (1.0 if done < 1.0 else float(l.lasts))
	return minf(2.0, done + strength * dt / secs)


## one millilitre of this in a Brew holds the taste of so many grams of it
static func grams_in(kind: String) -> float:
	var l := line(kind)
	return 1.0 if l.flows else float(l.gives) * 1000.0 / Liquids.JUICE


## how well soup of this heat cooks, 0 to 1
static func boils(degrees: float) -> float:
	return smoothstep(55.0, 97.0, degrees)
