extends RefCounted
## Kebab the Iraqi way, on a manqal. See core/plugs.gd

var title := "Manqal"
var node := "res://kebab/manqal.gd"
var sounds := "res://kebab/sound/"

const FILE := "res://kebab/kebab.glb"
const PAINT := "res://kebab/kebab.png"
const MEAT := "res://kebab/food.glb"
const PLACES := preload("res://core/places.gd")
const SHELF := 0.94        # as Butcher.SHELF. This file must not name a script that knows the foods: they are being collected while it loads

var cards := {
	skewer = {own = "res://kebab/skewer.gd", model = "Skewer", file = FILE, paint = PAINT, mass = 0.12, sound = "iron", tint = Color.WHITE,
		solid = [{box = Vector3(0, 0, -0.171), half = Vector3(0.0125, 0.002, 0.291)}],
		grips = [{bar = Vector3(0, 0, 0.092), to = Vector3(0, 0, 0.036), r = 0.0065, back = Vector3(0.35, 1, 0), diag = 30.0, any = true}], carry = Vector3(20, 0, 0)},
	fan = {peg = 0.30, model = "Fan", file = FILE, own = "res://kebab/plain.gd", paint = PAINT, mass = 0.09, sound = "wood", tint = Color.WHITE,
		solid = [{box = Vector3(0.11, 0, -0.195), half = Vector3(0.115, 0.007, 0.105)}, {bar = Vector3(0, 0, -0.09), to = Vector3(0, 0, 0.074), r = 0.009}],
		grips = [{bar = Vector3(0, 0, 0.052), to = Vector3(0, 0, -0.022), r = 0.009, back = Vector3(0, 1, 0), diag = 14.0, any = true}], carry = Vector3(28, 0, 0)},
	charcoal = {model = "Coal_Basket", file = FILE, own = "res://kebab/plain.gd", paint = PAINT, mass = 1.1, sound = "wood", tint = Color.WHITE, heap = true, stocked = {charcoal = 45.0},      # three full beds. Only a journey counts it, see stock/stock.gd
		solid = [{can = 0.0, to_y = 0.124, r = 0.103}], grips = [{rim = 0.103, y = 0.118}]},
	brand = {turns = true, model = "Brand", file = FILE, own = "res://kebab/brand.gd", paint = PAINT, mass = 0.25, sound = "wood", tint = Color.WHITE,
		solid = [{bar = Vector3(0, 0, -0.25), to = Vector3(0, 0, 0.20), r = 0.013}], grips = [{bar = Vector3(0, 0, 0.17), to = Vector3(0, 0, 0.06), r = 0.013, back = Vector3(0, 1, 0), diag = 30.0, any = true}], carry = Vector3(38, 0, 0)},
	water_bowl = {model = "Water_Bowl", file = FILE, own = "res://kebab/plain.gd", paint = PAINT, mass = 0.5, sound = "wood", tint = Color.WHITE,
		solid = [{wall = [[0.040, 0.010], [0.064, 0.025], [0.077, 0.052]], thick = 0.009, floor = 0.010}], grips = [{rim = 0.082, y = 0.040}]},
	sumac_bowl = {model = "Sumac_Bowl", file = FILE, own = "res://kebab/plain.gd", paint = PAINT, mass = 0.3, sound = "copper", tint = Color.WHITE,
		solid = [{can = 0.0, to_y = 0.040, r = 0.047}], grips = [{rim = 0.049, y = 0.028}], dry = "sumac", grain = "powder", pinch = 1.5, dust = Color(0.47, 0.12, 0.11)},
	mince = {own = "res://kebab/mince.gd", mass = 0.5, sound = "soft", two = true, goes_in = true, solid = [{can = 0.0, to_y = 0.03, r = 0.06}], grips = [{rim = 0.06, y = 0.01}]},
	kebab = {own = "res://kebab/kebab.gd", mass = 0.25, sound = "soft", goes_in = true, solid = [{box = Vector3.ZERO, half = Vector3(0.02, 0.01, 0.1)}], grips = [{ball = Vector3.ZERO, r = 0.02}]},
	lamb = {model = "Lamb", file = MEAT, food = true, goes_in = true, palm = 14.0, mass = 0.75, sound = "soft", solid = [{egg = Vector3(0, 0.032, 0), half = Vector3(0.053, 0.031, 0.074)}], grips = [{ball = Vector3(0, 0.032, 0), r = 0.040}]},
	tail_fat = {model = "Tail_Fat", file = MEAT, food = true, goes_in = true, palm = 14.0, mass = 0.26, sound = "soft", solid = [{egg = Vector3(0, 0.018, 0), half = Vector3(0.038, 0.0175, 0.050)}], grips = [{ball = Vector3(0, 0.018, 0), r = 0.030}]},
	basin = {own = "res://kebab/basin.gd", model = "Basin", file = FILE, paint = PAINT, mass = 1.6, sound = "wood", tint = Color.WHITE, two = true,
		solid = [{wall = [[0.080, 0.016], [0.125, 0.040], [0.146, 0.080]], thick = 0.012, floor = 0.014}], grips = [{rim = 0.156, y = 0.055}]},
}

