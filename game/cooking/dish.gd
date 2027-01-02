class_name Dish
## The one summary of anything a guest can eat: a bowl, a plate, a skewer, a piece of bread, a glass. Whoever judges food reads only this.
##
##   Dish.of(kitchen, thing) -> {} when there is nothing to eat, or
##     what      soup, tea, bread, noodles, rice, dolma, kebab, fried, cold, masgouf, roast, pizza, grilled, and steak, ribs, barbecue: see steaks.gd
##     also      other words for it that are true as well: ribs off a spit are a roast, too. Ask is_a()
##     how       what cooked most of it: pot, coals, grill, pan, fireside, spit, oven, stick, steam or none
##     grams     all of it
##     heat      degrees. cool: it is meant to be cold
##     thick, cloud    0 to 1, and colour
##     raw, right, over, burnt    shares of the food by weight, together 1
##     taste     salt in grams in 100 g, everything else as strongly as one feels it (1: clearly there), see Flavour
##     muddy     0 to 1: too many things in it with too many tastes, none of them leads
##     word      the first thing somebody would say: good, bland, salty, sour, bitter, spicy, sweet, fatty, smoky, muddy
##     lumps     0 smooth to 1: flour that nobody stirred in
##     kinds     {carrot = share by weight ...}, also what is only left of it in the soup, or what its broth was made of
##     seen      the same as one sees it there: a patty is a patty and not beef and onion, and what was poured over something is in it, too
##     juice     how much of `seen` is only its juice in a soup: the piece itself is gone
##     broth     what kind of broth it is, {chicken = 0.7, vegetable = 0.3}: the names in liquid/broths.gd. {}: next to none
##     creamy    0 to 1: how white that broth has boiled
##     biggest   centimetres of the biggest piece
##     dry       0 juicy to 1
##     crisp     what part of it has a golden crust of flour, batter or crumbs round it, 0 to 1
##     fills     how filling, 0 to 3
##     cut       units in 100 g of today's cut from the butcher, see Larder.line(). Only for the pay
##     bad       "" or why nobody can eat it: raw, burnt, salt
##     parts     a plate with several foods: the same for each of them
##
## A station with things of its own (a skewer, a glass, noodles) has  eats(thing) -> Dictionary  in its part of the kitchen: {} if the
## thing is not its own, otherwise {what = "kebab", how = "coals", bites = [Morsel.bite() ...], brew = a Brew or nothing, heat = degrees}
## and anything else it wants to say (foam, strength, chewy ...), which is handed on as it is. Leave out what follows from the bites.
## If two of them answer, the one that names more bites is right.

const SAFE := 0.6                # meat, fish and egg less done than this are raw
const DONE := 0.8                # from here on it is as it should be
const OVER := 1.45               # and up to here, if long cooking harms it at all: see "stews" in the Larder
const RISK := 4.0                # grams of raw meat nobody would swallow
const TOSSED := 0.10             # so brown, and rice was fried and not only cooked in a pan
const ALMOST_DRY := 0.08         # of a dish: with more sauce than that in it nothing fries
const LITTLE := 0.05             # of something liquid: less solid food than that in it doesn't decide how it is
const SPOILT := 1.0 / 3.0        # more than this part burnt
const BY_HOW := {pot = "soup", coals = "kebab", grill = "grilled", pan = "fried", spit = "roast", oven = "roast", fireside = "masgouf", stick = "bread", steam = "steamed", none = "cold"}
const COLD_FOOD := ["cold"]
const WARM := 45.0               # degrees: what was cooked and lies there without any fire's mark is warm food from here on
const STOCK := 0.15              # less broth than this in a soup, and nobody would call it one
const SAUCE := 0.4               # less liquid than this beside a piece of meat is its sauce
const STAYS := 0.07              # so much of a broth is what it was made of
const WHOLE := ["patty", "falafel", "dumpling", "lamb"]      # mixed by hand, and then it is one thing. Lamb: the meat of a kebab


## is it one of these? `whats` as in `what`
static func is_a(d: Dictionary, whats: Array) -> bool:
	return d.get("what", "soup") in whats or d.get("also", []).any(func(w: String) -> bool: return w in whats)


