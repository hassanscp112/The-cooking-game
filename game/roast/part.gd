extends RefCounted
## Roasting on a cord beside the camp fire, see core/plugs.gd and roast/README.md. What hangs there comes from the animals.

const FILE := "res://roast/roast.glb"

var title := "Roast"
var node := "res://roast/roast.gd"
var cards := {
	roast_hook = {model = "Hook", file = FILE, own = "res://roast/hook.gd", mass = 0.3, sound = "iron", hangs = true, fixed = true,
		solid = [{bar = Vector3(0, -0.01, 0), to = Vector3(0, -0.11, 0), r = 0.030}], grips = [{ball = Vector3(0, -0.06, 0), r = 0.03}]},
	roast_pan = {model = "Pan", file = FILE, mass = 1.9, sound = "iron", pool = true, most = 420.0,
		solid = [{wall = [[0.045, 0.017], [0.150, 0.0225], [0.206, 0.028], [0.248, 0.066], [0.255, 0.068]], thick = 0.006, floor = 0.0165},
			{bar = Vector3(0, 0.050, 0.254), to = Vector3(0, 0.074, 0.364), r = 0.0095}, {bar = Vector3(0, 0.0720, 0.354), to = Vector3(0, 0.1040, 0.502), r = 0.0138}],
		grips = [{bar = Vector3(0, 0.1005, 0.484), to = Vector3(0, 0.0790, 0.388), r = 0.0138, back = Vector3(1, -0.2, 0), diag = 52.0}]},
}
