class_name Brew
extends RefCounted
## What is in a pot, a bowl or a ladle: so many millilitres of this and that, and how hot it is.
## Colour, thickness and fat follow from the mix. A new liquid is one more line in KINDS.
##
## colour  what it looks like on its own, sRGB
## thin    and in a thin stream, if that is different
## tint    how strongly it colours the rest (beetroot colours a whole pot, water nothing)
## thick   0 water ... 1 porridge
## fat     golden eyes on the surface
## cloud   1 hides what is in it, 0 is clear
## rich    how golden the broth gets from it: 1 like meat, 0 not at all
## eye     what it colours the fat on the soup, chili and paprika do that
## fades   what it turns into in boiling soup, in `keeps` seconds

static var KINDS := {
	water = {colour = Color(0.60, 0.68, 0.66), tint = 0.03, thick = 0.0, fat = 0.0, cloud = 0.1},
	broth = {colour = Color(0.91, 0.75, 0.24), tint = 1.0, thick = 0.22, fat = 1.0, cloud = 0.55},
	glaze = {colour = Color(0.60, 0.34, 0.09), tint = 6.0, thick = 1.6, fat = 3.0, cloud = 0.9},      # what is left of broth when its water has gone
	cream = {colour = Color(0.97, 0.88, 0.70), tint = 4.0, thick = 0.40, fat = 0.0, cloud = 1.0},
	beet = {colour = Color(0.74, 0.14, 0.47), tint = 5.0, thick = 0.25, fat = 0.1, cloud = 0.7},
	oil = {colour = Color(0.80, 0.62, 0.16), tint = 1.2, thick = 0.25, fat = 1.0, cloud = 0.10},
	honey = {colour = Color(0.92, 0.75, 0.28), thin = Color(0.74, 0.68, 0.22), tint = 2.0, thick = 0.75, fat = 0.0, cloud = 0.25},
	# ---- what food gives away while it cooks. A millilitre of it is the colour of 4 grams, see Liquids.JUICE
	carrot = {colour = Color(0.88, 0.42, 0.06), tint = 12.0, thick = 0.3, fat = 0.5, cloud = 0.8},
	onion = {colour = Color(0.74, 0.50, 0.17), tint = 9.0, thick = 0.3, fat = 0.0, cloud = 0.6},
	mushroom = {colour = Color(0.54, 0.42, 0.22), tint = 8.0, thick = 0.5, fat = 0.1, cloud = 0.9, rich = 0.8},
	potato = {colour = Color(0.92, 0.84, 0.64), tint = 7.0, thick = 2.6, fat = 0.0, cloud = 1.0, rich = 0.15},
	beetroot = {colour = Color(0.74, 0.14, 0.47), tint = 12.0, thick = 0.3, fat = 0.0, cloud = 0.7, rich = 0.3},
	tomato = {colour = Color(0.80, 0.13, 0.04), watery = Color(0.84, 0.39, 0.13), tint = 9.0, thick = 0.9, fat = 0.0, cloud = 0.9, rich = 0.5},
	pumpkin = {colour = Color(0.96, 0.62, 0.15), tint = 11.0, thick = 2.4, fat = 0.0, cloud = 1.0, rich = 0.5},
	garlic = {colour = Color(0.88, 0.80, 0.58), tint = 6.0, thick = 0.3, fat = 0.0, cloud = 0.8, rich = 1.0},
	chili = {colour = Color(0.86, 0.27, 0.05), tint = 14.0, thick = 0.1, fat = 2.0, cloud = 0.4, rich = 0.4, eye = Color(0.92, 0.22, 0.03)},
	pepper = {colour = Color(0.82, 0.18, 0.04), tint = 6.0, thick = 0.3, fat = 0.0, cloud = 0.6, rich = 0.5},
	lemon = {colour = Color(0.96, 0.90, 0.50), tint = 2.0, thick = 0.0, fat = 0.0, cloud = 0.3, rich = 0.0},
	aubergine = {colour = Color(0.46, 0.33, 0.16), tint = 5.0, thick = 1.0, fat = 0.0, cloud = 0.9, rich = 0.5},
	aubergine_flesh = {colour = Color(0.58, 0.46, 0.25), tint = 5.0, thick = 1.4, fat = 0.0, cloud = 1.0, rich = 0.7},
	zucchini = {colour = Color(0.62, 0.66, 0.24), tint = 4.0, thick = 0.5, fat = 0.0, cloud = 0.6, rich = 0.4},
	# green ones stay green for a while only: `fades` is what they turn into, `keeps` how many seconds it takes in boiling soup
	spinach = {colour = Color(0.31, 0.45, 0.12), tint = 16.0, thick = 0.5, fat = 0.0, cloud = 0.9, rich = 0.25, fades = "old_green", keeps = 60.0},
	peas = {colour = Color(0.36, 0.62, 0.08), tint = 10.0, thick = 1.8, fat = 0.0, cloud = 1.0, rich = 0.3, fades = "old_green", keeps = 150.0},
	parsley = {colour = Color(0.20, 0.47, 0.07), tint = 9.0, thick = 0.2, fat = 0.0, cloud = 0.5, rich = 0.2, fades = "old_green", keeps = 60.0},
	mint = {colour = Color(0.24, 0.45, 0.09), tint = 7.0, thick = 0.1, fat = 0.0, cloud = 0.4, rich = 0.1, fades = "old_green", keeps = 60.0},
	dill = {colour = Color(0.26, 0.48, 0.07), tint = 7.0, thick = 0.1, fat = 0.0, cloud = 0.4, rich = 0.2, fades = "old_green", keeps = 60.0},
	wild_garlic = {colour = Color(0.18, 0.47, 0.06), tint = 14.0, thick = 0.4, fat = 0.0, cloud = 0.8, rich = 0.25, fades = "old_green", keeps = 60.0},
	sorrel = {colour = Color(0.30, 0.46, 0.06), tint = 14.0, thick = 0.5, fat = 0.0, cloud = 0.8, rich = 0.25, fades = "old_green", keeps = 25.0},
	vine_leaf = {colour = Color(0.36, 0.38, 0.08), tint = 5.0, thick = 0.1, fat = 0.0, cloud = 0.5, rich = 0.2},
	scallion = {colour = Color(0.50, 0.62, 0.20), tint = 5.0, thick = 0.1, fat = 0.0, cloud = 0.4, rich = 0.6, fades = "old_green", keeps = 90.0},
	basil = {colour = Color(0.22, 0.46, 0.08), tint = 8.0, thick = 0.1, fat = 0.0, cloud = 0.5, rich = 0.2, fades = "old_green", keeps = 60.0},
	cucumber = {colour = Color(0.72, 0.78, 0.42), tint = 2.0, thick = 0.1, fat = 0.0, cloud = 0.3, rich = 0.15},
	corn = {colour = Color(0.96, 0.80, 0.26), tint = 5.0, thick = 0.8, fat = 0.0, cloud = 0.9, rich = 0.4},
	black_olives = {colour = Color(0.36, 0.27, 0.15), tint = 6.0, thick = 0.1, fat = 1.0, cloud = 0.7, rich = 0.2},
	green_olives = {colour = Color(0.60, 0.58, 0.24), tint = 4.0, thick = 0.1, fat = 1.0, cloud = 0.5, rich = 0.2},
	pickles = {colour = Color(0.86, 0.52, 0.46), tint = 3.0, thick = 0.0, fat = 0.0, cloud = 0.7, rich = 0.0},
	onion_sumac = {colour = Color(0.66, 0.34, 0.20), tint = 6.0, thick = 0.1, fat = 0.0, cloud = 0.7, rich = 0.5},
	pomegranate = {colour = Color(0.80, 0.27, 0.18), tint = 4.0, thick = 0.1, fat = 0.0, cloud = 0.95, rich = 0.0},      # never clear: that looks like wine
	pomegranate_rind = {colour = Color(0.60, 0.44, 0.16), tint = 5.0, thick = 0.1, fat = 0.0, cloud = 0.8, rich = 0.1},
	falafel = {colour = Color(0.58, 0.46, 0.20), tint = 6.0, thick = 2.0, fat = 0.5, cloud = 1.0, rich = 0.1},
	noodles = {colour = Color(0.95, 0.91, 0.78), tint = 3.0, thick = 1.2, fat = 0.0, cloud = 0.9, rich = 0.0},
	cheese = {colour = Color(0.95, 0.91, 0.76), tint = 3.0, thick = 0.8, fat = 1.5, cloud = 1.0, rich = 0.0},
	mozzarella = {colour = Color(0.95, 0.92, 0.80), tint = 3.0, thick = 1.2, fat = 1.5, cloud = 1.0, rich = 0.0},
	melting_cheese = {colour = Color(0.94, 0.76, 0.34), tint = 3.0, thick = 1.6, fat = 3.0, cloud = 1.0, rich = 0.0},
	boiled_egg = {colour = Color(0.90, 0.90, 0.84), tint = 0.2, thick = 0.0, fat = 0.0, cloud = 0.2, rich = 0.0},
	old_green = {colour = Color(0.27, 0.27, 0.05), tint = 12.0, thick = 0.5, fat = 0.0, cloud = 0.9},
	meat = {colour = Color(0.70, 0.49, 0.14), tint = 3.0, thick = 0.4, fat = 5.0, cloud = 0.7},
	lamb = {colour = Color(0.70, 0.50, 0.17), tint = 3.0, thick = 0.4, fat = 6.0, cloud = 0.7},
	chicken = {colour = Color(0.95, 0.83, 0.40), tint = 2.0, thick = 0.2, fat = 4.0, cloud = 0.3, rich = 0.8},
	bone = {colour = Color(0.58, 0.38, 0.10), tint = 6.0, thick = 0.5, fat = 4.0, cloud = 0.6, rich = 3.0},
	duck = {colour = Color(0.86, 0.66, 0.28), tint = 2.0, thick = 0.2, fat = 9.0, cloud = 0.4, rich = 0.9},
	marinated_chicken = {colour = Color(0.88, 0.58, 0.16), tint = 5.0, thick = 0.4, fat = 5.0, cloud = 0.7, rich = 0.8, eye = Color(0.96, 0.52, 0.08)},      # its yogurt and spices wash off
	marinated_beef = {colour = Color(0.68, 0.40, 0.12), tint = 5.0, thick = 0.5, fat = 5.0, cloud = 0.8, eye = Color(0.96, 0.48, 0.08)},
	sujuk = {colour = Color(0.80, 0.38, 0.10), tint = 7.0, thick = 0.3, fat = 12.0, cloud = 0.7, eye = Color(0.94, 0.30, 0.04)},
	beef_shank = {colour = Color(0.64, 0.43, 0.12), tint = 4.0, thick = 0.5, fat = 5.0, cloud = 0.65, rich = 2.0},      # its marrow melts
	liver = {colour = Color(0.52, 0.37, 0.19), tint = 5.0, thick = 0.5, fat = 1.0, cloud = 0.95, rich = 0.7},
	sausage = {colour = Color(0.76, 0.50, 0.18), tint = 4.0, thick = 0.3, fat = 9.0, cloud = 0.7, rich = 0.8, eye = Color(0.95, 0.56, 0.12)},
	pastirma = {colour = Color(0.74, 0.37, 0.12), tint = 7.0, thick = 0.4, fat = 4.0, cloud = 0.8, eye = Color(0.93, 0.36, 0.06)},      # its crust of fenugreek and paprika washes off
	tail_fat = {colour = Color(0.94, 0.86, 0.60), tint = 1.0, thick = 0.1, fat = 30.0, cloud = 0.5, rich = 0.5},
	carp = {colour = Color(0.90, 0.83, 0.62), tint = 3.0, thick = 0.3, fat = 1.5, cloud = 0.7, rich = 0.6},
	shrimp = {colour = Color(0.90, 0.50, 0.26), tint = 3.0, thick = 0.2, fat = 0.5, cloud = 0.5, rich = 2.5},
	lentils = {colour = Color(0.88, 0.70, 0.14), tint = 9.0, thick = 3.0, fat = 0.0, cloud = 1.0, rich = 0.1},
	rice = {colour = Color(0.96, 0.93, 0.82), tint = 4.0, thick = 2.0, fat = 0.0, cloud = 0.9, rich = 0.1},
	flour = {colour = Color(0.93, 0.86, 0.70), tint = 5.0, thick = 9.0, fat = 0.0, cloud = 1.0, rich = 0.0, fades = "roux", keeps = 14.0},
	roux = {colour = Color(0.91, 0.80, 0.57), tint = 5.0, thick = 9.0, fat = 0.0, cloud = 1.0, rich = 0.0},      # flour that has cooked: it binds just as well and no longer tastes raw
	thick_cream = {colour = Color(0.95, 0.84, 0.62), tint = 4.0, thick = 1.1, fat = 0.0, cloud = 1.0},      # what is left of cream when its water has gone
	sugar_grains = {colour = Color(0.91, 0.87, 0.78), tint = 2.0, thick = 0.7, fat = 0.0, cloud = 1.0},      # more sugar than there is water to hold it
	caramel = {colour = Color(0.60, 0.31, 0.07), tint = 9.0, thick = 0.8, fat = 0.0, cloud = 1.0, rich = 0.3},      # never clear: that looks like something else
	mush = {colour = Color(0.88, 0.78, 0.55), tint = 3.0, thick = 5.0, fat = 0.0, cloud = 1.0},     # out of what has cooked to pieces: thickens, tastes of nothing
	bread = {colour = Color(0.72, 0.52, 0.28), tint = 12.0, thick = 6.0, fat = 0.0, cloud = 1.0, rich = 0.0},
	walnut = {colour = Color(0.27, 0.15, 0.07), tint = 20.0, thick = 0.4, fat = 1.5, cloud = 0.8, rich = 0.4},
	turmeric = {colour = Color(0.94, 0.78, 0.00), tint = 600.0, thick = 0.0, fat = 0.0, cloud = 0.8},
	saffron = {colour = Color(0.98, 0.64, 0.02), tint = 2400.0, thick = 0.0, fat = 0.0, cloud = 0.4},
	burnt = {colour = Color(0.05, 0.03, 0.02), tint = 40.0, thick = 0.4, fat = 0.0, cloud = 1.0},
	food = {colour = Color(0.55, 0.38, 0.18), tint = 14.0, thick = 0.4, fat = 0.2, cloud = 0.8},
}

