class_name Broths
## Water that food cooks in becomes "broth" (Brew.enrich). Which one, says what it was made of: the juices that are in there beside it.
## So a chicken's is golden and clear and a mushroom's dark brown, half of both is in between, and nothing more has to be sent or saved.
## Another one is a line in ALL. What has none becomes something between the plain golden one and its own colour.
##
## colour  what the water turns into, sRGB. Never red and clear, never clear brown without fat on it: no wine, no beer
## deep    the same boiled down or made of browned food ("glaze"): darker and stronger
## cloud   1 hides what is in it, 0 is clear
## fat     how many golden eyes lie on it, and `eye`: their colour, if they are not golden
## thick   bones and feet make it stick to the lips
## white   how much of it turns creamy white when it boils hard for long, see Stew._whiten. Over a gentle fire it stays clear
## name    what somebody would call it, see Dish: several lines may be the same broth

const ALL := {
	chicken = {colour = Color(0.95, 0.80, 0.26), deep = Color(0.78, 0.47, 0.10), cloud = 0.30, fat = 1.3, thick = 0.20, white = 0.35, name = "chicken"},
	duck = {colour = Color(0.89, 0.68, 0.20), deep = Color(0.66, 0.36, 0.09), cloud = 0.36, fat = 2.2, thick = 0.24, white = 0.35, name = "duck"},
	meat = {colour = Color(0.77, 0.60, 0.23), deep = Color(0.51, 0.33, 0.12), cloud = 0.36, fat = 1.1, thick = 0.22, white = 0.25, name = "beef"},
	lamb = {colour = Color(0.88, 0.78, 0.50), deep = Color(0.62, 0.40, 0.17), cloud = 0.62, fat = 2.0, thick = 0.28, white = 0.7, name = "lamb"},
	bone = {colour = Color(0.72, 0.57, 0.25), deep = Color(0.50, 0.35, 0.14), cloud = 0.42, fat = 1.5, thick = 0.42, white = 1.0, name = "bone"},
	carp = {colour = Color(0.93, 0.88, 0.66), deep = Color(0.76, 0.58, 0.28), cloud = 0.50, fat = 0.5, thick = 0.16, white = 0.9, name = "fish"},
	shrimp = {colour = Color(0.93, 0.72, 0.42), deep = Color(0.74, 0.40, 0.15), cloud = 0.44, fat = 0.9, thick = 0.14, white = 0.3, name = "shrimp", eye = Color(0.95, 0.34, 0.08)},
	red_prawn = {colour = Color(0.92, 0.58, 0.28), deep = Color(0.72, 0.30, 0.10), cloud = 0.60, fat = 1.3, thick = 0.16, white = 0.3, name = "red prawn", eye = Color(0.95, 0.28, 0.06)},
	mushroom = {colour = Color(0.62, 0.49, 0.26), deep = Color(0.40, 0.30, 0.15), cloud = 0.40, fat = 0.1, thick = 0.12, white = 0.0, name = "mushroom"},
	# ---- vegetables
	onion = {colour = Color(0.88, 0.78, 0.40), deep = Color(0.64, 0.42, 0.14), cloud = 0.28, fat = 0.1, thick = 0.08, white = 0.0},
	carrot = {colour = Color(0.94, 0.65, 0.21), deep = Color(0.74, 0.36, 0.08), cloud = 0.32, fat = 0.2, thick = 0.08, white = 0.0},
	tomato = {colour = Color(0.88, 0.46, 0.18), deep = Color(0.62, 0.17, 0.05), cloud = 0.55, fat = 0.1, thick = 0.12, white = 0.0},
	chickpeas = {colour = Color(0.94, 0.82, 0.45), deep = Color(0.78, 0.55, 0.20), cloud = 0.50, fat = 0.35, thick = 0.14, white = 0.0},
	garlic = {colour = Color(0.92, 0.82, 0.46), deep = Color(0.72, 0.48, 0.18), cloud = 0.40, fat = 0.1, thick = 0.10, white = 0.2},
}
## whose juice makes the same broth as another one's
const LIKE := {marinated_chicken = "chicken", marinated_beef = "meat", sujuk = "meat", sausage = "meat", pastirma = "meat", beef_shank = "meat", liver = "meat", tail_fat = "lamb", chanterelle = "mushroom", penny_bun = "mushroom", oyster_mushroom = "mushroom", truffle = "mushroom", desert_truffle = "mushroom",
	scallion = "onion", wild_garlic = "garlic"}
