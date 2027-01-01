extends RefCounted
## The turning spit over a long bed of embers. See core/plugs.gd

var title := "Spit"
var node := "res://spit/spit.gd"

var cards := {
	spit_wheel = {model = "Block", file = "res://spit/spit.glb", own = "res://spit/wheel.gd", mass = 6.0, sound = "wood", tint = Color.WHITE,
		solid = [{box = Vector3.ZERO, half = Vector3(0.250, 0.100, 0.045)}, {box = Vector3.ZERO, half = Vector3(0.180, 0.180, 0.045)}, {box = Vector3.ZERO, half = Vector3(0.100, 0.250, 0.045)},
			{bar = Vector3(0, 0, -0.170), to = Vector3(0, 0, -0.045), r = 0.019}],
		grips = [{bar = Vector3(0, 0, -0.170), to = Vector3(0, 0, -0.100), r = 0.019, back = Vector3(0, 1, 0), diag = 20.0, any = true}]},
	fire_iron = {model = "Iron_Long", file = "res://spit/fire_iron.glb", own = "res://spit/fire_iron.gd", mass = 2.0, sound = "iron", tint = Color.WHITE, fixed = true,
		solid = [{bar = Vector3(0, 0, -0.235), to = Vector3(0, 0, 0.060), r = 0.042}, {bar = Vector3(0, 0, -0.36), to = Vector3(0, 0, -0.235), r = 0.016}],
		grips = [{bar = Vector3(0, 0, 0.045), to = Vector3(0, 0, -0.045), r = 0.0165, back = Vector3(1, 0.05, 0), diag = 18.0, any = true}]},
}
