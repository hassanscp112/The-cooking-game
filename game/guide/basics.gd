class_name Basics
## Everything the guide can say: a picture, a few words, and one line that says why. At most five words and eight. Only what is true in this game:
## the numbers behind it stand in cooking/larder.gd, flavour.gd, browning.gd and liquid/stew.gd.
##
##   STEPS    the first soup. What comes next follows from what is in the pot, see guide.gd
##   DONE     the end of it
##   WHILE    what goes wrong right now, before your eyes
##   WRONG    what was wrong with a dish, by the words of Judge.fault() and Judge.misses()
##   FIRST    when you have something in your hand for the first time
##
## A picture is one of PICTURES, one of Savour (the same ones the steam over the tasting spoon draws, so one learns to read them), or "food:carrot"
## out of the notebook.

const STEPS := {
	fetch = ["bucket", "Fetch some water", "Soup begins with it."],
	water = ["bucket", "Pour it into the pot", "Less water, more taste."],
	away = ["bucket", "Put the bucket down", "Then your hands are free."],
	full = ["spoon", "Put one thing down", "Then a hand is free."],
	board = ["food", "Take a carrot", "Or an onion. Whatever you like."],
	none = ["food", "The crates are empty", "The village sells more."],
	lay = ["food", "Put it on the board", "So it can't roll away."],
	cut = ["knife", "Cut it small", "Small pieces are soon soft."],
	add = ["pot", "Into the pot with it", "The water takes up its taste."],
	more = ["food:onion", "Add something else", "Two tastes are better than one."],
	salt = ["salt", "Sprinkle some salt in", "It wakes up every other taste."],
	salt_more = ["salt", "A little more salt", "Slowly. You can't take it out."],
	soft = ["time", "Let it boil until soft", "Stir now and then."],
	taste = ["spoon", "Taste it", "The steam draws what it needs."],
	bowl = ["bowl", "Fill a bowl", "Soup is best when it is hot."],
	wait = ["pot", "Somebody will be hungry soon", "Keep it warm."],
	serve = ["note", "Put it beside their note", "It says what they would like."],
}
const DONE := {
	soup = ["hearts", "Your first soup", "Now cook whatever you like."],
}
const WHILE := {
	stuck = ["ladle", "Stir it", "It sticks to the bottom."],
	black = ["fire", "Take it off the fire", "Brown is good. Black is bitter."],
	golden = ["food:beef", "Golden. Turn it over", "Brown is where the taste is."],
	ready = ["heart", "It is done", "Any longer only dries it out."],
	boils = ["bucket", "Pour in some water", "It boils away."],
	low = ["wood", "Put wood on the fire", "A low fire cooks slowly."],
	whole = ["knife", "Cut the next one first", "A whole one takes very long."],
}
const WRONG := {
	bland = ["salt", "It needs salt", "A little, then taste again."],
	salty = ["sea", "Too much salt", "More water, more vegetables."],
	only_water = ["food", "That is only water", "Put something in that has taste."],
	little = ["bowl", "That was too little", "Fill the bowl."],
	hard = ["time", "Still hard inside", "Cut it smaller, or wait longer."],
	raw = ["time", "Raw meat makes you ill", "Cook it until no red is left inside."],
	burnt = ["fire", "It is burnt", "Less fire, and turn it sooner."],
	mush = ["time", "It cooked too long", "Take it off once it is soft."],
	dry = ["time", "It is dry", "Take it off once it is done."],
	cold = ["bowl", "It got cold", "Serve it straight from the fire."],
	warm = ["bowl", "This is eaten cold", "Let it cool down first."],
	muddy = ["tangle", "Too many tastes at once", "Three or four are enough."],
	sour = ["lemon", "Too sour", "Honey makes it softer."],
	spicy = ["chili", "Too spicy", "Cream or fat cools it down."],
	bitter = ["leaf", "Too bitter", "Something sweet helps."],
	sweet = ["honey", "Too sweet", "Something sour pulls it back."],
	fatty = ["oil", "Too much fat", "Lemon cuts through it."],
	smoky = ["fire", "Too much smoke", "Red coals, not flames."],
	thick = ["bowl", "They wanted it thicker", "Bread, flour and potatoes do that."],
	thick_much = ["bowl", "They wanted it thinner", "Pour in some water."],
	biggest = ["knife", "They wanted big pieces", "Cut it only a little."],
	biggest_much = ["knife", "They wanted small pieces", "Cut it more often."],
	asked = ["note", "Not what they asked for", "Look at their note again."],
}
## whatever has no line of its own above
const SAME := {water = "only_water", salt = "salty", black = "burnt", grams = "little", salt_much = "salty", sour_much = "sour", spicy_much = "spicy", bitter_much = "bitter", sweet_much = "sweet", fatty_much = "fatty", smoky_much = "smoky", heat = "cold"}
const FIRST := {
	meat = ["food:beef", "Brown meat tastes best", "In a soup it only gets soft."],
	fish = ["food:carp", "Fish is quick", "A little too long, and it falls apart."],
	egg = ["food:egg", "An egg sets in seconds", "Stirred into soup, it makes ribbons."],
	bones = ["food:bone", "Bones make the best broth", "Boil them long."],
	potato = ["food:potato", "Potatoes make a soup thick", "Boil them soft, then stir."],
	tomato = ["food:tomato", "Tomatoes melt into a sauce", "Too sour? Add carrots."],
	beetroot = ["food:beetroot", "Beetroot turns all of it red", "It needs longer than a carrot."],
	pumpkin = ["food:pumpkin", "Pumpkin makes it sweet", "Boil it soft, then stir."],
	garlic = ["food:garlic", "A little garlic is a lot", "Raw it bites. Cooked it is mild."],
	chili = ["food:chili", "Chili burns", "Cream or fat cools it down."],
	lemon = ["food:lemon", "Lemon goes in last", "Boiled for long, it turns bitter."],
	green = ["food:parsley", "Green things go in last", "Boiled for long, they turn gray."],
	mushroom = ["food:mushroom", "Mushrooms hold water", "They brown once it is gone."],
	lentils = ["food:lentils", "Lentils drink the soup up", "Stir, or they stick to the pot."],
	rice = ["food:rice", "Rice drinks a lot of water", "Too little water, and it stays hard."],
	flour = ["food:flour", "Flour makes it thick", "Stir, or it turns into lumps."],
	bread = ["food:bread", "Bread thickens a soup", "It drinks up twice its weight."],
	cream = ["food:cream", "Cream goes in last", "Hard boiling or lemon splits it."],
	honey = ["honey", "Honey softens what is sour", "And what is bitter."],
	oil = ["oil", "Fat carries the taste", "Too much? Add lemon."],
	pepper = ["food:black_pepper", "A little pepper", "You can always add more."],
	pan = ["fire", "Hot pan, dry food: it browns", "Wet food only boils."],
	coals = ["fire", "Red coals, not flames", "Turn it before it gets black."],
	noodles = ["food:noodles", "Noodles go in last", "Too long, and they are mush."],
	tea = ["pot", "Tea only has to stand", "On a strong fire it gets bitter."],
}
## what one has in the hand -> what there is to say about it. What is not here is asked for in Judge.GROUPS: see first_of()
const KINDS := {
	pan = "pan", frypan = "pan", iron_plate = "pan", skewer = "coals", kebab = "coals", quri = "tea", tea_leaves = "tea", bone = "bones", chicken_bone = "bones", potato = "potato", tomato = "tomato",
	beetroot = "beetroot", pumpkin = "pumpkin", garlic = "garlic", chili = "chili", dried_chili = "chili", lemon = "lemon", mushroom = "mushroom", lentils = "lentils", rice = "rice", flour = "flour", bread = "bread",
	cream = "cream", honey = "honey", oil = "oil", dihn = "oil", sesame_oil = "oil", black_pepper = "pepper", noodles = "noodles", rice_noodles = "noodles", egg = "egg",
}

