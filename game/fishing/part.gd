extends RefCounted
## Fishing in the pond brings itself into the kitchen, see core/plugs.gd.

const TACKLE := "res://fishing/art/tackle.glb"
const BODY := "res://fishing/art/dummy.glb"                   # until the seafood part's own fish is here

var title := "Fishing"
var node := "res://fishing/fishing.gd"
var cards := {
	rod = {model = "Rod", file = TACKLE, script = "res://fishing/rod.gd", mass = 0.6, sound = "wood", two = true,
		solid = [{bar = Vector3(0, 0, 0.40), to = Vector3(0, 0, -1.0), r = 0.014}, {bar = Vector3(0, 0, -1.0), to = Vector3(0, 0, -2.0), r = 0.008}],
		grips = [{bar = Vector3(0, 0, 0.03), to = Vector3(0, 0, -0.03), r = 0.0165, back = Vector3(1.0, 0.35, 0), diag = 30.0},
			{bar = Vector3(0, 0, 0.35), to = Vector3(0, 0, 0.29), r = 0.0175, back = Vector3(1.0, 0.2, 0), diag = 24.0}]},
	fish_small = _fish("Fish_Small", 0.12, 0.14), fish_middle = _fish("Fish_Middle", 0.9, 0.28), fish_big = _fish("Fish_Big", 2.6, 0.42),
}


static func _fish(model: String, kg: float, long: float) -> Dictionary:
	var h := long * 0.5
	var r := long * 0.115
	return {model = model, file = BODY, script = "res://fishing/catch.gd", mass = kg, sound = "soft", long = long, food = true, palm = 14.0 if long < 0.2 else 0.0,
		solid = [{bar = Vector3(0, 0, -h * 1.3), to = Vector3(0, 0, h * 0.45), r = r}, {bar = Vector3(0, 0, h * 0.45), to = Vector3(0, 0, h * 0.92), r = r * 0.45}],
		grips = [{bar = Vector3(0, 0, h * 0.30), to = Vector3(0, 0, h * 0.62), r = r * 0.62, back = Vector3(0, 1, 0), diag = 60.0, any = true}]}
