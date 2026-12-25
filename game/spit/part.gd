extends RefCounted
## The turning spit over a long bed of embers. See core/plugs.gd

var title := "Spit"
var node := "res://spit/spit.gd"

var cards := {
	spit_wheel = {model = "Block", file = "res://spit/spit.glb", own = "res://spit/wheel.gd", mass = 6.0, sound = "wood", tint = Color.WHITE,
		solid = [{box = Vector3.ZERO, half = Vector3(0.250, 0.100, 0.045)}, {box = Vector3.ZERO, half = Vector3(0.180, 0.180, 0.045)}, {box = Vector3.ZERO, half = Vector3(0.100, 0.250, 0.045)},
			{bar = Vector3(0, 0, -0.170), to = Vector3(0, 0, -0.045), r = 0.019}],
		grips = [{bar = Vector3(0, 0, -0.170), to = Vector3(0, 0, -0.100), r = 0.019, back = Vector3(0, 1, 0), diag = 20.0, any = true}]},
}