## these come down in a slow string that lays itself in folds
const FOLDS := {honey = 1.0, tahini = 0.8, pomegranate_molasses = 0.7, date_syrup = 0.9, mush = 0.6}

static func _static_init() -> void:
	Plugs.add_to(KINDS, "drinks", true)                     # whoever brings a liquid knows best how it looks


var parts := {}                  # kind -> millilitres
var bits := {}                   # "#carrot" and so on -> how many pieces of it (Bits)
var melted := {}                 # "~salt", "~sweet": grams of whatever has dissolved in it. Takes no room, has no colour
var loose := {}                  # what swims in it by the spoonful: "%lentils" dry grams, "%lentils.w" the water in them, "%lentils.d" grams times how done
var heat := 20.0                 # degrees
var _broth := {}
var _eye := Broths.EYE
var _sum := -1.0
var _colour := Color.BLACK
var _thin := Color.BLACK
var _pure := Color.BLACK
var _thick := 0.0
var _fat := 0.0
var _cloud := 0.0
var _pulp := 0.0
var _swim := 0.0                 # millilitres of all that swims loose

const CREAM := "~creamy"         # so many millilitres of the broth have gone white. No taste, it only travels like one
const COOKED := "~cooked"        # and so many of all it holds have been hot. A salad soup is meant to be cold, one that went cold is not
const WHITE := 2.6
const EYES := 900.0               # a little chili colours all the fat there is
const DENSE := 1.35              # grams in a millilitre of dry grain, without the air between


