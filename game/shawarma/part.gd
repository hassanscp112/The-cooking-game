extends RefCounted
## Shawarma: a roll of marinated slices that lies over the coals, and one that stands before them as a tower. See core/plugs.gd

var title := "Shawarma"
var node := "res://shawarma/shawarma.gd"
var sounds := "res://shawarma/sound/"

const FILE := "res://shawarma/shawarma.glb"
const PAINT := "res://shawarma/shawarma.png"

var cards := {
	long_knife = {model = "Long_Knife", file = FILE, own = "res://kebab/plain.gd", peg = 0.12, paint = PAINT, mass = 0.35, sound = "iron", tint = Color.WHITE,      # its edge is down, -Y
		solid = [{box = Vector3(0, -0.005, -0.215), half = Vector3(0.003, 0.018, 0.160)}, {bar = Vector3(0, 0, -0.035), to = Vector3(0, 0, 0.110), r = 0.0135}],
		grips = [{bar = Vector3(0, 0, 0.080), to = Vector3(0, 0, 0.004), r = 0.0135, back = Vector3(1, 0.05, 0), diag = 48.0}], carry = Vector3(-9, 0, 0)},
	shavings = {model = "", own = "res://shawarma/shavings.gd", mass = 0.1, sound = "soft", tint = Color.WHITE, goes_in = true,
		solid = [{can = 0.0, to_y = 0.034, r = 0.056}], grips = [{ball = Vector3(0, 0.018, 0), r = 0.036}], palm = 14.0},
	slices = {model = "", own = "res://shawarma/slices.gd", mass = 1.6, sound = "soft", tint = Color.WHITE, two = true,
		solid = [{can = 0.0, to_y = 0.130, r = 0.130}], grips = [{rim = 0.136, y = 0.060}]},
}
