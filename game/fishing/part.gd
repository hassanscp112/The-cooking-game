extends RefCounted
## Fishing in the pond brings itself into the kitchen, see core/plugs.gd.

const TACKLE := "res://fishing/art/tackle.glb"
const BODY := "res://seafood/art/fish.glb"                     # the seafood part's fish: the same body goes into the pan later

var title := "Fishing"
var node := "res://fishing/fishing.gd"
var cards := {
	rod = {model = "Rod", file = TACKLE, own = "res://fishing/rod.gd", mass = 0.6, sound = "wood", two = true,
		solid = [{bar = Vector3(0, 0, 0.40), to = Vector3(0, 0, -1.0), r = 0.014}, {bar = Vector3(0, 0, -1.0), to = Vector3(0, 0, -2.0), r = 0.008}],
		grips = [{bar = Vector3(0, 0, 0.03), to = Vector3(0, 0, -0.03), r = 0.0165, back = Vector3(1.0, 0.35, 0), diag = 30.0},
			{bar = Vector3(0, 0, 0.35), to = Vector3(0, 0, 0.29), r = 0.0175, back = Vector3(1.0, 0.2, 0), diag = 24.0}]},
	catch_small = _fish("Fish_Small", 0.12, 0.14), catch_middle = _fish("Fish_Middle", 0.9, 0.28), catch_big = _fish("Fish_Big", 2.6, 0.42),
}


static func _fish(model: String, kg: float, long: float) -> Dictionary:
	var h := long * 0.5
	var r := long * 0.115
	var out := {model = model, file = BODY, paint = BODY.replace("fish.glb", model.to_lower() + ".png"), own = "res://fishing/catch.gd", mass = kg, sound = "soft", long = long, goes_in = true, high = 0.10,
		solid = [{bar = Vector3(0, 0, -h * 1.3), to = Vector3(0, 0, h * 0.45), r = r}, {bar = Vector3(0, 0, h * 0.45), to = Vector3(0, 0, h * 0.92), r = r * 0.45}],
		grips = [{bar = Vector3(0, 0, h * 0.86), to = Vector3(0, 0, h * 0.52), r = r * 0.55, back = Vector3(1, 0, 0), diag = 20.0, any = true}], carry = Vector3(-68, 0, 0)}
	if long < 0.2:                                           # a little one lies in the palm
		out.grips = [{bar = Vector3(0, 0, h * 0.4), to = Vector3(0, 0, -h * 0.4), r = r, back = Vector3(0, 1, 0), diag = 74.0, any = true}]
		out.palm = 14.0
	elif long > 0.35:                                        # a big one takes both arms
		out.grips = [{bar = Vector3(0, 0, h * 0.62), to = Vector3(0, 0, h * 0.40), r = r * 0.7, back = Vector3(0, 0.3, 1), diag = 70.0}, {bar = Vector3(0, 0, -h * 0.50), to = Vector3(0, 0, -h * 0.75), r = r, back = Vector3(0, 0.3, 1), diag = 70.0}]
		out.two = true
		out.carry = Vector3.ZERO
	return out
