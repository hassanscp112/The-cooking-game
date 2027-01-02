class_name Meal
## What makes a dish the same dish: how it was made and which foods are in it. More salt isn't a new one, another food is.

const NOT_FOOD := ["water", "broth", "salt", "oil", "sesame_oil", "burnt", "food", "mush"]
const ENOUGH := 0.03                                         # less of it nobody would name


static func foods(d: Dictionary) -> PackedStringArray:
	var out := {}
	for k: String in d.get("kinds", {}):
		if k not in NOT_FOOD and d.kinds[k] >= ENOUGH:
			var name_: String = Larder.SAME.get(k, k)
			out[name_] = float(out.get(name_, 0.0)) + d.kinds[k]
	var names := out.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return out[a] > out[b] if out[a] != out[b] else a < b)
	return PackedStringArray(names)


static func key(d: Dictionary) -> String:
	var names := Array(foods(d))
	names.sort()
	return "%s:%s:%s" % [d.get("what", "soup"), d.get("how", ""), "+".join(names)]


## What went in and about how much, the way one would tell it: [[kind, 1 to 3], ...], the most of it first. 1 a bit, 2 some, 3 a lot.
## That is all anybody is ever shown of a dish they made: no steps, no grams, nothing to tick off
static func rough(d: Dictionary) -> Array:
	var some := {}
	var all := 0.0
	for k: String in d.get("kinds", {}):
		if k in NOT_FOOD:
			continue
		var name_: String = Larder.SAME.get(k, k)
		name_ = "egg" if name_ in ["egg_white", "egg_yolk"] else name_
		some[name_] = float(some.get(name_, 0.0)) + d.kinds[k]
	var out := []
	for k in foods(d):
		k = "egg" if k in ["egg_white", "egg_yolk"] else k
		if some.has(k):
			all += some[k]
			out.append([k, some[k]])
			some.erase(k)
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1] if a[1] != b[1] else a[0] < b[0])
	return out.map(func(o: Array) -> Array: return [o[0], 3 if o[1] >= all * 0.42 else 2 if o[1] >= all * 0.17 else 1])


## Is `d` that dish again? Cooked the same way, with what it was mostly made of; the little things may be others, and something new in it is
## fine as long as one still knows it. Empty: yes. Otherwise what is missing, in the words of Judge.misses()
static func near(d: Dictionary, like: Dictionary) -> String:
	if not Dish.is_a(d, [like.get("what", "soup")]):
		return "like"
	var had := rough(like)
	var now := {}
	for o: Array in rough(d):
		now[o[0]] = o[1]
	var gone := 0
	for i in had.size():
		if now.has(had[i][0]):
			continue
		if i == 0 or had[i][1] >= 2:                         # without that it is another dish
			return "has:" + had[i][0]
		gone += 1
	if gone > (had.size() + 1) / 2:
		return "like"
	var old := 0.0
	var fresh := 0.0
	for k in foods(d):
		var there := had.any(func(o: Array) -> bool: return o[0] == k or o[0] == "egg" and k.begins_with("egg"))
		old += float(there) * _share(d, k)
		fresh += float(not there) * _share(d, k)
	return "like" if fresh > old * 1.5 else ""


## a dish they know, with something in it that wasn't there last time
static func richer(d: Dictionary, like: Dictionary) -> bool:
	return rough(d).any(func(o: Array) -> bool: return not rough(like).any(func(q: Array) -> bool: return q[0] == o[0]))


static func _share(d: Dictionary, kind: String) -> float:
	var s := 0.0
	for k: String in d.get("kinds", {}):
		if Larder.SAME.get(k, k) == kind:
			s += d.kinds[k]
	return s


## "Fried rice with egg and carrot": what it is, without any name. Pages from before that time only know what was in it
static func plain(d: Dictionary) -> String:
	return d.plain if d.get("plain") is String and d.plain.length() < 120 else Spoken.of(d)