func _init(what := {}, degrees := 20.0) -> void:
	add(what, degrees)
	heat = degrees


## liquid, pieces and what is dissolved, the way it travels
func everything() -> Dictionary:
	return parts.merged(bits).merged(melted).merged(loose)


## what these stand for: is there such a thing at all?
static func knows(k: String) -> bool:
	return KINDS.has(k) or k in [CREAM, COOKED] or k.begins_with("%") and Grain.ALL.has(name_of(k)) and k.substr(1).trim_prefix(name_of(k)) in ["", ".w", ".d"]


## "%lentils.w" -> "lentils"
static func name_of(k: String) -> String:
	return k.substr(1).get_slice(".", 0)


## millilitres this much of it takes up
static func room_of(k: String, much: float) -> float:
	if KINDS.has(k):
		return much
	return 0.0 if not k.begins_with("%") or k.ends_with(".d") else much if k.ends_with(".w") else much / DENSE


## what swims in there loose: ["lentils", "rice"]
func swimmers() -> Array[String]:
	var out: Array[String] = []
	for k: String in loose:
		if not "." in k:
			out.append(name_of(k))
	return out


func grams_of(food: String) -> float:
	return loose.get("%" + food, 0.0)


func water_in(food: String) -> float:
	return loose.get("%" + food + ".w", 0.0)


