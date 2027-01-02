class_name OneDish
## Everything that lies together in one vessel is one dish, whoever looks after it: the rice belongs to the grains, the egg to the pan, the sauce
## to the liquids, and whoever eats it has all of it on the spoon. No dish has to be known for this: what it is called follows from what
## there is most of, and what else is true of it stands in `also` ("rice", and fried, too). See Dish.of()

const OWN := ["dolma", "tea", "pizza", "burger", "kebab", "shawarma", "wrap", "bread", "masgouf"]      # made by hand as one thing: it stays that, whatever lies beside it
const FRIES := 90.0              # degrees: cooler fat is a dressing
const NOODLES := 0.16            # of the weight: from here on one calls it after them
const RICES := ["rice", "bulgur"]
const RICE := 0.28               # and after rice, bulgur, lentils
const SAUCE := 0.35              # less than this on what comes out of a pot is its sauce
const SOUP := 0.5                # and this much has to be liquid
const ALSO := 0.18               # so much of it, and the word is true as well
const A_LITTLE := 40.0           # millilitres that ran on to a plate along with the food. Its fat is left there
const FROM_A_GLASS := 0.85       # thinner than this one can drink it, a thick juice as well
const IN_OIL := 0.6              # more of a pot than this is fat: things are fried in it, and nobody drinks it


## {dish = what Dish.sum() wants to know, sides = [whole dishes that lie beside it]}. `seen`: what has been counted already, when this one stands in another one.
## A pile of plates asks every plate once, and things that have tumbled into each other can't ask each other for ever
static func of(kitchen: Kitchen, thing: Item, seen := {}) -> Dictionary:
	seen[thing.id] = true
	var answers: Array[Dictionary] = []
	var most := {}                                           # a bread with a kebab in it: the baker knows the bread, the manqal knows all of it
	for p in kitchen.parts:
		if p.has_method("eats"):
			var said: Dictionary = p.eats(thing)
			if said:
				answers.append(said)
				if most.is_empty() or said.get("bites", []).size() > most.get("bites", []).size():
					most = said
	if thing.card.get("food", false) or not holds(thing):
		return {dish = most, sides = []}
	var all := Morsels.at(kitchen)
	if all == null:
		return {dish = most, sides = []}
	var out := most.duplicate()
	var have := {}
	out.bites = []
	_add(out.bites, most.get("bites", []), have, true)
	for said in answers:
		if not is_same(said, most):
			_add(out.bites, said.get("bites", []), have, false)
			if said.has("brew") and not out.has("brew"):
				out.brew = said.brew
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups:
		for id in soups.bits.of_things(thing.id):
			if kitchen.thing(id) and not have.has(id):
				_add(out.bites, [all.bite(kitchen.thing(id))], have, true)
	var sides := []
	for said in answers:
		for id: int in said.get("with", []):
			have[id] = true
	var lying := kitchen.riders(thing)
	for o: Item in lying.filter(holds) + lying.filter(func(i: Item) -> bool: return not holds(i)):      # a bowl first: what lies in it is its own
		if have.has(o.id) or seen.has(o.id):
			continue
		seen[o.id] = true
		var own := {}
		for p in kitchen.parts:
			var said: Dictionary = p.eats(o) if p.has_method("eats") else {}
			if said and (own.is_empty() or said.get("bites", []).size() > own.get("bites", []).size()):
				own = said
		if own and own.get("what", "") == "bread" and thing.card.get("fries", false):      # a bread in a hot pan is one of the things in it, not a bread beside them
			_add(out.bites, own.get("bites", []), have, true)
		elif own and (own.get("what", "") in OWN or not o.card.get("food", false)):
			sides.append(Dish.sum(own))
			for b: Dictionary in own.get("bites", []):
				if b.has("id"):
					seen[b.id] = true
		elif o.card.get("food", false):
			_add(out.bites, own.get("bites", [all.bite(o)]) if own else [all.bite(o)], have, true)
		else:
			var one := Dish.of(kitchen, o, seen)
			if one:
				sides.append(one)
	if not out.has("brew") and soups and not thing.card.has("pool"):      # what stands in a frying pan the pan has told already
		var b: Brew = soups.brews.get(thing.id)
		if b and not b.empty():
			if out.bites and in_oil(b) and (b.heat > FRIES or out.bites.any(func(o: Dictionary) -> bool: return o.how == "pan")):      # oil over a salad fries nothing
				out.merge({what = "fried", how = "pan"})
			elif b.amount() <= A_LITTLE and (out.bites or sides):
				out.brew = lean(b)
			else:
				out.brew = b
	if out.has("brew") and (out.brew == null or out.brew.empty()):
		out.erase("brew")
	if out.bites.is_empty() and not out.has("brew"):
		return {dish = {}, sides = sides}
	_name(out, most.get("what", ""), thing.kind == "glass")
	return {dish = out, sides = sides}


## walls or a flat top: other things can lie in it
static func holds(thing: Item) -> bool:
	return thing.card.solid[0].has("wall") or thing.card.has("tray")


## Every piece counts once, also when two of them have named it. What has no number is part of something: only the one who knows most is asked for it
static func _add(to: Array, bites: Array, have: Dictionary, nameless: bool) -> void:
	for b: Dictionary in bites:
		if b.has("id"):
			if have.has(b.id):
				continue
			have[b.id] = true
		elif not nameless:
			continue
		to.append(b)


## so much fat and so little else that things fry in it
static func in_oil(b: Brew) -> bool:
	return fat_of(b) > b.amount() * IN_OIL