## how they take the knife, see cutting/foods.gd
var foods := {
	lamb = {paint = "res://kebab/lamb.png", axis = 2, hard = 0.004, skins = 0, snap = 1.0, glide = 0.14, saw = true, opens = 0.16, falls = 0.45, out = Color(0.62, 0.38, 0.26), juice = 0.70, density = 1050.0, spray = 0.0, sound = "meat", browns = 1.0, fibres = 1.0, dark = Color(0.23, 0.145, 0.100), light = Color(0.49, 0.37, 0.27)},
	tail_fat = {paint = "res://kebab/tail_fat.png", axis = 2, hard = 0.002, skins = 0, snap = 1.0, glide = 0.45, saw = false, opens = 0.10, falls = 0.55, out = Color(0.86, 0.72, 0.42), juice = 0.45, density = 940.0, spray = 0.0, sound = "soft", browns = 0.8, dark = Color(0.40, 0.21, 0.08), light = Color(0.83, 0.62, 0.32)},
}
## made by tools/art/kebab_food.py
var shapes := {
	lamb = {from = -0.0755, to = 0.0755, volume = 7.076e-04, spine = [Vector3(0.0043, 0.0298, 0.0242), Vector3(0.0062, 0.0298, 0.0325), Vector3(0.0073, 0.0298, 0.0362), Vector3(0.0077, 0.0298, 0.0386), Vector3(0.0072, 0.0298, 0.0404), Vector3(0.0059, 0.0298, 0.0410), Vector3(0.0040, 0.0298, 0.0411), Vector3(0.0016, 0.0298, 0.0405), Vector3(-0.0010, 0.0298, 0.0399), Vector3(-0.0034, 0.0298, 0.0392), Vector3(-0.0055, 0.0298, 0.0394), Vector3(-0.0069, 0.0298, 0.0398), Vector3(-0.0076, 0.0298, 0.0387), Vector3(-0.0075, 0.0298, 0.0361), Vector3(-0.0065, 0.0298, 0.0314), Vector3(-0.0048, 0.0298, 0.0226)], wide = Vector2(1.22, 0.90)},
	tail_fat = {from = -0.0627, to = 0.0627, volume = 3.647e-04, spine = [Vector3(0.0047, 0.0185, 0.0253), Vector3(0.0039, 0.0185, 0.0294), Vector3(0.0029, 0.0185, 0.0303), Vector3(0.0017, 0.0185, 0.0309), Vector3(0.0004, 0.0185, 0.0314), Vector3(-0.0010, 0.0185, 0.0315), Vector3(-0.0023, 0.0185, 0.0312), Vector3(-0.0034, 0.0185, 0.0309), Vector3(-0.0043, 0.0185, 0.0304), Vector3(-0.0049, 0.0185, 0.0299), Vector3(-0.0051, 0.0185, 0.0300), Vector3(-0.0050, 0.0185, 0.0302), Vector3(-0.0045, 0.0185, 0.0302), Vector3(-0.0037, 0.0185, 0.0295), Vector3(-0.0027, 0.0185, 0.0282), Vector3(-0.0014, 0.0185, 0.0247)], wide = Vector2(1.52, 0.74)},
}
## on the shelf behind the butcher's block. The butcher in the village sells both by themselves: without a block they stand at the shelf wagon
var crates := {
	lamb = {at = _shelf(-0.168, 3.0), floor = SHELF, needs = "Manqal", without = {by = "end_right", at = Vector3(1.31, 0.24, 0), under = 5}, places = [[0.002, 0.094, 0.002, 0, 80, 0]], heap = {many = [[2, 1, 0.024, 0.140, 0.0]], turn = 7.0, tip = 3.0}},
	tail_fat = {at = _shelf(0.168, -4.0), floor = SHELF, needs = "Manqal", without = {by = "end_right", at = Vector3(1.31, 0.55, 0), under = 3}, places = [[-0.070, 0.080, 0.002, 0, 12, 4], [0.066, 0.079, 0.006, 0, -9, -3]], heap = {many = [[3, 2, 0.016, 0.092, 0.104], [2, 2, 0.046, 0.128, 0.104]], turn = 9.0, tip = 4.0}},
}


static func _shelf(x: float, turn: float) -> Vector3:
	var block: Array = PLACES.TABLES.block                     # where, turned by how much
	var way := Basis(Vector3.UP, block[1]) * Vector3(-x, 0, 0.485)      # you stand at its -z
	return Vector3(block[0].x + way.x, block[0].y + way.z, rad_to_deg(block[1]) + 180.0 + turn)