## 0 raw, 1 done, 2 mush
func done_of(food: String) -> float:
	return float(loose.get("%" + food + ".d", 0.0)) / maxf(grams_of(food), 0.001)


func swim_ml() -> float:
	_know()
	return _swim


## the liquid alone, without what swims in it
func liquid() -> float:
	return amount() - swim_ml()


## grams in a litre: the same salt is stronger in less soup
func strong(what: String) -> float:
	return float(melted.get(what, 0.0)) * 1000.0 / maxf(amount(), 1.0)


func pieces() -> int:
	var n := 0
	for k: String in bits:
		n += int(bits[k])
	return n


func amount() -> float:
	_know()
	return _sum


func colour() -> Color:
	_know()
	return _colour


## the same in a thin stream, where light comes through: strong tea is nearly black in the pot and golden brown on its way down
func thin() -> Color:
	_know()
	return _thin


## what gives it its colour, without the water: a little beetroot in a pot of water is that red, only weaker. Together with the water's own colour it was mauve
func pure() -> Color:
	_know()
	return _pure


func thick() -> float:
	_know()
	return _thick


## how much of it is food that has boiled to pieces, 0..1: one sees it in there. Milk, oil and honey are smooth
func pulp() -> float:
	_know()
	return _pulp


func _pulpy() -> float:
	var much := 0.0
	for k: String in parts:
		if KINDS.get(k, {}).has("rich") or k in ["mush", "food", "carrot", "onion", "meat", "lamb"]:
			much += float(parts[k])
	return smoothstep(0.01, 0.10, much / maxf(amount(), 1.0))


