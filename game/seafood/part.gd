extends RefCounted
## Fish and shrimp from the grill, see core/plugs.gd

const FILE := "res://seafood/art/fish.glb"
const OWN := "res://seafood/carp.gd"
const GEAR := "res://seafood/art/gear.glb"
const SHEET := "res://seafood/art/gear.png"
const TOOL := "res://seafood/sauce_tool.gd"

var title := "Seafood"
var node := "res://seafood/seafood.gd"

var cards := {
	carp = {model = "Fish_Big", file = FILE, own = OWN, mass = 2.3, sound = "soft", food = true,
		solid = [{box = Vector3(0, 0, -0.080), half = Vector3(0.038, 0.074, 0.125)}, {box = Vector3(0, 0, 0.085), half = Vector3(0.016, 0.036, 0.050)}, {box = Vector3(0, 0, 0.165), half = Vector3(0.004, 0.036, 0.036)}],
		grips = [{bar = Vector3(0, 0, 0.072), to = Vector3(0, 0, 0.118), r = 0.020, back = Vector3(1, 0, 0), diag = 20.0, any = true}], carry = Vector3(-38, 0, 0), lay = Vector3(0, 0, 90)},
	carp_open = {model = "Carp_Open", file = FILE, own = OWN, mass = 2.2, sound = "soft", food = true, two = true,
		solid = [{box = Vector3(0, 0.020, -0.075), half = Vector3(0.140, 0.019, 0.130)}, {box = Vector3(0, 0.012, 0.085), half = Vector3(0.060, 0.011, 0.040)}, {box = Vector3(0, 0.006, 0.160), half = Vector3(0.036, 0.005, 0.040)}],
		grips = [{edge = Vector2(0.150, 0.19), y = 0.030}]},
	shrimp = {model = "Shrimp", file = "res://seafood/art/shrimp.glb", own = "res://seafood/shrimp.gd", mass = 0.017, sound = "soft", food = true, goes_in = true,
		solid = [{box = Vector3(0, 0, -0.010), half = Vector3(0.0100, 0.0105, 0.030)}],
		grips = [{bar = Vector3(0, 0, -0.012), to = Vector3(0, 0, 0.012), r = 0.011, back = Vector3(1, 0, 0), diag = 20.0, any = true}], carry = Vector3(-10, 0, 0), lay = Vector3(0, 0, 90)},
	thin_skewer = {own = "res://seafood/thin_skewer.gd", model = "Thin_Skewer", file = GEAR, paint = SHEET, mass = 0.06, sound = "iron", tint = Color.WHITE, eaten = {how = "bite", from = Vector3(0, 0, -0.44), to = Vector3(0, 0, 0.09)},
		solid = [{box = Vector3(0, 0, -0.171), half = Vector3(0.0050, 0.002, 0.289)}],
		grips = [{bar = Vector3(0, 0, 0.088), to = Vector3(0, 0, 0.036), r = 0.0065, back = Vector3(0.35, 1, 0), diag = 30.0, any = true}], carry = Vector3(20, 0, 0)},
	# what is left of the smaller ones from the pond without their hoods, see fishing/catch.gd
	bunni = {model = "Fish_Middle", file = FILE, mass = 0.72, sound = "soft", food = true,
		solid = [{box = Vector3(0, 0, -0.055), half = Vector3(0.021, 0.033, 0.083)}, {box = Vector3(0, 0, 0.055), half = Vector3(0.008, 0.017, 0.030)}, {box = Vector3(0, 0, 0.110), half = Vector3(0.003, 0.020, 0.026)}],
		grips = [{bar = Vector3(0, 0, 0.030), to = Vector3(0, 0, 0.065), r = 0.014, back = Vector3(1, 0, 0), diag = 20.0, any = true}], carry = Vector3(-30, 0, 0), lay = Vector3(0, 0, 90)},
	shabbout = {model = "Fish_Large", file = FILE, mass = 4.0, sound = "soft", food = true,
		solid = [{box = Vector3(0, 0, -0.120), half = Vector3(0.045, 0.070, 0.185)}, {box = Vector3(0, 0, 0.120), half = Vector3(0.019, 0.040, 0.070)}, {box = Vector3(0, 0, 0.245), half = Vector3(0.005, 0.046, 0.060)}],
		grips = [{bar = Vector3(0, 0, 0.115), to = Vector3(0, 0, 0.170), r = 0.022, back = Vector3(1, 0, 0), diag = 20.0, any = true}], carry = Vector3(-52, 0, 0), lay = Vector3(0, 0, 90)},
	small_fish = {model = "Fish_Small", file = FILE, mass = 0.07, sound = "soft", food = true,
		solid = [{box = Vector3(0, 0, -0.028), half = Vector3(0.0092, 0.014, 0.040)}, {box = Vector3(0, 0, 0.040), half = Vector3(0.003, 0.009, 0.028)}],
		grips = [{bar = Vector3(0, 0, -0.012), to = Vector3(0, 0, 0.022), r = 0.012, back = Vector3(1, 0, 0), diag = 20.0, any = true}], carry = Vector3(-20, 0, 0), lay = Vector3(0, 0, 90)},
	tamarind_bowl = _bowl("tamarind", 190.0),
	amba_bowl = _bowl("amba", 190.0),
	onion_bowl = _strewn("Onion_Bowl", "onion_sumac", Color(0.80, 0.70, 0.68)),
	pickle_bowl = _strewn("Pickle_Bowl", "pickles", Color(0.70, 0.24, 0.34)),
	fish_tray = {model = "Tray", file = GEAR, paint = SHEET, mass = 1.9, sound = "wood", solid = [{box = Vector3(0, 0.0125, 0), half = Vector3(0.290, 0.0025, 0.210)}, {box = Vector3(0, 0.0035, 0), half = Vector3(0.270, 0.0035, 0.190)}],
		grips = [{edge = Vector2(0.318, 0.206), y = 0.026}], tray = Vector3(0.268, 0.015, 0.188), two = true, eaten = {how = "share"}},
	sauce_pot = {model = "Sauce_Pot", file = GEAR, paint = SHEET, mass = 1.1, sound = "clay", filled = [{masgouf_sauce = 760.0}, 62.0], refills = true, sauces = true, look = Vector3(0.36, 0.22, 0.14),
		holds = [[0.004, 0.011], [0.060, 0.013], [0.071, 0.018], [0.082, 0.036], [0.0815, 0.066], [0.0725, 0.086]],
		solid = [{wall = [[0.074, 0.012], [0.082, 0.036], [0.0815, 0.066], [0.0745, 0.094]], thick = 0.010, floor = 0.011}], grips = [{rim = 0.086, y = 0.080}]},
	# wets: from there on it gets wet, along itself. loads: millilitres it takes, coat: millimetres it leaves, wide: half of its stroke
	herb_brush = {model = "Brush", file = GEAR, paint = SHEET, own = TOOL, mass = 0.10, sound = "soft", wets = -0.026, loads = 34.0, coat = 0.42, wide = 0.026, tip = Vector3(0, -0.010, -0.128),
		lay = Vector3(0, 0, 0), rests = 0.027,
		solid = [{bar = Vector3(0, 0, -0.115), to = Vector3(0, 0, -0.040), r = 0.026}, {bar = Vector3(0, 0, -0.03), to = Vector3(0, 0, 0.115), r = 0.010}],
		grips = [{bar = Vector3(0, 0, 0.030), to = Vector3(0, 0, 0.095), r = 0.0105, back = Vector3(0.6, 0.8, 0), diag = -16.0}], carry = Vector3(28, 0, 0), points = 0.2},
	sauce_spoon = {model = "Sauce_Spoon", file = GEAR, paint = SHEET, own = TOOL, mass = 0.09, sound = "wood", wets = -0.052, scoops = true, loads = 80.0, coat = 1.8, wide = 0.030, tip = Vector3(0, -0.011, -0.095),
		rests = 0.012,
		solid = [{box = Vector3(0, -0.002, -0.095), half = Vector3(0.030, 0.008, 0.044)}, {bar = Vector3(0, 0.002, -0.045), to = Vector3(0, 0.017, 0.140), r = 0.0075}],
		grips = [{bar = Vector3(0, 0.010, 0.050), to = Vector3(0, 0.015, 0.115), r = 0.0085, back = Vector3(0.6, 0.8, 0), diag = -16.0}], carry = Vector3(24, 0, 0), points = 0.2},
}