## thirteen dots by thirteen, in the colours of Savour and a few more. Look at them for crosses before you add one
const PAINT := {k = Color("35302e"), K = Color("6a625c"), q = Color("8fb4bd"), Q = Color("5d8794"), t = Color("c3c7c8"), T = Color("8b9194"), d = Color("5b3a22")}
const PICTURES := {
	bucket = ["....ddddd....", "..dd.....dd..", ".d.........d.", ".cqqqqqqqqqc.", ".cQqqqqqqqQc.", ".bcccccccccb.", "..kkkkkkkkk..", "..bcbcbcbcb..", "..bcbcbcbcb..", "..bcbcbcbcb..", "..kkkkkkkkk..", "...bcbcbcb...", "...ddddddd..."],
	knife = [".............", ".tttttttddd..", "..ttttttdddd.", "...TTTTT..dd.", ".............", ".............", ".OOO.OOO.OOO.", ".OpO.OpO.OpO.", ".OOO.OOO.OOO.", ".............", "ddddddddddddd", "ccccccccccccc", "ddddddddddddd"],
	pot = ["....n...n....", "...n...n.....", "....n...n....", ".kkkkkkkkkkk.", "kqqqqqqqqqqqk", ".kkkkkkkkkkk.", ".kKkkkkkkkkk.", ".kKkkkkkkkkk.", ".kKkkkkkkkkk.", "..kKkkkkkkk..", "...kkkkkkk...", "..f.ff.f.ff..", "...fyfyyfyf.."],
	ladle = ["..........dd.", ".........dd..", "........dd...", ".......dd....", ".kkkkkkdkkkk.", "kqqqqqddqqqqk", "kqwqqqdqqqwqk", ".kkkkkkkkkkk.", ".kKkkkkkkkkk.", ".kKkkkkkkkkk.", "..kKkkkkkkk..", "...kkkkkkk...", "............."],
	bowl = ["....n...n....", ".....n...n...", "....n...n....", ".............", "ddddddddddddd", "dhhohhhohhohd", ".ddddddddddd.", ".dcccccccccd.", ".dcccccccccd.", "..dcccccccd..", "...ddddddd...", "....ddddd....", "............."],
	spoon = ["..n..n.......", ".n..n........", "..n..n.......", ".ddddd.......", "dhhohhd......", "dohhhhdd.....", ".dhhhdddd....", "..ddd..ddd...", "........ddd..", ".........ddd.", "..........ddd", "...........dd", "............."],
	note = [".wwwwwwwwwww.", ".wwwwwwwwwww.", ".wkkkkkkkkww.", ".wwwwwwwwwww.", ".wkkkkkkwwww.", ".wwwwwwwwwww.", ".wkkkkkkkkkw.", ".wwwwwwwwwww.", ".wkkkkwwwkkw.", ".wwwwwwwkkkk.", ".wwwwwwwkkkk.", ".wwwwwwwwwww.", "............."],
	wood = ["......f......", ".....ff......", ".....fff.....", "....fyff.f...", "...ffyyf.f...", "...fyyyff....", "...fyyyyf....", "....fyyf.....", "dddddddddddd.", "cdcddddddddd.", ".dddddddddddd", ".dddddddddcdc", "............."],
}