## what the notebook, a slip and the save need to know of a dish
static func short(d: Dictionary) -> Dictionary:
	var out := {}
	for k: String in ["what", "how", "colour", "thick", "cloud", "biggest", "minced", "word"]:
		if d.has(k):
			out[k] = d[k]
	out.plain = plain(d)
	for k: String in ["also", "solid"]:                      # a drawing wants to know if it is more of a soup
		if d.has(k):
			out[k] = d[k]
	out.kinds = {}
	for k: String in d.get("kinds", {}):
		if d.kinds[k] >= 0.004:
			out.kinds[k] = snappedf(d.kinds[k], 0.001)
	return out


## Who has eaten the dish of this page so far: [loved it, found it all right, didn't like it]. One loved it, or there would be no page; an
## older save knows nothing more than that
static func ate(page: Dictionary) -> Array:
	var a: Variant = page.get("ate")
	return a if a is Array and a.size() == 3 else [1, 0, 0]


## what they think of it, all together: 0 to 5 hearts, in halves. Who found it all right counts half
static func hearts(page: Dictionary) -> float:
	var a := ate(page)
	return snappedf(5.0 * (a[0] + a[1] * 0.5) / maxf(a[0] + a[1] + a[2], 1.0), 0.5)


## is there anything in it at all that one could call a dish?
static func real(d: Dictionary) -> bool:
	return foods(d).size() >= 1


## a name nobody has to be ashamed of, always the same one for the same dish; `taken` are names that are already in the book
static func name_for(d: Dictionary, taken: Array = []) -> String:
	var shade := Judge.shade(d.get("colour", Color(0.6, 0.4, 0.2)))
	var first: Array = FIRST.get(shade, FIRST.brown)
	var what: String = d.get("what", "soup")
	var second: Array = SECOND.get(what, Worth.dishes().get(what, {}).get("names", ["Plate", "Evening", "Feast"]))
	var n := absi(hash(key(d)))
	for i in first.size() * second.size():
		var name_ := "%s %s" % [first[(n + i) % first.size()], second[(n / 7 + i / first.size()) % second.size()]]
		if name_ not in taken:
			return name_
	return "%s %d" % [WISH.get(d.get("what", "soup"), "Dish"), taken.size() + 1]


const WISH := {soup = "Soup", tea = "Tea", bread = "Bread", cold = "Cold Plate", noodles = "Noodles", fried = "Pan", kebab = "Kebab", rice = "Rice", dolma = "Dolma", masgouf = "Fish", roast = "Roast", pizza = "Pizza", steamed = "Steam", boiled = "Boil", warm = "Warm Plate", drink = "Glass"}
const FIRST := {
	red = ["Red", "Lost Scarf", "Rosehip", "Warm Red", "Autumn"], orange = ["Orange", "Copper", "Last Leaf", "Lantern", "Low Sun"],
	yellow = ["Golden", "Straw", "Yellow", "Early", "Honey"], green = ["Green", "Moss", "Deep Forest", "Fern", "Wet Meadow"],
	white = ["White", "Quilt", "Foggy", "Milk", "First Snow"], gray = ["Gray", "Rainy", "Stone", "Long Road", "Ash"],
	brown = ["Brown", "Bark", "Old Coat", "Muddy Boot", "Wagon"], dark = ["Dark", "Midnight", "Deep Well", "Coal", "No Moon"], blue = ["Blue", "Cold Morning", "Strange", "Dusk", "Ink"],
}
const SECOND := {
	soup = ["Sunset", "Evening", "Bowl", "Road", "Blanket", "Pond"], tea = ["Glass", "Hour", "Leaf"], bread = ["Loaf", "Crust", "Pillow"], cold = ["Plate", "Morning", "Shade"],
	noodles = ["Strings", "Tangle", "Rope"], fried = ["Pan", "Morning", "Sizzle"], kebab = ["Skewer", "Smoke", "Fire"], rice = ["Hill", "Heap", "Rain"], dolma = ["Bundle", "Parcel", "Quilt"],
	masgouf = ["Fish", "Pond", "Fire"], roast = ["Roast", "Turn", "Feast"], pizza = ["Wheel", "Moon", "Round"], steamed = ["Cloud", "Fog", "Breath"], boiled = ["Plate", "Evening", "Kettle"], warm = ["Plate", "Evening", "Hearth"], drink = ["Glass", "Sip", "Shade"],
}