func fat() -> float:
	_know()
	return _fat


## the colour of the fat that swims on it
func eye() -> Color:
	_know()
	return _eye


func cloud() -> float:
	_know()
	return _cloud


func _know() -> void:
	if _sum >= 0.0:
		return
	_sum = 0.0
	_pulp = _pulpy()
	var w := 0.0
	var veil := 0.0
	var c := Vector3.ZERO
	var c2 := Vector3.ZERO
	_thick = 0.0
	_fat = 0.0
	_cloud = 0.0
	_swim = 0.0
	_broth = {}
	if parts.has("broth") or parts.has("glaze"):
		_broth = Broths.of(parts)
	var creamy := creaminess()
	var eyes := 0.0
	var e := Vector3.ZERO
	var all := 0.0
	for k: String in parts:
		all += float(parts[k])
	var weak := smoothstep(0.35, 0.75, (float(parts.get("water", 0.0)) + float(parts.get("broth", 0.0))) / maxf(all, 0.001))
	for k: String in parts:
		var ml: float = parts[k]
		var card: Dictionary = KINDS[k]
		_sum += ml
		if k == "broth" or k == "glaze":                         # what it is made of says how it looks
			var t := ml * float(card.tint)
			var look: Vector3 = _broth.colour if k == "broth" else _broth.deep
			var on := ml * float(card.fat) * float(_broth.fat)
			eyes += on
			e += Broths.paint(_broth.eye) * on
			look = look.lerp(Broths.creamy(), creamy)
			w += t
			veil += t
			c += look * t
			c2 += look * t
			_thick += ml * (float(_broth.thick) + creamy * 0.12) * float(card.thick) / float(KINDS.broth.thick)
			_fat += on * (1.0 - 0.7 * creamy)
			_cloud += t * lerpf(float(_broth.cloud) if k == "broth" else 0.9, 1.0, creamy)
			continue
		var t: float = ml * card.tint
		w += t
		var col: Color = card.colour
		if card.has("watery"):                                  # tomatoes in a pan cook down to a deep red sauce, in a pot of water they make an orange soup
			col = col.lerp(card.watery, weak)
		# colours mix like paint, not like light: red and cream give a warm pink, never grey
		c += Vector3(log(col.r + 0.02), log(col.g + 0.02), log(col.b + 0.02)) * t
		col = card.get("thin", col)
		c2 += Vector3(log(col.r + 0.02), log(col.g + 0.02), log(col.b + 0.02)) * t
		_thick += ml * float(card.thick)
		_fat += ml * float(card.fat)
		if card.has("eye"):
			eyes += ml * EYES
			e += Broths.paint(card.eye) * ml * EYES
		var dims := t if k != "water" else ml * 0.5             # water has no colour of its own, but it lets one see further down
		veil += dims
		_cloud += dims * float(card.cloud)
	if creamy > 0.0:                                             # and it veils the juices as well
		var t := float(melted[CREAM]) * WHITE
		w += t
		veil += t
		_cloud += t
		c += Broths.creamy() * t
		c2 += Broths.creamy() * t
	var wet := _sum
	for food in swimmers():                                      # grains give the soup hardly any colour, but nothing else is there when it is all porridge
		var ml := room_of("%" + food, grams_of(food)) + water_in(food)
		var g := Grain.line(food)
		var col: Color = (g.raw as Color).lerp(g.done, clampf(done_of(food), 0.0, 1.0))
		var t := ml * 0.15
		w += t
		veil += t
		_cloud += t
		c += Vector3(log(col.r + 0.02), log(col.g + 0.02), log(col.b + 0.02)) * t
		c2 += Vector3(log(col.r + 0.02), log(col.g + 0.02), log(col.b + 0.02)) * t
		_swim += ml
	_sum += _swim
	_eye = Broths.unpaint(e / eyes) if eyes > 0.0 else Broths.EYE
	if w > 0.0:
		var clean := KINDS.water.colour as Color
		var t := minf(float(parts.get("water", 0.0)) * float(KINDS.water.tint), w)
		var p := (c - Vector3(log(clean.r + 0.02), log(clean.g + 0.02), log(clean.b + 0.02)) * t) / (w - t) if w - t > 0.001 * w else Broths.paint(clean)
		_pure = Broths.unpaint(p)
		c /= w
		c2 /= w
		_thin = Color(exp(c2.x) - 0.02, exp(c2.y) - 0.02, exp(c2.z) - 0.02)
		_cloud /= veil
		_colour = Color(exp(c.x) - 0.02, exp(c.y) - 0.02, exp(c.z) - 0.02)
	if _sum > 0.0:
		_thick = _thick / maxf(wet, 1.0) + smoothstep(0.30, 0.75, _swim / _sum) * 0.9
		_fat /= _sum