static var _made := {}


static func forget() -> void:
	_made.clear()


## what there is to read under this word, [] for nothing. No word is in two of the lists
static func of(key: String) -> Array:
	for l: Dictionary in [STEPS, DONE, WHILE, WRONG, FIRST]:
		if l.has(key):
			return l[key]
	return []


## the words of a verdict or a fault -> a line of WRONG
static func wrong(why: String) -> String:
	var w: String = SAME.get(why, why)
	return w if WRONG.has(w) else "asked"


## what one should know about a food, a vessel full of it, or a tool, "" if nothing
static func first_of(kind: String) -> String:
	var k: String = Larder.SAME.get(kind, kind)
	if KINDS.has(k):
		return KINDS[k]
	if Larder.has(k) and Larder.line(k).risky:
		return "fish" if k in Judge.GROUPS.fish else "egg" if k in Judge.GROUPS.egg else "meat"
	if k in Judge.GROUPS.green:
		return "green"
	return "mushroom" if k in Judge.GROUPS.mushroom else ""


static func picture(what: String, beat := 0) -> Texture2D:
	if what.begins_with("food:"):
		return Sketch.food(what.trim_prefix("food:"))
	var k := "%s%d" % [what, beat if Savour.PICTURES.has(what) else 0]
	if not _made.has(k):
		var rows: Array = Savour.PICTURES[what][beat] if Savour.PICTURES.has(what) else PICTURES[what]
		var img := Image.create_empty(13, 13, false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in 13:
				img.set_pixel(x, y, PAINT.get(rows[y][x], Savour.PAINT.get(rows[y][x], Color(0, 0, 0, 0))))
		_made[k] = ImageTexture.create_from_image(img)
	return _made[k]
