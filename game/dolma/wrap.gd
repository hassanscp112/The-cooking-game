class_name Wrap
extends RefCounted
## One stuffed thing: what it is wrapped in, what is in it, how well it was closed, and what the pot has done to it since.

var kind := "leaf"               # what is round it: leaf, onion, zucchini, aubergine, pepper, tomato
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

const KEEP := ["tight", "seed", "skin", "done", "meat", "drunk", "salt", "sauce", "black", "burst"]
const LONG := 0.165              # a leaf, the same numbers as in wrap.gdshaderinc
const HALF := 0.053
const SKIN := 0.0016
const LEAST := 10.0              # millilitres: less is an empty leaf
const MOST := 66.0               # more than this doesn't stay in


func ml() -> float:
	return fill.get("ml", 0.0)


## how thick the filling is in its leaf, before cooking. A finger of it, as long as the roll
static func radius(much: float) -> float:
	return sqrt(maxf(much, 0.0) * 1e-6 / (PI * HALF * 1.84))


## as thick as it is now: rice swells, and a leaf gives way until it can't
func fat() -> float:
	return radius(ml() * (1.0 + 0.55 * clampf(done, 0.0, 1.0)))


## half its height, rolled up
func girth() -> float:
	return (maxf(fat(), 0.0035) + SKIN * 2.0) * (1.0 - 0.25 * clampf(tight, 0.0, 0.4))


## for the picture: x rolled, y fat in 5 cm, z leaf and number, w lies
func numbers(s: float) -> Color:
	return Color(s, fat() / 0.05, seed, 1.0)


func looks() -> Color:
	return Color(clampf(skin, 0.0, 1.0), black, burst, sauce)


## grams of dry rice in it
func rice() -> float:
	return float(fill.get("parts", {}).get("rice", 0.0))


func grams() -> float:
	return Lot.weigh(fill.get("parts", {})) + drunk + 5.0


func pack() -> Array:
	return [kind, fill.get("parts", {}), fill.get("ml", 0.0), PackedFloat32Array(KEEP.map(func(k: String) -> float: return get(k)))]


static func from(w: Array) -> Wrap:
	if w.size() != 4 or not w[0] is String or not w[1] is Dictionary or not w[3] is PackedFloat32Array or w[3].size() != KEEP.size() or not (w[2] is float) or not is_finite(w[2]):
		return null
	for k: Variant in w[1]:
		if not (k is String or k is StringName) or not w[1][k] is float or not is_finite(w[1][k]):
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