## takes this much out and gives back what it was
func take(ml: float) -> Dictionary:
	var all := amount()
	var out := {}
	if all <= 0.0 or ml <= 0.0:
		return out
	var share := minf(1.0, ml / all)
	for k: String in parts:
		out[k] = float(parts[k]) * share
	for k: String in melted:
		out[k] = float(melted[k]) * share
	for k: String in loose:
		out[k] = float(loose[k]) * share
	add(out, heat, -1.0)
	return out


## the same, but only what is liquid: what dissolved in it comes along
func drain(ml: float) -> Dictionary:
	var out := {}
	var share := clampf(ml / maxf(liquid(), 0.001), 0.0, 1.0)
	for m: Dictionary in [parts, melted]:
		for k: String in m:
			out[k] = float(m[k]) * share
	add(out, heat, -1.0)
	return out


func add(what: Dictionary, degrees: float, sign_ := 1.0) -> void:
	var had := amount()
	var more := 0.0
	for k: String in what:
		if KINDS.has(k):
			parts[k] = maxf(0.0, float(parts.get(k, 0.0)) + float(what[k]) * sign_)
			more += float(what[k])
			if parts[k] < 0.01:
				parts.erase(k)
		elif k.begins_with("#"):
			bits[k] = maxi(0, int(bits.get(k, 0)) + int(what[k]) * int(sign_))
			if bits[k] == 0:
				bits.erase(k)
		elif k.begins_with("~"):
			melted[k] = maxf(0.0, float(melted.get(k, 0.0)) + float(what[k]) * sign_)
			if melted[k] < 0.0005:
				melted.erase(k)
		elif k.begins_with("%") and knows(k):
			loose[k] = maxf(0.0, float(loose.get(k, 0.0)) + float(what[k]) * sign_)
			more += room_of(k, what[k])
	if sign_ < 0.0:
		_clear_loose()
	if sign_ > 0.0 and had + more > 0.0:
		heat = (heat * had + degrees * more) / (had + more)
	_sum = -1.0