static func of(kitchen: Kitchen, thing: Item, seen := {}) -> Dictionary:      # `seen`: see OneDish.of()
	var said := OneDish.of(kitchen, thing, seen)
	var parts: Array = said.sides
	if said.dish:
		var own := sum(said.dish)
		if own:
			parts.push_front(own)
	elif parts.is_empty() and thing.card.get("food", false) and Morsels.at(kitchen):
		return sum({bites = [Morsels.at(kitchen).bite(thing)]})
	return {} if parts.is_empty() else parts[0] if parts.size() == 1 else plate(parts)


## everything about it from what is in it
static func sum(said: Dictionary) -> Dictionary:
	var bites: Array = said.get("bites", [])
	var brew: Brew = said.get("brew")
	var grams := brew.amount() if brew else 0.0
	var tastes := Flavour.of_liquid(brew.parts.merged(brew.melted)) if brew else {}
	var kinds := {}
	var seen := {}
	var juice := {}
	var shares := {raw = 0.0, right = 0.0, over = 0.0, burnt = 0.0}
	var solid := 0.0
	var risky := 0.0
	var dry := 0.0
	var crisp := 0.0
	var big := 0.0
	var fills := 0.0
	var hows := {}
	var forms := {}
	var sheets := 0                                          # of dough that bake in a dish, over or between all the rest: a pie
	var coat := {}
	var smooth_ := 0.0
	var grain := Vector2.ZERO                                # rice and noodles, and how much of them has been fried
	var cooked := 0.0
	var warm := brew.heat * brew.amount() if brew else 0.0
	var c := Vector3.ZERO
	var stock := {}
	if brew:
		for k: String in brew.parts:
			if k == "burnt":
				shares.burnt += float(brew.parts[k]) * 6.0        # a little of it is everywhere
				solid += float(brew.parts[k]) * 6.0
			if k == "flour" or k.begins_with("egg_"):                # stirred in and not cooked yet: that is batter, or raw egg
				var g := float(brew.parts[k]) * (Brew.DENSE if k == "flour" else 1.0)
				shares.raw += g
				solid += g
				if k != "flour":
					risky += g
			if not k in ["water", "broth", "glaze", "burnt"] and not k.begins_with("~"):
				_more(kinds, k, brew.parts[k])
				_more(seen, k, brew.parts[k])
				if not Larder.line(k).flows:
					_more(juice, k, brew.parts[k])
			if not k in ["water", "broth", "burnt"] and not k.begins_with("~"):
				fills += float(brew.parts[k]) * Larder.grams_in(k) * float(Larder.line(k).fills)
		for k: String in brew.melted:                              # "~cardamom": what has drawn in a pot of tea, see tea/tea.gd
			if k.trim_prefix("~") not in Flavour.ALL and Larder.has(k.trim_prefix("~")):
				_more(seen, k.trim_prefix("~"), brew.melted[k])
		stock = brew.broth().get("of", {})
		var ml := float(brew.parts.get("broth", 0.0)) + float(brew.parts.get("glaze", 0.0)) / Stew.LEFT
		var made := {}
		for k: String in brew.parts:
			if Broths.rich(k) > 0.0:
				_more(made, k, float(brew.parts[k]) * Broths.rich(k))
		for k: String in made if ml > brew.amount() * STOCK else {}:      # what a broth was made of is in it, also when it was taken out again
			_more(kinds, k, ml * STAYS * float(made[k]) / maxf(Brew.amount_of(made), 0.001))
		if ml < brew.amount() * STOCK:
			stock = {}
		for k: String in brew.bits:                                # small pieces that were in there from the start, long done
			var g := 6.0 * int(brew.bits[k])
			grams += g
			solid += g
			shares.right += g
			_more(kinds, k.substr(1), g)
			_more(seen, k.substr(1), g)
			Flavour.add(tastes, Flavour.of(k.substr(1), g), 1.0 - float(Larder.line(k.substr(1)).gives))
			big = maxf(big, 0.02)
			fills += g * float(Larder.line(k.substr(1)).fills)
		for k in brew.swimmers():                                  # lentils, rice, peas: they weigh what they drank as well
			var g := brew.grams_of(k)
			var l := Larder.line("flour" if k == "lump" else k)
			var done := brew.done_of(k)
			var with := g + brew.water_in(k)
			grams += g - Brew.room_of("%" + k, g)
			solid += with
			shares["burnt" if k == "burnt" else "raw" if done < DONE and l.secs > 0.0 else "over" if done > OVER and _spoils(l, true) else "right"] += with
			if l.risky and done < SAFE:
				risky += g
			_more(kinds, "flour" if k == "lump" else k, with)
			_more(seen, "flour" if k == "lump" else k, with)
			Flavour.add(tastes, Flavour.of("flour" if k == "lump" else k, g, done), 1.0 - float(l.gives) * minf(done, 1.0))
			fills += g * float(l.fills)
			big = maxf(big, 0.014 if k == "lump" else 0.006)
	for b: Dictionary in bites:
		var l := Larder.line(b.kind)
		var g: float = b.grams
		var with := g + Brew.amount_of(b.soaked)
		grams += with
		solid += g
		var own := _taste_of(b, g, minf(b.done, 1.0))
		Flavour.add(tastes, own, 1.0 - float(b.gave))
		if b.done > 1.0:                                         # what turned bitter in the soup stays in the piece
			Flavour.add(tastes, _taste_of(b, g, b.done))
			Flavour.add(tastes, own, -1.0)
		Flavour.add(tastes, b.tastes)
		Flavour.add(tastes, Flavour.of_liquid(b.soaked))
		var black := clampf(b.black, 0.0, 1.0)
		var is_done := "right"
		if l.secs > 0.0 or b.mix:
			var pink := Steaks.may_be_pink(b)                    # seared outside and pink inside: that is what a steak is
			if b.done < DONE and not pink and not (l.fresh and (brew == null or brew.heat < 45.0 and b.how != "pot")):      # what one can eat raw may be half done, too, and have lemon and oil over it, but not in a hot soup
				is_done = "raw"
			elif b.done > OVER and _spoils(l, brew != null or b.how == "pot" and not Grain.ALL.has(b.kind)):      # rice that nobody took off the fire is no soup
				is_done = "over"
		shares.burnt += g * black
		shares[is_done] += g * (1.0 - black)
		if b.done < SAFE and not Steaks.may_be_pink(b) and (l.risky or b.mix.keys().any(func(k: String) -> bool: return Larder.line(k).risky)):
			risky += g
		dry += g * float(b.dry)
		smooth_ += g * float(b.fine)
		cooked += g * float(l.secs > 0.0 and b.done >= DONE)
		if b.get("form", ""):
			var lid: bool = b.form == "flatbread" and b.how == "oven"
			_more(forms, "pie" if lid else b.form, g)
			sheets += int(lid)
		big = maxf(big, b.size)
		fills += g * float(l.fills)
		warm += with * float(b.heat)
		if b.mix:
			for k: String in _scaled(b.mix, g):
				_more(kinds, k, _scaled(b.mix, g)[k])
				if b.kind not in WHOLE:
					_more(seen, k, _scaled(b.mix, g)[k])
		else:
			_more(kinds, b.kind, g)
		if b.mix.is_empty() or b.kind in WHOLE:
			_more(seen, b.kind, g)
		for k: String in b.get("rubbed", {}):
			_more(kinds, k, b.rubbed[k])
			_more(seen, k, b.rubbed[k])
		for k: String in b.soaked:
			if not k in ["water", "broth", "glaze", "burnt"] and not k.begins_with("~"):
				_more(seen, k, b.soaked[k])
				if not Larder.line(k).flows:
					_more(juice, k, b.soaked[k])
		if b.get("crust", {}):                                   # flour, batter or crumbs round it: a part of the food, raw until it is baked on
			var own_crust := 0.0
			for k: String in b.crust:
				var much := float(b.crust[k])
				if not k.begins_with("~"):
					_more(coat, k, much)
				if k.begins_with("~"):
					Flavour.add(tastes, {k.substr(1): much})
					continue
				own_crust += much
				var kin := Larder.line(k)
				Flavour.add(tastes, Flavour.of(k, much, 1.0 if b.crust_set > 0.5 else 0.0, b.crust_brown))
				fills += much * float(kin.fills)
				if not k in ["water", "broth"]:
					_more(kinds, k, much)
					_more(seen, k, much)
				var needs := k == "flour" or k.begins_with("egg_")
				shares["raw" if needs and b.crust_set < 0.5 else "right"] += much * (1.0 - black)
				shares.burnt += much * black
				if k.begins_with("egg_") and b.crust_set < 0.5:
					risky += much
			grams += own_crust
			solid += own_crust
			warm += own_crust * float(b.heat)
			crisp += (own_crust + g) * smoothstep(0.10, 0.30, b.crust_brown) * (1.0 - black) * smoothstep(0.02, 0.06, own_crust / maxf(g, 1.0)) * float(b.how != "pot")
		_more(hows, b.how if b.how else "none", g)
		if b.kind in Larder.NOODLES or b.kind in ["rice", "bulgur", "lentils"]:
			grain.x += g
			grain.y += g * float(b.get("tossed", b.how == "pan" and b.brown > TOSSED))
		var col: Color = Browning.colour(Foods.ALL[b.kind].out if Foods.has(b.kind) else Color(0.6, 0.45, 0.28), b.brown)
		c += Vector3(col.r, col.g, col.b) * g
	if grams < 1.0:
		return {}
	for k: String in kinds:
		kinds[k] /= grams
	for of_: Dictionary in [seen, juice, coat]:
		for k: String in of_:
			of_[k] /= grams
	var pieces_ := solid
	if brew and solid > 0.0 and solid < grams * LITTLE:          # a crumb that swims in a bowl of sauce is not all there is to say about it
		shares.right += grams * LITTLE - solid
		solid = grams * LITTLE
	for k: String in shares:
		shares[k] = float(shares[k]) / solid if solid > 0.0 else float(k == "right")
	var how: String = said.get("how", _most(hows, "none"))
	if how == "none" and hows.keys().any(func(k: String) -> bool: return k != "none" and hows[k] > solid * 0.5):
		how = _most(hows, "none")
	var feels := Flavour.feel(tastes, grams)
	var met := Flavour.together(feels)
	var friends := kinds.keys().filter(func(k: String) -> bool: return k not in ["water", "broth", "oil", "sesame_oil"] and kinds[k] >= 0.01).size()
	var mud := Flavour.muddy(feels) * smoothstep(3.0, 6.0, friends)      # four things that belong together are a dish, however much each of them tastes
	var out := {
		what = "boiled" if how == "pot" and brew == null else BY_HOW.get(how, "cold"), how = how, grams = grams, heat = warm / grams, cool = false,
		thick = clampf(brew.thick(), 0.0, 1.0) if brew else 0.0, cloud = brew.cloud() if brew else 0.0,
		colour = brew.colour() if brew and not brew.empty() else Color(c.x, c.y, c.z) / maxf(solid, 1.0),
		raw = shares.raw, right = shares.right, over = shares.over, burnt = shares.burnt,
		taste = met, muddy = mud, word = Flavour.first_word(met, mud),
		lumps = clampf(brew.grams_of("lump") / maxf(grams, 1.0) * 20.0, 0.0, 1.0) if brew else 0.0,
		broth = stock, creamy = brew.creaminess() if brew else 0.0,
		kinds = kinds, seen = seen, juice = juice, biggest = big * 100.0, dry = dry / maxf(solid, 1.0), crisp = crisp / maxf(solid, 1.0), fills = fills / grams, cut = float(tastes.get("cut", 0.0)) * 100.0 / grams, bad = "", parts = [],
	}
	out.colour.a = 1.0
	for k: String in said:
		if not k in ["bites", "brew", "how"] and not (k == "what" and said.what == ""):
			out[k] = said[k]
	if (brew == null or brew.amount() < grams * SAUCE) and said.get("what", "") == "":
		Steaks.name_it(out, bites)
	if out.what == "cold" and said.get("what", "") == "" and out.heat >= WARM and cooked > solid * 0.5:
		out.what = "warm"                                      # mashed potatoes, chickpeas out of the mortar: nobody waits until they are cold
		out.also = said.get("also", []) + ["cold"]
	out.cool = said.get("cool", false) or out.what in COLD_FOOD
	var forms_ := _most(forms, "")
	if forms_ and forms[forms_] > solid * 0.25:
		out.form = forms_
	if sheets > 0 and forms.pie > solid * 0.1:
		out.form = "flatbread" if forms.pie > solid * 0.8 else "pie" if sheets < 2 else "bake"
		if said.get("what", "") in ["", "soup"]:
			out.also = said.get("also", []) + ([out.what] if out.what != "roast" else [])
			out.what = "roast"
			out.how = "oven"
	out.fine = smooth_ / maxf(solid, 1.0)
	out.solid = minf(pieces_ / grams, 1.0)
	if grain.y > grain.x * 0.5 or how == "pan" and said.get("what", "") == "noodles" and (brew == null or brew.amount() - OneDish.fat_of(brew) < grams * ALMOST_DRY):
		out.tossed = true                                      # noodles are fried long before they are brown. In a sauce they only get warm
	if coat:
		out.coat = coat
	if out.bad == "":
		out.bad = "raw" if risky > RISK else "burnt" if out.burnt > SPOILT else "salt" if met.salt > Flavour.SEA else ""
	return out


