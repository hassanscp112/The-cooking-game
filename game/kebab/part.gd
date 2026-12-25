extends RefCounted
## Kebab the Iraqi way, on a manqal. See core/plugs.gd

var title := "Manqal"
var node := "res://kebab/manqal.gd"

const FILE := "res://kebab/kebab.glb"
const PAINT := "res://kebab/kebab.png"

var cards := {
	skewer = {own = "res://kebab/skewer.gd", model = "Skewer", file = FILE, paint = PAINT, mass = 0.12, sound = "iron", tint = Color.WHITE,
		solid = [{box = Vector3(0, 0, -0.171), half = Vector3(0.0125, 0.002, 0.291)}],
		grips = [{bar = Vector3(0, 0, 0.092), to = Vector3(0, 0, 0.036), r = 0.0065, back = Vector3(0.35, 1, 0), diag = 30.0, any = true}], carry = Vector3(20, 0, 0)},
	fan = {peg = 0.30, model = "Fan", file = FILE, own = "res://kebab/plain.gd", paint = PAINT, mass = 0.09, sound = "wood", tint = Color.WHITE,
		solid = [{box = Vector3(0.11, 0, -0.195), half = Vector3(0.115, 0.007, 0.105)}, {bar = Vector3(0, 0, -0.09), to = Vector3(0, 0, 0.074), r = 0.009}],
		grips = [{bar = Vector3(0, 0, 0.052), to = Vector3(0, 0, -0.022), r = 0.009, back = Vector3(0, 1, 0), diag = 14.0, any = true}], carry = Vector3(28, 0, 0)},
	charcoal = {model = "Coal_Basket", file = FILE, own = "res://kebab/plain.gd", paint = PAINT, mass = 1.1, sound = "wood", tint = Color.WHITE, heap = true,
		solid = [{can = 0.0, to_y = 0.124, r = 0.103}], grips = [{rim = 0.103, y = 0.118}]},
	brand = {model = "Brand", file = FILE, own = "res://kebab/brand.gd", paint = PAINT, mass = 0.25, sound = "wood", tint = Color.WHITE,
		solid = [{bar = Vector3(0, 0, -0.25), to = Vector3(0, 0, 0.20), r = 0.013}], grips = [{bar = Vector3(0, 0, 0.17), to = Vector3(0, 0, 0.06), r = 0.013, back = Vector3(0, 1, 0), diag = 30.0, any = true}], carry = Vector3(38, 0, 0)},
	water_bowl = {model = "Water_Bowl", file = FILE, own = "res://kebab/plain.gd", paint = PAINT, mass = 0.5, sound = "wood", tint = Color.WHITE,
		solid = [{wall = [[0.040, 0.010], [0.064, 0.025], [0.077, 0.052]], thick = 0.009, floor = 0.010}], grips = [{rim = 0.082, y = 0.040}]},
	basin = {own = "res://kebab/basin.gd", model = "Basin", file = FILE, paint = PAINT, mass = 1.6, sound = "wood", tint = Color.WHITE, two = true,
		solid = [{wall = [[0.080, 0.016], [0.125, 0.040], [0.146, 0.080]], thick = 0.012, floor = 0.014}], grips = [{rim = 0.156, y = 0.055}]},
}