## the sauces of Iraq. pulp: how full of pieces it is, for the look of it on a fish. How they taste stands in cooking/larder.gd
var drinks := {
	tamarind = {colour = Color(0.27, 0.115, 0.045), tint = 14.0, thick = 0.35, fat = 0.0, cloud = 0.95},
	amba = {colour = Color(0.86, 0.69, 0.15), tint = 9.0, thick = 0.75, fat = 0.1, cloud = 1.0, pulp = 0.15},
	masgouf_sauce = {colour = Color(0.80, 0.55, 0.23), tint = 7.0, thick = 0.80, fat = 0.3, cloud = 1.0, pulp = 1.0},
}

var foods := {
	carp = {axis = 2, hard = 0.006, skins = 1, snap = 1.0, glide = 0.42, saw = false, opens = 0.10, falls = 0.5, out = Color(0.80, 0.72, 0.52), juice = 0.60, density = 1010.0, spray = 0.0, sound = "meat",
		browns = 1.0, dark = Color(0.56, 0.42, 0.29), light = Color(0.93, 0.85, 0.71), leaf = 0.112, paint = "res://seafood/art/fish_big.png",
		back = {line = PackedVector3Array([Vector3(0, 0.0653, -0.2100), Vector3(0, 0.0762, -0.1668), Vector3(0, 0.0795, -0.1236), Vector3(0, 0.0758, -0.0804), Vector3(0, 0.0681, -0.0372), Vector3(0, 0.0548, 0.0060), Vector3(0, 0.0371, 0.0492), Vector3(0, 0.0243, 0.1140)]), deep = 0.045, opens = "carp_open"}},
	carp_open = {axis = 2, hard = 0.004, skins = 0, snap = 1.0, glide = 0.35, saw = true, opens = 0.12, falls = 0.3, out = Color(0.80, 0.72, 0.52), juice = 0.60, density = 1010.0, spray = 0.0, sound = "meat",
		browns = 1.0, dark = Color(0.56, 0.42, 0.29), light = Color(0.93, 0.85, 0.71), paint = "res://seafood/art/fish_big.png"},
	shrimp = {axis = 2, hard = 0.001, skins = 1, snap = 1.0, glide = 1.1, saw = false, opens = 0.05, falls = 0.8, out = Color(0.86, 0.60, 0.42), juice = 0.60, density = 1030.0, spray = 0.0, sound = "soft",
		browns = 1.0, dark = Color(0.70, 0.36, 0.20), light = Color(0.92, 0.80, 0.68), paint = "res://seafood/art/shrimp.png"},
	bunni = {axis = 2, hard = 0.004, skins = 1, snap = 1.0, glide = 0.60, saw = false, opens = 0.10, falls = 0.6, out = Color(0.80, 0.72, 0.52), juice = 0.60, density = 1010.0, spray = 0.0, sound = "meat",
		browns = 1.0, dark = Color(0.56, 0.42, 0.29), light = Color(0.93, 0.85, 0.71), leaf = 0.072, paint = "res://seafood/art/fish_middle.png"},
	shabbout = {axis = 2, hard = 0.008, skins = 1, snap = 1.0, glide = 0.34, saw = false, opens = 0.10, falls = 0.45, out = Color(0.80, 0.72, 0.52), juice = 0.60, density = 1010.0, spray = 0.0, sound = "meat",
		browns = 1.0, dark = Color(0.56, 0.42, 0.29), light = Color(0.93, 0.85, 0.71), leaf = 0.158, paint = "res://seafood/art/fish_large.png"},
	small_fish = {axis = 2, hard = 0.002, skins = 1, snap = 1.0, glide = 0.85, saw = false, opens = 0.10, falls = 0.6, out = Color(0.80, 0.72, 0.52), juice = 0.60, density = 1010.0, spray = 0.0, sound = "meat",
		browns = 1.0, dark = Color(0.56, 0.42, 0.29), light = Color(0.93, 0.85, 0.71), leaf = 0.035, paint = "res://seafood/art/fish_small.png"},
}

