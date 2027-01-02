class_name Strewn
## What is strewn on a pizza by the handful, and what one piece of it is like. A new one is a line here, a card in part.gd and its shape in
## tools/art/toppings.py.

## part: its shape in toppings.glb ("": a strand of cheese). full: millilitres in a handful. ml: one piece, from and to. rate: how many fall in
## a second, held still and swung: calmly a handful is enough for the whole dough, in about five seconds. long: it is longish; so near to each other they don't lie across. pinch: how many a short press drops. most: how many a pizza shows. wide: how far about they fall.
## melts: this share of it runs like cheese. r: how far, metres. high: how high things lie on it. soft: how it goes in the oven, see
## strewn.gdshader (curls up, runs flat, shrinks). heap: how many lie on a full bowl, and how large they are there. deep: which dot of the picture is the shade between them
const KINDS := {
	melting_cheese = {part = "", full = 85.0, ml = [0.40, 0.85], rate = [14.0, 85.0], pinch = 12, most = 420, wide = 0.020, melts = 1.0, long = 0.012, r = 0.019, high = 0.0012},
	black_olives = {part = "Olive_Black", full = 21.0, ml = [0.55, 0.75], rate = [5.0, 24.0], pinch = 2, most = 64, wide = 0.022, melts = 0.0, r = 0.0072, high = 0.0040, soft = Vector3(0.0, 0.0, 0.14), heap = 34, deep = 0, hears = 1.1},
	green_olives = {part = "Olive_Green", full = 21.0, ml = [0.55, 0.75], rate = [5.0, 24.0], pinch = 2, most = 64, wide = 0.022, melts = 0.0, r = 0.0072, high = 0.0040, soft = Vector3(0.0, 0.0, 0.14), heap = 34, deep = 1, hears = 1.1},
	corn = {part = "Corn", full = 20.0, ml = [0.18, 0.25], rate = [12.0, 70.0], pinch = 7, most = 200, wide = 0.024, melts = 0.0, r = 0.0042, high = 0.0040, soft = Vector3(0.0, 0.0, 0.10), heap = 70, deep = 2, hears = 1.6},
	basil = {part = "Basil", full = 2.2, ml = [0.14, 0.20], rate = [2.2, 10.0], pinch = 1, most = 30, wide = 0.026, melts = 0.0, long = 0.026, r = 0.0110, high = 0.0016, soft = Vector3(1.0, 0.0, 0.20), heap = 26, deep = 3, hears = 0.0},
	cloudberry = {part = "Cloudberry", full = 42.0, ml = [2.9, 4.1], rate = [2.8, 14.0], pinch = 1, most = 40, wide = 0.030, melts = 0.0, r = 0.0115, high = 0.0100, soft = Vector3(0.0, 0.0, 0.22), heap = 20, deep = 5, hears = 0.5},      # from the far north, see rare/
	mozzarella = {part = "Mozzarella", full = 32.0, ml = [1.2, 2.3], rate = [2.5, 12.0], pinch = 1, most = 48, wide = 0.024, melts = 1.0, r = 0.0165, high = 0.0080, soft = Vector3(0.0, 1.0, 0.0), heap = 17, deep = 4, hears = 0.8},
}
const PICTURE := Vector2(256, 128)
const PAINT := "res://pizza/toppings.png"

static var _shapes := {}
static var _heaps := {}                  # [kind, size] -> ArrayMesh


static func names() -> Array:
	return KINDS.keys()


## a millilitre of anything here weighs about so much, grams
const HEAVY := 0.95


## its line in the larder
static func eaten_as(kind: String) -> String:
	return kind


static func shape(kind: String) -> ArrayMesh:
	if not _shapes.has(kind):
		_shapes[kind] = Shreds.few() if KINDS[kind].part == "" else Paint.mesh("res://pizza/toppings.glb", KINDS[kind].part)
	return _shapes[kind]


## one piece is so large, compared with its shape
static func size_of(kind: String, ml: float) -> float:
	var m: Array = KINDS[kind].ml
	return pow(ml / ((m[0] + m[1]) * 0.5), 0.333)


## what a hand holds of it, `step` of `steps` full
static func in_hand(kind: String, step: int, steps: int) -> ArrayMesh:
	var key := [kind, step]
	if not _heaps.has(key):
		var part := (step + 1.0) / steps
		var k: Dictionary = KINDS[kind]
		if k.part == "":
			_heaps[key] = Shreds.heap(0.040 * pow(part, 0.38), 0.030 * pow(part, 0.38), 5 + 4 * step, 4)
		else:                                                    # so many as really are in it, but the lowest are left out
			var ml: float = k.full * part
			var many := ceili(ml / ((k.ml[0] + k.ml[1]) * 0.5))
			var wide := clampf(sqrt(many) * float(k.r) * 0.9, 0.013, 0.038)
			many = mini(many, 34)
			_heaps[key] = Shreds.heap(wide, wide * 0.55, many, 3 + step, shape(kind), shade(kind))
	return _heaps[key]


static func shade(kind: String) -> Vector2:
	return Vector2(int(KINDS[kind].deep) * 8.0 + 4.0, 104.0) / PICTURE


## the paint for loose pieces in a hand or a bowl
static func paint(kind: String) -> Material:
	return Paint.mat("res://pizza/strewn.png") if KINDS[kind].part == "" else Paint.mat(PAINT)
