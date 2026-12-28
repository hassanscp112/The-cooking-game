extends RefCounted
## Fishing in the pond brings itself into the kitchen, see core/plugs.gd.

const TACKLE := "res://fishing/art/tackle.glb"
const BODY := "res://seafood/art/fish.glb"                     # the seafood part's fish: the same body goes into the pan later

const ROD := {model = "Rod", file = TACKLE, own = "res://fishing/rod.gd", mass = 0.6, sound = "wood", two = true, tips = true,      # held by both hands, and yet it may point up to get past something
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
	used_hood = _hood("Hood_Shut", 0.42, 0.05, "soft"), used_helmet = _helmet(),
	# carried by its bow, which lies before its bottom
	used_cauldron = {model = "Cauldron", file = TACKLE, own = "res://fishing/used_hood.gd", mass = 4.0, sound = "iron", solid = [{bar = Vector3(0, 0, -0.09), to = Vector3(0, 0, 0.01), r = 0.130}],
		grips = [{bar = Vector3(0.004, -0.045, -0.281), to = Vector3(0.004, 0.045, -0.281), r = 0.0105, back = Vector3(0, 0, -1), diag = 0.0}], carry = Vector3(80, 0, 0)},
	catch_small = _fish("Fish_Small", 0.12, 0.14), catch_middle = _fish("Fish_Middle", 0.9, 0.28), catch_big = _fish("Fish_Big", 2.6, 0.42), catch_old = _fish("Fish_Big", 9.0, 1.05), catch_grand = _fish("Fish_Large", 5.4, 0.62),
	catch_giant = _giant(), giant_front = _end(0), giant_tail = _end(1),
}


## Taller than a cook. Nobody lifts it: one takes it by one of its ends and drags it, two carry it, see fishing/giant.gd
static func _giant() -> Dictionary:
	return {model = "Mangar_whole", file = "res://animals/mangar.glb", paint = "res://animals/mangar_whole.png", own = "res://fishing/giant.gd", mass = 34.0, sound = "soft", long = 1.28, two = true, fixed = true,
		solid = [{bar = Vector3(0, 0.055, -0.70), to = Vector3(0, 0.050, 0.04), r = 0.093}, {bar = Vector3(0, -0.055, -0.70), to = Vector3(0, -0.050, 0.04), r = 0.093},
			{bar = Vector3(0, 0, 0.08), to = Vector3(0, 0, 0.34), r = 0.055}, {box = Vector3(0, 0, 0.58), half = Vector3(0.012, 0.13, 0.12)}],
		grips = [{bar = Vector3(0, 0, 0.40), to = Vector3(0, 0, 0.50), r = 0.03}]}


## what one has in the hands of it: the bow of the kettle it wears, or its tail. A fish lies on its side, so its back and its belly are to the right and to the left
static func _end(which: int) -> Dictionary:
	var g := [{bar = Vector3(0.012, 0.110, 0.022), to = Vector3(0.008, 0.045, -0.012), r = 0.0125}, {bar = Vector3(-0.004, -0.110, 0.022), to = Vector3(0.0, -0.045, -0.012), r = 0.0125}] if which == 0 \
		else [{bar = Vector3(0, 0.030, 0.070), to = Vector3(0, 0.030, 0.005), r = 0.027}, {bar = Vector3(0, -0.030, -0.005), to = Vector3(0, -0.030, -0.070), r = 0.027}]
	return {model = "Mangar_tail", file = "res://animals/mangar.glb", own = "res://fishing/giant_end.gd", mass = 6.0, sound = "soft", two = true, solid = [{ball = Vector3.ZERO, r = 0.05}], grips = g}


static func _hood(model: String, small: float, kg: float, sound: String) -> Dictionary:
	return {model = model, file = TACKLE, own = "res://fishing/used_hood.gd", small = small, mass = kg, sound = sound,
		solid = [{bar = Vector3(0, 0, -0.14) * small, to = Vector3(0, 0, 0.05) * small, r = (0.075 if model == "Hood_Shut" else 0.125) * small}],
		grips = [{bar = Vector3(0, 0, -0.10) * small, to = Vector3(0, 0, 0.02) * small, r = 0.032, back = Vector3(0, 1, 0), diag = 40.0, any = true}]}


## as wide as a bucket: one carries it by its rim, on the side where one stands, and its top hangs down
static func _helmet() -> Dictionary:
	var out := _hood("Helmet", 1.0, 2.0, "iron")
	out.grips = []
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
		var at := way * Vector3(0.148, 0.216, 0) + Vector3(0, 0, 0.138)
		var along := way.cross(Vector3.BACK) * 0.045
		out.grips.append({bar = at - along, to = at + along, r = 0.012, back = Vector3.BACK, diag = 0.0})
	out.carry = Vector3(-80, 0, 0)
	return out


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
	if long > 0.5:                                           # lower before you, or your wrists get twisted as you start to run
		out.spot = Vector3(0.0, -0.36, -0.60)
	if long > 1.0:                                           # the old one: the same body, two and a half times as long and not quite so high
		out.stretch = Vector3(2.1, 2.1, 2.5)
	return out
