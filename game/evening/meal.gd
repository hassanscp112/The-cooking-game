class_name Meal
## What makes a dish the same dish: how it was made and which foods are in it. More salt isn't a new one, another food is.

const NOT_FOOD := ["water", "broth", "salt", "oil", "burnt", "food"]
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


## TEMPORARY
static func rough(d: Dictionary) -> Array:
	var all := 0.0
	var by := {}
	for k: String in d.get("kinds", {}):
		var n: String = Larder.SAME.get(k, k)
		by[n] = float(by.get(n, 0.0)) + d.kinds[k]
	var names := foods(d)
	for k in names:
		all += by[k]
	return Array(names).map(func(k: String) -> Array: return [k, 3 if by[k] > all * 0.34 else 2 if by[k] > all * 0.14 else 1])


static func key(d: Dictionary) -> String:
	var names := Array(foods(d))
	names.sort()
	return "%s:%s:%s" % [d.get("what", "soup"), d.get("how", ""), "+".join(names)]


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


const WISH := {soup = "Soup", tea = "Tea", bread = "Bread", cold = "Cold Plate", noodles = "Noodles", fried = "Pan", kebab = "Kebab", rice = "Rice", dolma = "Dolma", masgouf = "Fish", roast = "Roast", pizza = "Pizza"}
const FIRST := {
	red = ["Red", "Lost Scarf", "Rosehip", "Warm Red", "Autumn"], orange = ["Orange", "Copper", "Last Leaf", "Lantern", "Low Sun"],
	yellow = ["Golden", "Straw", "Yellow", "Early", "Honey"], green = ["Green", "Moss", "Deep Forest", "Fern", "Wet Meadow"],
	white = ["White", "Quilt", "Foggy", "Milk", "First Snow"], gray = ["Gray", "Rainy", "Stone", "Long Road", "Ash"],
	brown = ["Brown", "Bark", "Old Coat", "Muddy Boot", "Wagon"], dark = ["Dark", "Midnight", "Deep Well", "Coal", "No Moon"], blue = ["Blue", "Cold Morning", "Strange", "Dusk", "Ink"],
}
const SECOND := {
	soup = ["Sunset", "Evening", "Bowl", "Road", "Blanket", "Pond"], tea = ["Glass", "Hour", "Leaf"], bread = ["Loaf", "Crust", "Pillow"], cold = ["Plate", "Morning", "Shade"],
	noodles = ["Strings", "Tangle", "Rope"], fried = ["Pan", "Morning", "Sizzle"], kebab = ["Skewer", "Smoke", "Fire"], rice = ["Hill", "Heap", "Rain"], dolma = ["Bundle", "Parcel", "Quilt"],
	masgouf = ["Fish", "Pond", "Fire"], roast = ["Roast", "Turn", "Feast"], pizza = ["Wheel", "Moon", "Round"],
}