static func fat_of(b: Brew) -> float:
	var s := 0.0
	for k: String in Skillet.FAT:
		s += float(b.parts.get(k, 0.0))
	return s + float(b.parts.get("tail_fat", 0.0))


## the same without the fat that stays behind. What flour has taken up goes along
static func lean(b: Brew) -> Brew:
	var what := b.everything()
	var all := 0.0
	for k: String in Skillet.FAT:
		all += float(what.get(k, 0.0))
	for k: String in Skillet.FAT:
		if what.has(k):
			what[k] = float(what[k]) * Skillet.bound(b) / maxf(all, 0.001)
			if what[k] < 0.1:
				what.erase(k)
	var out := Brew.new({}, b.heat)
	out.add(what, b.heat)
	return out


## not warm, and it never was
static func is_cold(b: Brew) -> bool:
	return b.heat < Worth.COLD and b.cooked() < 0.3 and float(b.parts.get("broth", 0.0)) < b.amount() * 0.1


## more like a soup than like something for the thirst: it tastes of meat, onions, broth
static func hearty(b: Brew) -> bool:
	var f := Flavour.feel(Flavour.of_liquid(b.parts.merged(b.melted)), maxf(b.amount(), 1.0))
	return f.savoury > maxf(0.5, f.sweet + f.sour) or f.fatty > f.sweet + f.sour + 1.0 or float(b.parts.get("broth", 0.0)) > b.amount() * 0.1


## what one would call it, and which other words are true
static func _name(said: Dictionary, was: String, glass := false) -> void:
	if was in OWN:
		return
	if was == "cold":                                         # the bowl says so of what lies in it: but it stood in the oven
		var hot_ := 0.0
		var sum := 0.0
		for o: Dictionary in said.bites:
			sum += float(o.grams)
			hot_ += float(o.grams) * float(o.how not in ["", "none"] and (o.done > 0.3 or o.brown > 0.2) and float(o.get("heat", 20.0)) > 45.0)
		if hot_ > sum * 0.5:
			said.erase("what")
			said.erase("how")
			was = ""
	var all := 0.0
	var part := {noodles = 0.0, rice = 0.0, soup = 0.0, fried = 0.0}
	var b: Brew = said.get("brew")
	if b:
		var wet := b.amount()
		for k in b.swimmers().filter(func(n: String) -> bool: return float(Grain.ALL.get(n, {}).get("drinks", 0.0)) > 0.3 and n not in ["flour", "lump"]):
			part.rice += b.grams_of(k) + b.water_in(k)
			all += b.grams_of(k) + b.water_in(k)
		for k: String in b.parts:                              # melted cheese, honey, a thick paste: nobody calls that soup
			wet -= float(b.parts[k]) * smoothstep(0.70, 0.80, float(Brew.KINDS.get(k, {}).get("thick", 0.0))) * float(k not in ["tomato", "mush"])
		part.soup = maxf(wet, 0.0)
		all += wet
	var beans := 0.0
	for o: Dictionary in said.bites:
		var g: float = o.grams + Brew.amount_of(o.soaked)
		all += g
		if o.kind in Larder.NOODLES:
			part.noodles += g
		elif Grain.ALL.has(o.kind) and float(Grain.ALL[o.kind].drinks) > 0.3 and o.kind != "flour" and o.how != "" and float(o.fine) < 0.5:      # a salad with bulgur and a paste of chickpeas are neither
			if o.kind in RICES:
				part.rice += g
			else:
				beans += g
				part.fried += g * float(o.how == "pan")
		elif o.how == "pan":
			part.fried += g
	if beans <= part.rice * 2.0:                              # lentils and rice are one thing. Lentils alone are called by their own name
		part.rice += beans
	if all <= 0.0 or part.noodles + part.rice + part.soup <= 0.0:
		return
	for k: String in part:
		part[k] /= all
	var first := was
	if said.get("how", "") == "none" and said.bites.any(func(o: Dictionary) -> bool: return o.how not in ["", "none"]):      # meat with a cold sauce beside it still comes from the pan
		said.erase("how")
	if glass and said.bites.is_empty() and b and b.swimmers().is_empty() and b.thick() < FROM_A_GLASS and not hearty(b):
		said.what = "drink"
		said.how = "pot" if b.cooked() > 0.3 else "none"
		said.cool = is_cold(b)
		return
	if part.noodles >= NOODLES:
		first = "noodles"
	elif part.soup > SOUP or was == "soup" and part.soup >= ALSO:
		first = "soup"
	elif part.rice >= RICE:
		first = "rice"
	elif was in ["", "rice", "soup"]:
		first = "fried" if part.fried > 0.5 * (1.0 - part.soup) else "soup" if part.soup >= (SAUCE if said.bites.any(func(o: Dictionary) -> bool: return o.how == "pot") else ALSO) or was == "soup" else ""
		if was == "rice" and first == "":
			said.erase("what")
	if first == "fried" and was == "" and part.fried > 0.5 * (1.0 - part.soup):      # Dish knows the words for what comes off a fire, a steak is one of them
		said.erase("what")
		said.how = "pan"
	elif first == "soup" and is_cold(b):                       # nobody ever had it over a fire: that is how it is meant
		said.merge({what = "cold", how = "none", cool = true}, true)
		said.also = ["soup"]
	elif first:
		said.what = first
		if first == "soup" and said.get("how", "none") == "none" and b.heat > 45.0:
			said.how = "pot"
	var also: Array = said.get("also", []).duplicate()
	for k: String in part:
		if part[k] >= ALSO and k != first and k not in also:
			also.append(k)
	if was and was != first and was not in also:
		also.append(was)
	if also:
		said.also = also