## water that food cooks in becomes broth
func enrich(ml: float) -> void:
	turn("water", "broth", ml)


func _clear_loose() -> void:
	for food in swimmers():
		if grams_of(food) < 0.02:
			for k in ["", ".w", ".d"]:
				loose.erase("%" + food + k)


## One liquid becomes another (or "": steam), as much of it as there is. Gives back how much that was.
## Water can also go into what swims in it ("%lentils.w"), that can get done (from "", to "%lentils.d"), and so many grams of it
## can fall to pieces ("%lentils" to "lentils") or become something else that swims ("%flour" to "%lump"). And broth can go white (from "" to CREAM)
func turn(from: String, to: String, ml: float) -> float:
	if to in [CREAM, COOKED]:
		if from == "" and ml > 0.0:
			melted[to] = float(melted.get(to, 0.0)) + ml
			_sum = -1.0
		return ml if from == "" else 0.0
	if from == "":
		if ml <= 0.0 or not to.ends_with(".d") or not loose.has("%" + name_of(to)):
			return 0.0
		loose[to] = float(loose.get(to, 0.0)) + ml
		_sum = -1.0
		return ml
	if from.begins_with("%"):
		var g := minf(ml, float(loose.get(from, 0.0)))
		if g <= 0.0 or from == to or "." in from:
			return 0.0
		var share := g / float(loose[from])
		var room := 0.0
		for k: String in ["", ".w", ".d"]:
			var much := float(loose.get(from + k, 0.0)) * share
			room += room_of(from + k, much)
			if loose.has(from + k):
				loose[from + k] -= much
			if to.begins_with("%") and much > 0.0:
				loose[to + k] = float(loose.get(to + k, 0.0)) + much
		if KINDS.has(to):
			parts[to] = float(parts.get(to, 0.0)) + room
		_clear_loose()
		_sum = -1.0
		return g
	var some := minf(ml, float(parts.get(from, 0.0)))
	if some <= 0.0 or from == to:
		return 0.0
	parts[from] = float(parts[from]) - some
	if parts[from] < 0.01:
		parts.erase(from)
	if to.begins_with("%"):
		loose[to] = float(loose.get(to, 0.0)) + some
	elif to:
		parts[to] = float(parts.get(to, 0.0)) + some
	_sum = -1.0
	return some


## 0 clear .. 1 white: how much of the broth has boiled hard for so long that its fat went into it
func creaminess() -> float:
	var there := float(parts.get("broth", 0.0)) + float(parts.get("glaze", 0.0)) / Stew.LEFT
	return clampf(float(melted.get(CREAM, 0.0)) / maxf(there, 1.0), 0.0, 1.0) if melted.has(CREAM) and there > 0.5 else 0.0


## how much of it has been hot at some time, 0 to 1
func cooked() -> float:
	return clampf(float(melted.get(COOKED, 0.0)) / maxf(amount(), 1.0), 0.0, 1.0)


## What kind of broth it is: {of = {chicken = 0.7, vegetable = 0.3}, eye = Color of the fat on it ...}, see Broths. Empty: it is none
func broth() -> Dictionary:
	_know()
	return _broth


## how strongly it colours what it falls into: water hardly, beetroot a lot
func tint() -> float:
	var t := 0.0
	for k: String in parts:
		t += float(parts[k]) * float(KINDS[k].tint)
	return t / maxf(amount(), 0.001)


## 1: pure honey. Mixed with a little water it runs like anything else
func folds() -> float:
	var s := 0.0
	for k: String in FOLDS:
		s += float(parts.get(k, 0.0)) * float(FOLDS[k])
	return smoothstep(0.55, 0.95, s / maxf(amount(), 0.01))


## millilitres of clear fat that lie on top of it
func grease() -> float:
	return fat_in(parts)


## every clear fat there is, and how much of it is in such a list
const FATS := ["oil", "dihn", "sesame_oil"]


static func fat_in(what: Dictionary) -> float:
	var ml := 0.0
	for k: String in FATS:
		ml += float(what.get(k, 0.0))
	return ml


func empty() -> bool:
	return amount() < 0.5


static func amount_of(what: Dictionary) -> float:
	var s := 0.0
	for k: String in what:
		s += room_of(k, what[k])
	return s
