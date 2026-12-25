extends RefCounted
## Fishing in the pond brings itself into the kitchen, see core/plugs.gd.

const TACKLE := "res://fishing/art/tackle.glb"
const BODY := "res://seafood/art/fish.glb"                     # the seafood part's fish: the same body goes into the pan later

const ROD := {model = "Rod", file = TACKLE, own = "res://fishing/rod.gd", mass = 0.6, sound = "wood", two = true,
	solid = [{bar = Vector3(0, 0, 0.40), to = Vector3(0, 0, -1.0), r = 0.014}, {bar = Vector3(0, 0, -1.0), to = Vector3(0, 0, -2.0), r = 0.008}],
	grips = [{bar = Vector3(0, 0, 0.03), to = Vector3(0, 0, -0.03), r = 0.0165, back = Vector3(1.0, 0.35, 0), diag = 30.0},
		{bar = Vector3(0, 0, 0.35), to = Vector3(0, 0, 0.29), r = 0.0175, back = Vector3(1.0, 0.2, 0), diag = 24.0}]}

var title := "Fishing"
var node := "res://fishing/fishing.gd"
var sounds := "res://fishing/sound/"
var cards := {
	rod = ROD,
	hazel_stick = {model = "Stick", file = TACKLE, own = "res://fishing/hazel_stick.gd", mass = 0.6, sound = "wood", solid = ROD.solid, grips = [ROD.grips[0]], carry = Vector3(62, 0, 0), points = 0.12},
	# its wall comes second: so nobody takes it for a bowl for soup or rice
	bait_bowl = {model = "Bait_Bowl", file = TACKLE, own = "res://fishing/bait_bowl.gd", mass = 0.4, sound = "wood", solid = [{box = Vector3(0, 0.007, 0), half = Vector3(0.036, 0.006, 0.036)}, {wall = [[0.046, 0.013], [0.074, 0.033], [0.086, 0.054]], thick = 0.006, floor = 0.012}], grips = [{rim = 0.090, y = 0.040}]},
	used_hood = _hood("Hood_Shut", 0.42, 0.05, "soft"), used_helmet = _hood("Helmet", 1.0, 2.0, "iron"),
	catch_small = _fish("Fish_Small", 0.12, 0.14), catch_middle = _fish("Fish_Middle", 0.9, 0.28), catch_big = _fish("Fish_Big", 2.6, 0.42), catch_old = _fish("Fish_Big", 9.0, 1.05),
}


static func _hood(model: String, small: float, kg: float, sound: String) -> Dictionary:
	return {model = model, file = TACKLE, own = "res://fishing/used_hood.gd", small = small, mass = kg, sound = sound,
		solid = [{bar = Vector3(0, 0, -0.14) * small, to = Vector3(0, 0, 0.05) * small, r = (0.075 if model == "Hood_Shut" else 0.125) * small}],
		grips = [{bar = Vector3(0, 0, -0.10) * small, to = Vector3(0, 0, 0.02) * small, r = 0.032, back = Vector3(0, 1, 0), diag = 40.0, any = true}]}


static func _fish(model: String, kg: float, long: float) -> Dictionary:
	var h := long * 0.5
	var r := long * 0.115
	var out := {model = model, file = BODY, paint = BODY.replace("fish.glb", model.to_lower() + ".png"), own = "res://fishing/catch.gd", mass = kg, sound = "soft", long = long, goes_in = true, spot = Vector3(0.0, -0.28, -0.60),
		solid = [{bar = Vector3(0, 0, -h * 1.3), to = Vector3(0, 0, h * 0.45), r = r}, {bar = Vector3(0, 0, h * 0.45), to = Vector3(0, 0, h * 0.92), r = r * 0.45}],
		grips = [{bar = Vector3(0, 0, h * 0.86), to = Vector3(0, 0, h * 0.52), r = r * 0.55, back = Vector3(1, 0, 0), diag = 20.0, any = true}], carry = Vector3(-68, 0, 0)}
	if long < 0.2:                                           # a little one lies in the palm
		out.grips = [{bar = Vector3(0, 0, h * 0.4), to = Vector3(0, 0, -h * 0.4), r = r, back = Vector3(0, 1, 0), diag = 74.0, any = true}]
		out.palm = 14.0
		out.carry = Vector3(-20, 0, 0)
	elif long > 0.35:                                        # a big one takes both arms
		out.grips = [{bar = Vector3(0, 0, h * 0.62), to = Vector3(0, 0, h * 0.40), r = r * 0.7, back = Vector3(0, 0.3, 1), diag = 70.0}, {bar = Vector3(0, 0, -h * 0.50), to = Vector3(0, 0, -h * 0.75), r = r, back = Vector3(0, 0.3, 1), diag = 70.0}]
		out.two = true
		out.carry = Vector3.ZERO
	if long > 1.0:                                           # the old one: the same body, two and a half times as long and not quite so high
		out.stretch = Vector3(2.1, 2.1, 2.5)
		out.spot = Vector3(0.0, -0.36, -0.60)
	return out