## what the soup calls the juice of a food that goes by another name in the kitchen
const JUICE := {beef = "meat", patty = "meat", lamb_ribs = "lamb", lamb_shank = "lamb", brisket = "meat", short_ribs = "meat", venison = "meat", camel = "meat", turkey = "chicken", quail = "chicken", dough = "flour"}
const PLAIN := {colour = Color(0.91, 0.75, 0.24), deep = Color(0.60, 0.34, 0.09), cloud = 0.55, fat = 1.0, thick = 0.22, white = 0.0}      # nobody knows any more what it was made of

const NONE := ["water", "broth", "glaze", "burnt", "mush", "old_green", "beet", "egg_white", "egg_yolk"]
const CREAMY := Color(0.97, 0.90, 0.74)      # what boils hard for long
const EYE := Color(1.0, 0.80, 0.22)

static var _lines := {}
static var _rich := {}


## How much broth its juice makes of water: 1 like meat, 0 none at all. What is poured or strewn in makes none
static func rich(kind: String) -> float:
	if not _rich.has(kind):
		var cooks := kind == "food" or Larder.has(kind) and float(Larder.line(kind).secs) > 0.0
		_rich[kind] = 0.0 if kind in NONE else float(Brew.KINDS.get(kind, {}).get("rich", 1.0 if cooks else 0.0))
	return _rich[kind]


## What comes out of this food while it cooks, a name in Brew.KINDS. "food": nobody has thought of it yet
static func juice(kind: String) -> String:
	if Brew.KINDS.has(kind):
		return kind
	if kind.begins_with("duck_") or kind == "cut_duck":      # for the larder it is a chicken
		return "duck"
	var food: String = Larder.SAME.get(kind, kind)
	food = JUICE.get(food, food)
	return food if Brew.KINDS.has(food) else "food"


static func line(kind: String) -> Dictionary:
	if not _lines.has(kind):
		var l := PLAIN.duplicate()
		l.name = "vegetable"
		l.eye = EYE
		var like: String = LIKE.get(kind, kind)
		if ALL.has(like):
			l.merge(ALL[like], true)
		else:
			var own: Color = Brew.KINDS.get(kind, PLAIN).colour
			l.merge({colour = PLAIN.colour.lerp(own, 0.45), deep = PLAIN.deep.lerp(own * 0.6, 0.45), cloud = 0.40, fat = 0.1, thick = 0.10, white = 0.0}, true)
		l.make_read_only()
		_lines[kind] = l
	return _lines[kind]


## Everything about the broth in there: colour, deep, eye, cloud, fat, thick, white, and `of`: {chicken = 0.7, vegetable = 0.3}
static func of(parts: Dictionary) -> Dictionary:
	var there := float(parts.get("broth", 0.0)) + float(parts.get("glaze", 0.0)) / Stew.LEFT
	var out := {of = {}}
	var all := 0.0
	var c := Vector3.ZERO
	var d := Vector3.ZERO
	var e := Vector3.ZERO
	var fat := 0.0
	var sums := {cloud = 0.0, thick = 0.0, white = 0.0}
	if there > 0.5:
		for k: String in parts:
			var w := float(parts[k]) * rich(k) * Liquids.RICH
			if w <= 0.0:
				continue
			var l := line(k)
			all += w
			c += paint(l.colour) * w
			d += paint(l.deep) * w
			e += paint(l.eye) * w * float(l.fat)
			fat += w * float(l.fat)
			for s: String in sums:
				sums[s] += w * float(l[s])
			out.of[l.name] = float(out.of.get(l.name, 0.0)) + w
	for k: String in out.of:
		out.of[k] /= all
	var lost := maxf(there - all, 0.0) if there > 0.5 else 1.0      # a broth that was simply there
	if lost > there * 0.02:
		c += paint(PLAIN.colour) * lost
		d += paint(PLAIN.deep) * lost
		e += paint(EYE) * lost
		fat += lost
		for s: String in sums:
			sums[s] += lost * float(PLAIN[s])
		all += lost
	out.colour = c / all
	out.deep = d / all
	out.eye = unpaint(e / maxf(fat, 0.0001)) if fat > 0.0 else EYE
	out.fat = fat / all
	for s: String in sums:
		out[s] = sums[s] / all
	return out


static func creamy() -> Vector3:
	return _white


static var _white := paint(CREAMY)


## colours mix like paint, see Brew._know
static func paint(c: Color) -> Vector3:
	return Vector3(log(c.r + 0.02), log(c.g + 0.02), log(c.b + 0.02))


static func unpaint(v: Vector3) -> Color:
	return Color(exp(v.x) - 0.02, exp(v.y) - 0.02, exp(v.z) - 0.02)
