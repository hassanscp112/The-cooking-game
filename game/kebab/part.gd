extends RefCounted
## Kebab the Iraqi way, on a manqal. See core/plugs.gd

var title := "Manqal"
var node := "res://kebab/manqal.gd"

const FILE := "res://kebab/kebab.glb"
const PAINT := "res://kebab/kebab.png"

var cards := {
	skewer = {of = "res://kebab/skewer.gd", model = "Skewer", file = FILE, paint = PAINT, mass = 0.12, sound = "iron", tint = Color.WHITE,
		solid = [{box = Vector3(0, 0, -0.225), half = Vector3(0.0065, 0.002, 0.230)}, {bar = Vector3(0, 0, 0.012), to = Vector3(0, 0, 0.106), r = 0.0115}],
		grips = [{bar = Vector3(0, 0, 0.092), to = Vector3(0, 0, 0.030), r = 0.0115, back = Vector3(1, 0.4, 0), diag = 34.0, any = true}], carry = Vector3(20, 0, 0)},
	basin = {of = "res://kebab/basin.gd", model = "Basin", file = FILE, paint = PAINT, mass = 1.6, sound = "wood", tint = Color.WHITE, two = true,
		solid = [{wall = [[0.080, 0.016], [0.125, 0.040], [0.146, 0.080]], thick = 0.012, floor = 0.014}], grips = [{rim = 0.156, y = 0.055}]},
}