## several foods on one plate: each is judged by itself, and the whole by weight
static func plate(parts: Array) -> Dictionary:
	parts = parts.filter(func(p: Dictionary) -> bool: return p.get("grams", 0.0) > 0.0)
	if parts.size() < 2:
		return parts[0] if parts else {}
	var out: Dictionary = parts[0].duplicate(true)
	var grams := 0.0
	var most := 0.0
	for p: Dictionary in parts:
		grams += p.grams
		if p.grams > most:                                       # the plate is called after the biggest food on it
			most = p.grams
			for k: String in ["what", "how", "cool"]:
				out[k] = p[k]
			for k: String in ["also", "core", "rub", "sauce", "sorts", "form"]:
				out.erase(k)
				if p.has(k):
					out[k] = p[k]
	for k: String in ["heat", "thick", "cloud", "raw", "right", "over", "burnt", "muddy", "dry", "crisp", "fills", "cut", "fine", "solid"]:
		out[k] = 0.0
	out.taste = {}
	out.kinds = {}
	out.seen = {}
	out.juice = {}
	var c := Vector3.ZERO
	for p: Dictionary in parts:
		var w: float = p.grams / grams
		for k: String in ["heat", "thick", "cloud", "raw", "right", "over", "burnt", "muddy", "dry", "crisp", "fills", "cut", "fine", "solid"]:
			out[k] += float(p.get(k, 0.0)) * w
		Flavour.add(out.taste, p.taste, w)
		Flavour.add(out.kinds, p.kinds, w)
		Flavour.add(out.seen, p.get("seen", p.kinds), w)
		Flavour.add(out.juice, p.get("juice", {}), w)
		c += Vector3(p.colour.r, p.colour.g, p.colour.b) * w
		out.biggest = maxf(out.biggest, p.biggest)
		if p.has("patties"):                                     # a burger with something beside it
			out.patties = maxi(out.get("patties", 0), p.patties)
		if out.bad == "":
			out.bad = p.bad
	out.grams = grams
	out.colour = Color(c.x, c.y, c.z)
	out.word = Flavour.first_word(out.taste, out.muddy)
	out.parts = parts
	return out


## cooked far too long, it isn't good any more
static func _spoils(l: Dictionary, wet: bool) -> bool:
	return l.stews == "" or l.stews == "soup" and not wet


static func _taste_of(b: Dictionary, grams: float, done: float) -> Dictionary:
	return Flavour.of(b.kind, grams, done, b.brown) if b.mix.is_empty() else Flavour.of_mix(_scaled(b.mix, grams), done, b.brown)


static func _more(to: Dictionary, k: String, much: float) -> void:
	k = Larder.CALLED.get(k, Larder.SAME.get(k, k))
	to[k] = float(to.get(k, 0.0)) + much


static func _most(of_: Dictionary, otherwise: String) -> String:
	var best := otherwise
	for k: String in of_:
		if best == otherwise or of_[k] > of_.get(best, 0.0):
			best = k
	return best


## the same mix, weighing so many grams
static func _scaled(mix: Dictionary, grams: float) -> Dictionary:
	var all := 0.0
	for k: String in mix:
		all += float(mix[k])
	var out := {}
	for k: String in mix:
		out[k] = float(mix[k]) * grams / maxf(all, 0.001)
	return out