## the carp wait in a reed basket in the pool, before the stone where water is fetched: tail up, their front down in the cold water
var crates := {
	carp = {at = Places.on_ground("carp"), floor = 0.004, own = "res://seafood/basket.gd", places = [[0.010, 0.114, -0.072, 4.0, 84.0, 90.0], [-0.014, 0.128, 0.070, -3.0, -96.0, 90.0]]},
	shrimp = {at = Places.on_ground("shrimp"), floor = 0.004, own = "res://seafood/shrimp_basket.gd", places = [[-0.082, 0.078, -0.046, 0.0, 30.0, 90.0], [0.004, 0.080, -0.054, 0.0, 160.0, 90.0], [0.088, 0.078, -0.038, 0.0, 265.0, 90.0], [-0.078, 0.079, 0.046, 0.0, 75.0, 90.0], [0.006, 0.081, 0.032, 0.0, 200.0, 90.0], [0.086, 0.079, 0.050, 0.0, 320.0, 90.0]]},
}

## the middle of the closed fish and half its height, from front to tail: printed by tools/art/make_fish.py
var shapes := {
	carp = {from = -0.21, to = 0.114, wide = Vector2(0.50, 1.0), spine = [Vector3(0, -0.0037, 0.0690), Vector3(0, -0.0021, 0.0748), Vector3(0, -0.0019, 0.0781), Vector3(0, -0.0014, 0.0792), Vector3(0, -0.0004, 0.0799), Vector3(0, 0.0000, 0.0796), Vector3(0, -0.0014, 0.0772), Vector3(0, -0.0023, 0.0735), Vector3(0, -0.0012, 0.0693), Vector3(0, -0.0013, 0.0633), Vector3(0, -0.0017, 0.0565), Vector3(0, -0.0017, 0.0492), Vector3(0, -0.0038, 0.0409), Vector3(0, -0.0051, 0.0345), Vector3(0, -0.0048, 0.0305), Vector3(0, -0.0037, 0.0280)]},
	carp_open = {from = -0.21, to = 0.114, wide = Vector2(1.0, 1.0), spine = [Vector3(0, -0.0037, 0.0690), Vector3(0, -0.0021, 0.0748), Vector3(0, -0.0019, 0.0781), Vector3(0, -0.0014, 0.0792), Vector3(0, -0.0004, 0.0799), Vector3(0, 0.0000, 0.0796), Vector3(0, -0.0014, 0.0772), Vector3(0, -0.0023, 0.0735), Vector3(0, -0.0012, 0.0693), Vector3(0, -0.0013, 0.0633), Vector3(0, -0.0017, 0.0565), Vector3(0, -0.0017, 0.0492), Vector3(0, -0.0038, 0.0409), Vector3(0, -0.0051, 0.0345), Vector3(0, -0.0048, 0.0305), Vector3(0, -0.0037, 0.0280)]},
	shrimp = {from = -0.043, to = 0.065, spine = [Vector3(0, 0.0006, 0.0103), Vector3(0, 0.0003, 0.0135), Vector3(0, 0.0002, 0.0122), Vector3(0, 0.0006, 0.0117), Vector3(0, 0.0010, 0.0113), Vector3(0, 0.0010, 0.0096), Vector3(0, 0.0007, 0.0090), Vector3(0, 0.0012, 0.0081), Vector3(0, 0.0018, 0.0073), Vector3(0, 0.0010, 0.0064), Vector3(0, 0.0007, 0.0044), Vector3(0, -0.0001, 0.0020), Vector3(0, 0.0002, 0.0020), Vector3(0, 0.0000, 0.0020), Vector3(0, -0.0003, 0.0020), Vector3(0, 0.0000, 0.0020)]},
	bunni = {from = -0.14, to = 0.074, wide = Vector2(0.62, 1.0), spine = [Vector3(0, -0.0019, 0.0310), Vector3(0, -0.0010, 0.0334), Vector3(0, -0.0006, 0.0349), Vector3(0, -0.0006, 0.0352), Vector3(0, -0.0003, 0.0354), Vector3(0, 0.0003, 0.0355), Vector3(0, 0.0006, 0.0351), Vector3(0, -0.0001, 0.0335), Vector3(0, -0.0001, 0.0315), Vector3(0, 0.0004, 0.0293), Vector3(0, 0.0005, 0.0266), Vector3(0, 0.0008, 0.0237), Vector3(0, 0.0010, 0.0207), Vector3(0, 0.0002, 0.0176), Vector3(0, -0.0002, 0.0157), Vector3(0, -0.0004, 0.0145)]},
	shabbout = {from = -0.31, to = 0.172, wide = Vector2(0.66, 1.0), spine = [Vector3(0, -0.0052, 0.0620), Vector3(0, -0.0028, 0.0689), Vector3(0, -0.0020, 0.0731), Vector3(0, -0.0011, 0.0752), Vector3(0, -0.0002, 0.0766), Vector3(0, -0.0001, 0.0769), Vector3(0, -0.0021, 0.0751), Vector3(0, -0.0037, 0.0716), Vector3(0, -0.0033, 0.0677), Vector3(0, -0.0036, 0.0625), Vector3(0, -0.0044, 0.0562), Vector3(0, -0.0046, 0.0496), Vector3(0, -0.0064, 0.0417), Vector3(0, -0.0080, 0.0349), Vector3(0, -0.0067, 0.0311), Vector3(0, -0.0042, 0.0290)]},
	small_fish = {from = -0.07, to = 0.036, wide = Vector2(0.63, 1.0), spine = [Vector3(0, 0.0003, 0.0135), Vector3(0, 0.0002, 0.0143), Vector3(0, 0.0001, 0.0149), Vector3(0, -0.0001, 0.0150), Vector3(0, -0.0001, 0.0150), Vector3(0, 0.0001, 0.0150), Vector3(0, 0.0006, 0.0150), Vector3(0, 0.0007, 0.0147), Vector3(0, 0.0006, 0.0139), Vector3(0, 0.0008, 0.0130), Vector3(0, 0.0010, 0.0118), Vector3(0, 0.0008, 0.0103), Vector3(0, 0.0010, 0.0090), Vector3(0, 0.0011, 0.0080), Vector3(0, 0.0009, 0.0070), Vector3(0, 0.0006, 0.0063)]},
}


## full of something that is strewn over the fish by hand, see strew/strew.gd and garnish.gd
static func _strewn(model: String, what: String, hue: Color) -> Dictionary:
	return {model = model, file = GEAR, paint = SHEET, mass = 0.45, sound = "clay", solid = [{can = 0.0, to_y = 0.050, r = 0.060}], grips = [{rim = 0.058, y = 0.030}], dry = what, grain = "sliver", pinch = 13.0, dust = hue}


static func _bowl(what: String, ml: float) -> Dictionary:
	return {model = "Bowl", file = GEAR, paint = SHEET, mass = 0.45, sound = "clay", filled = [{what: ml}, 18.0], refills = true, look = Vector3(0.36, 0.22, 0.14),
		holds = [[0.004, 0.010], [0.038, 0.012], [0.050, 0.024], [0.057, 0.038], [0.062, 0.051]],
		solid = [{wall = [[0.040, 0.012], [0.052, 0.026], [0.062, 0.051]], thick = 0.010, floor = 0.010}], grips = [{rim = 0.069, y = 0.036}]}
