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

static var KINDS := {
	water = {colour = Color(0.60, 0.68, 0.66), tint = 0.03, thick = 0.0, fat = 0.0, cloud = 0.1},
	broth = {colour = Color(0.91, 0.75, 0.24), tint = 1.0, thick = 0.22, fat = 1.0, cloud = 0.55},
	beet = {colour = Color(0.62, 0.05, 0.20), tint = 5.0, thick = 0.25, fat = 0.1, cloud = 0.7},
	cream = {colour = Color(0.97, 0.88, 0.70), tint = 4.0, thick = 0.40, fat = 0.0, cloud = 1.0},
	# what food gives away while it cooks
	carrot = {colour = Color(0.88, 0.42, 0.06), tint = 12.0, thick = 0.3, fat = 0.5, cloud = 0.8},
	onion = {colour = Color(0.74, 0.50, 0.17), tint = 9.0, thick = 0.3, fat = 0.0, cloud = 0.6},
	bread = {colour = Color(0.72, 0.52, 0.28), tint = 12.0, thick = 6.0, fat = 0.0, cloud = 1.0},
	walnut = {colour = Color(0.27, 0.15, 0.07), tint = 20.0, thick = 0.4, fat = 1.5, cloud = 0.8},
	mushroom = {colour = Color(0.52, 0.36, 0.17), tint = 8.0, thick = 0.5, fat = 0.1, cloud = 0.9},
	meat = {colour = Color(0.64, 0.38, 0.12), tint = 3.0, thick = 0.4, fat = 5.0, cloud = 0.7},
	oil = {colour = Color(0.80, 0.62, 0.16), tint = 1.2, thick = 0.25, fat = 1.0, cloud = 0.10},
	honey = {colour = Color(0.72, 0.40, 0.08), tint = 2.0, thick = 1.0, fat = 0.0, cloud = 0.35},
	food = {colour = Color(0.55, 0.38, 0.18), tint = 14.0, thick = 0.4, fat = 0.2, cloud = 0.8},
}

static func _static_init() -> void:
	KINDS.merge(Plugs.lines("drinks"))


var parts := {}                  # kind -> millilitres
var bits := {}                   # "#carrot" and so on -> how many pieces of it (Bits)
var melted := {}                 # "~salt", "~sweet": grams of whatever has dissolved in it. Takes no room, has no colour
var heat := 20.0                 # degrees
var _sum := -1.0
var _colour := Color.BLACK
var _thin := Color.BLACK
var _thick := 0.0
var _fat := 0.0
var _cloud := 0.0


func _init(what := {}, degrees := 20.0) -> void:
	add(what, degrees)
	heat = degrees


## liquid, pieces and what is dissolved, the way it travels
func everything() -> Dictionary:
	return parts.merged(bits).merged(melted)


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


func thick() -> float:
	_know()
	return _thick


func fat() -> float:
	_know()
	return _fat


func cloud() -> float:
	_know()
	return _cloud


func _know() -> void:
	if _sum >= 0.0:
		return
	_sum = 0.0
	var w := 0.0
	var veil := 0.0
	var c := Vector3.ZERO
	var c2 := Vector3.ZERO
	_thick = 0.0
	_fat = 0.0
	_cloud = 0.0
	for k: String in parts:
		var ml: float = parts[k]
		var card: Dictionary = KINDS[k]
		_sum += ml
		var t: float = ml * card.tint
		w += t
		var col: Color = card.colour
		# colours mix like paint, not like light: red and cream give a warm pink, never grey
		c += Vector3(log(col.r + 0.02), log(col.g + 0.02), log(col.b + 0.02)) * t
		col = card.get("thin", col)
		c2 += Vector3(log(col.r + 0.02), log(col.g + 0.02), log(col.b + 0.02)) * t
		_thick += ml * float(card.thick)
		_fat += ml * float(card.fat)
		var dims := t if k != "water" else ml * 0.5             # water has no colour of its own, but it lets one see further down
		veil += dims
		_cloud += dims * float(card.cloud)
	if w > 0.0:
		c /= w
		c2 /= w
		_thin = Color(exp(c2.x) - 0.02, exp(c2.y) - 0.02, exp(c2.z) - 0.02)
		_cloud /= veil
		_colour = Color(exp(c.x) - 0.02, exp(c.y) - 0.02, exp(c.z) - 0.02)
	if _sum > 0.0:
		_thick /= _sum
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
	if sign_ > 0.0 and had + more > 0.0:
		heat = (heat * had + degrees * more) / (had + more)
	_sum = -1.0


## water that food cooks in becomes broth
func enrich(ml: float) -> void:
	turn("water", "broth", ml)


## one liquid becomes another (or "": steam), as much of it as there is. Gives back how much that was
func turn(from: String, to: String, ml: float) -> float:
	var some := minf(ml, float(parts.get(from, 0.0)))
	if some <= 0.0 or from == to:
		return 0.0
	parts[from] = float(parts[from]) - some
	if parts[from] < 0.01:
		parts.erase(from)
	if to:
		parts[to] = float(parts.get(to, 0.0)) + some
	_sum = -1.0
	return some


## how strongly it colours what it falls into: water hardly, beetroot a lot
func tint() -> float:
	var t := 0.0
	for k: String in parts:
		t += float(parts[k]) * float(KINDS[k].tint)
	return t / maxf(amount(), 0.001)


func empty() -> bool:
	return amount() < 0.5


static func amount_of(what: Dictionary) -> float:
	var s := 0.0
	for k: String in what:
		if KINDS.has(k):
			s += float(what[k])
	return s
