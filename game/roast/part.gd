extends RefCounted
## Roasting on a cord beside the camp fire, see core/plugs.gd and roast/README.md. What hangs there comes from the animals.

const FILE := "res://roast/roast.glb"

var title := "Roast"
var node := "res://roast/roast.gd"
var cards := {
	roast_hook = {model = "Hook", file = FILE, own = "res://roast/hook.gd", mass = 0.3, sound = "iron", hangs = true, fixed = true,
		solid = [{bar = Vector3(0, -0.01, 0), to = Vector3(0, -0.11, 0), r = 0.030}], grips = [{ball = Vector3(0, -0.06, 0), r = 0.03}]},
	roast_pan = {model = "Pan", file = FILE, mass = 1.5, sound = "iron", pool = true, most = 240.0,
		solid = [{wall = [[0.100, 0.022], [0.145, 0.026], [0.178, 0.058], [0.184, 0.060]], thick = 0.006, floor = 0.022},
			{bar = Vector3(0, 0.046, 0.180), to = Vector3(0, 0.070, 0.290), r = 0.0095}, {bar = Vector3(0, 0.0680, 0.280), to = Vector3(0, 0.1000, 0.428), r = 0.0138}],
		grips = [{bar = Vector3(0, 0.0965, 0.410), to = Vector3(0, 0.0750, 0.314), r = 0.0138, back = Vector3(1, -0.2, 0), diag = 52.0}]},
}
