class_name Wrap
extends RefCounted
## One stuffed thing: what it is wrapped in, what is in it, how well it was closed, and what the pot has done to it since.

var kind := "leaf"               # what is round it: leaf, onion, zucchini, aubergine, pepper, tomato. Or a rib: that is nothing but itself
var fill := {}                   # what is in it, see Lot.handful
var tight := 0.0                 # 0 falls open by itself .. 0.4 as firm as it gets
var seed := 0.0                  # which leaf picture (whole part) and a number of its own (the rest)
var skin := 0.0                  # how far the leaf is: 0 raw, 1 soft, 2 falls apart
var done := 0.0                  # the rice in it
var meat := 0.0                  # and the meat
var drunk := 0.0                 # grams of sauce it drank
var salt := 0.0                  # grams that came with it
var sauce := 0.0                 # how much it shines
var black := 0.0                 # see Browning
var burst := 0.0                 # 0 whole .. 1 open
var open := 0.0                  # a vegetable: 1 when its inside is out

const KEEP := ["tight", "seed", "skin", "done", "meat", "drunk", "salt", "sauce", "black", "burst", "open"]
const CUPS := ["zucchini", "aubergine", "pepper", "tomato"]                       # they stand, are cut open and get a cap
const SHELL := 0.74              # an onion's shell is so much smaller than a vine leaf
## [half as long, half as thick] in metres, and how many millilitres go in
const BODY := {zucchini = [Vector2(0.052, 0.0200), 66.0], aubergine = [Vector2(0.050, 0.0250), 78.0], pepper = [Vector2(0.034, 0.0315), 96.0],
	tomato = [Vector2(0.0275, 0.0305), 68.0], rib = [Vector2(0.050, 0.0125), 0.0]}
const LONG := 0.165              # a leaf, the same numbers as in wrap.gdshaderinc
const HALF := 0.053
const SKIN := 0.0016
const LEAST := 10.0              # millilitres: less is an empty leaf
const MOST := 66.0               # more than this doesn't stay in


func ml() -> float:
	return fill.get("ml", 0.0)


func cup() -> bool:
	return kind in CUPS


## a leaf or a shell: it is rolled up
func rolled() -> bool:
	return kind == "leaf" or kind == "onion"


## how much of the picture's leaf it is
func scale() -> float:
	return SHELL if kind == "onion" else 1.0


## more than this doesn't stay in
func most() -> float:
	return MOST * pow(scale(), 2.0) if rolled() else float(BODY[kind][1]) * 1.45


## a vegetable: how high the filling stands in it, 1 at its rim
func level() -> float:
	return ml() * (1.0 + 0.26 * clampf(done, 0.0, 1.0)) / maxf(float(BODY[kind][1]), 1.0) if cup() else 0.0


## [half as long, half as thick], as it is now
func size() -> Vector2:
	if rolled():
		return Vector2(HALF * scale(), girth())
	var b: Vector2 = BODY[kind][0] if BODY.has(kind) else Vector2(0.05, 0.015)
	return b * (1.0 - 0.07 * clampf(meat, 0.0, 1.0)) if kind == "rib" else b


## its own colours and shape: a number of its own, and for leaves which picture
static func new_seed(k: String) -> float:
	return (float(randi() % 2) if k == "leaf" else 2.0 + float(randi() % 2) if k == "onion" else 0.0) + randf() * 0.98


## how thick the filling is in its leaf, before cooking. A finger of it, as long as the roll
static func radius(much: float) -> float:
	return sqrt(maxf(much, 0.0) * 1e-6 / (PI * HALF * 1.84))


## as thick as it is now: rice swells, and a leaf gives way until it can't
func fat() -> float:
	return radius(ml() * (1.0 + 0.55 * clampf(done, 0.0, 1.0)) / pow(scale(), 3.0))


## half its height, rolled up
func girth() -> float:
	if not rolled():
		return size().y
	return (maxf(fat(), 0.0035) + SKIN * 2.0) * (1.0 - 0.25 * clampf(tight, 0.0, 0.4)) * scale()


## for the picture: x rolled, y fat in 5 cm, z leaf and number, w lies
func numbers(s: float) -> Color:
	return Color(s, fat() / 0.05, seed, 1.0)


func looks() -> Color:
	return Color(clampf(skin, 0.0, 1.0), black, burst, sauce)


## grams of dry rice in it
func rice() -> float:
	return float(fill.get("parts", {}).get("rice", 0.0))


func grams() -> float:
	return Lot.weigh(fill.get("parts", {})) + drunk + (5.0 if rolled() else 40.0 if kind == "rib" else 30.0)


func pack() -> Array:
	return [kind, fill.get("parts", {}), fill.get("ml", 0.0), PackedFloat32Array(KEEP.map(func(k: String) -> float: return get(k)))]


static func from(w: Array) -> Wrap:
	if w.size() != 4 or not w[0] is String or not w[1] is Dictionary or not w[3] is PackedFloat32Array or w[3].size() != KEEP.size() or not (w[2] is float) or not is_finite(w[2]):
		return null
	for k: Variant in w[1]:
		if not (k is String or k is StringName) or not w[1][k] is float or not is_finite(w[1][k]):
			return null
	if w[0] != "leaf" and w[0] != "onion" and not BODY.has(w[0]):
		return null
	var o := Wrap.new()
	o.kind = w[0]
	if w[1]:
		var l := Lot.look_of(w[1])
		o.fill = {parts = w[1].duplicate(), ml = clampf(w[2], 0.0, 200.0), share = l[0], tint = l[1]}
	for i in KEEP.size():
		if not is_finite(w[3][i]):
			return null
		o.set(KEEP[i], w[3][i])
	return o
