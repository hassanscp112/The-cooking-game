extends RefCounted
## Flour, dough, bread and noodles, see core/plugs.gd

var title := "Bakery"
var node := "res://dough/bakery.gd"
var sounds := "res://dough/sound/"
const FILE := "res://dough/bakery.glb"
const PAINT := "res://dough/bakery.png"

var cards := {
	dough = {own = "res://dough/dough.gd"},
	pin = {model = "Pin", file = FILE, paint = PAINT, mass = 0.5, sound = "wood", solid = [{bar = Vector3(-0.23, 0, 0), to = Vector3(0.23, 0, 0), r = 0.0205}],
		grips = [{bar = Vector3(0.222, 0, 0), to = Vector3(0.142, 0, 0), r = 0.019, back = Vector3(0, 1, 0), diag = 12.0}, {bar = Vector3(-0.222, 0, 0), to = Vector3(-0.142, 0, 0), r = 0.019, back = Vector3(0, 1, 0), diag = 12.0}], two = true},
	trough = {model = "Trough", file = FILE, paint = PAINT, mass = 2.0, sound = "wood", two = true, aims = true, look = Vector3(0.10, 0.08, 0.05),
		solid = [{wall = [[0.104, 0.016], [0.146, 0.044], [0.166, 0.081]], thick = 0.010, floor = 0.013}], holds = [[0.030, 0.012], [0.070, 0.0125], [0.104, 0.016], [0.126, 0.026], [0.146, 0.044], [0.160, 0.066], [0.166, 0.081]],
		grips = [{rim = 0.176, y = 0.070}]},
	flour_dish = {model = "Flour_Dish", file = FILE, paint = PAINT, mass = 0.4, sound = "clay", dry = "flour", grain = "powder", pinch = 9.0, dust = Color(0.80, 0.755, 0.66), solid = [{can = 0.0, to_y = 0.034, r = 0.052}], grips = [{rim = 0.054, y = 0.022}]},
	cloth = {own = "res://dough/cloth.gd", model = "", mass = 0.12, sound = "soft", solid = [{can = 0.0, to_y = 0.02, r = 0.08}], grips = [{rim = 0.03, y = 0.034}]},
	flatbread = {bakes = true, own = "res://dough/flatbread.gd", model = "", mass = 0.095, sound = "soft", carry = Vector3(18, 0, 0), eaten = {how = "bite", from = Vector3(0, 0, -0.171), to = Vector3(0, 0, 0.171)},
		solid = [{box = Vector3(0, -0.0033, 0), half = Vector3(0.125, 0.0043, 0.160), base = -0.0065}], grips = [{edge = Vector2(0.124, 0.159), y = -0.0033}]},
	ribbons = {own = "res://dough/ribbons.gd", model = "", mass = 0.3, sound = "soft", fixed = true, solid = [{can = 0.0, to_y = 0.02, r = 0.05}], grips = [{rim = 0.05, y = 0.02}]},
	shaped_dough = {own = "res://dough/shaped_dough.gd", model = "", mass = 0.1, sound = "soft", goes_in = true, solid = [{box = Vector3(0, 0.01, 0), half = Vector3(0.04, 0.01, 0.01), base = 0.0}], grips = [{ball = Vector3(0, 0.02, 0), r = 0.02}]},
	bread_stick = {own = "res://dough/bread_stick.gd", model = "Stick", file = FILE, paint = PAINT, mass = 0.09, sound = "wood", solid = [{bar = Vector3(0, 0, 0.120), to = Vector3(0, 0, -0.562), r = 0.0085}],
		grips = [{bar = Vector3(0, 0, 0.112), to = Vector3(0, 0, 0.020), r = 0.0088, back = Vector3(0.35, 1, 0), diag = 30.0, any = true}], carry = Vector3(20, 0, 0)},
	dumpling = {model = "Dumpling", file = FILE, paint = PAINT, own = "res://dough/dumpling.gd", mass = 0.014, sound = "soft", food = true, goes_in = true, small = true, palm = 14.0, solid = [{bar = Vector3(0, 0.012, -0.0075), to = Vector3(0, 0.012, 0.0075), r = 0.012}],
		grips = [{ball = Vector3(0, 0.012, 0), r = 0.018}], eaten = {how = "bite", sound = "grab", loud = 0.3}},
	turnover = {own = "res://dough/turnover.gd", model = "", mass = 0.03, sound = "soft", food = true, goes_in = true, solid = [{box = Vector3(0, 0.01, 0), half = Vector3(0.03, 0.01, 0.02)}], grips = [{ball = Vector3(0, 0.01, 0), r = 0.02}],
		eaten = {how = "bite", sound = "grab", loud = 0.4}},
	clump = {own = "res://dough/clump.gd", model = "", mass = 0.03, sound = "soft", food = true, goes_in = true, solid = [{box = Vector3(0, 0.01, 0), half = Vector3(0.03, 0.01, 0.02)}], grips = [{ball = Vector3(0, 0.01, 0), r = 0.02}],
		eaten = {how = "bite", sound = "grab", loud = 0.4}},
	loaf = {own = "res://dough/loaf.gd", model = "", mass = 0.1, sound = "soft", food = true, goes_in = true, solid = [{box = Vector3(0, 0.03, 0), half = Vector3(0.06, 0.03, 0.045)}], grips = [{ball = Vector3(0, 0.03, 0), r = 0.04}],
		eaten = {how = "bite", sound = "crust", loud = 0.6}},
	flour_bin = {own = "res://dough/bin.gd", model = "", mass = 30.0, sound = "soft", fixed = true, grains = {flour = 3450.0}, refills = true,
		solid = [{wall = [[0.118, 0.060], [0.131, 0.150], [0.133, 0.186]], thick = 0.004, floor = 0.010}, {box = Vector3(0, 0.080, 0), half = Vector3(0.140, 0.080, 0.215)}],
		heap = [[0.090, 0.012], [0.118, 0.080], [0.131, 0.186]], grips = [{rim = 0.133, y = 0.18}]},
	flour_scoop = {own = "res://dolma/thing.gd", model = "Rice_Scoop", file = "res://dolma/kit.glb", paint = "res://dolma/kit.png", scale = 1.30, mass = 0.25, sound = "wood", scoops = true, points = 0.30,
		solid = [{wall = [[0.020, 0.0075], [0.039, 0.016], [0.051, 0.034], [0.056, 0.058]], thick = 0.005, floor = 0.006}, {bar = Vector3(0, 0.066, 0.064), to = Vector3(0, 0.069, 0.210), r = 0.0125}],
		grips = [{bar = Vector3(0, 0.067, 0.100), to = Vector3(0, 0.069, 0.185), r = 0.0125, back = Vector3(1, 0.5, 0), diag = 40.0, any = true}]},
	water_jug = {model = "Clay_Jug", mass = 1.2, sound = "clay", tint = Color(0.80, 0.86, 0.90), filled = [{water = 3060.0}, 14.0], refills = true, most = 105.0, holds = JUG, solid = JUG_SOLID, grips = JUG_GRIPS},
}

const JUG := [[0.055, 0.012], [0.078, 0.060], [0.086, 0.105], [0.075, 0.140], [0.048, 0.178], [0.038, 0.215], [0.042, 0.264]]
const JUG_SOLID := [{wall = [[0.044, 0.165], [0.040, 0.200], [0.042, 0.264]], thick = 0.008, floor = 0.160}, {can = 0.0, to_y = 0.03, r = 0.066}, {can = 0.03, to_y = 0.16, r = 0.088},
	{bar = Vector3(0.124, 0.122, 0), to = Vector3(0.153, 0.174, 0), r = 0.009}, {bar = Vector3(0.154, 0.178, 0), to = Vector3(0.144, 0.235, 0), r = 0.009}]
const JUG_GRIPS := [{bar = Vector3(0.151, 0.166, 0), to = Vector3(0.151, 0.218, 0), r = 0.010, back = Vector3(1, 0, 0), diag = 8.0, mug = true}]

var foods := {
	turnover = {axis = 2, hard = 0.003, skins = 1, snap = 1.0, glide = 0.7, saw = false, opens = 0.06, falls = 0.5, out = Color(0.86, 0.78, 0.60), juice = 0.1, density = 1100.0, spray = 0.0, sound = "soft", paint = PAINT, grows = "res://dough/turnover.gd"},
	clump = {axis = 2, hard = 0.003, skins = 1, snap = 1.0, glide = 0.7, saw = false, opens = 0.06, falls = 0.5, out = Color(0.62, 0.46, 0.32), juice = 0.1, density = 1050.0, spray = 0.0, sound = "soft", paint = PAINT, grows = "res://dough/clump.gd"},
	loaf = {axis = 2, hard = 0.008, skins = 1, snap = 1.0, glide = 0.26, saw = true, opens = 0.06, falls = 0.6, out = Color(0.80, 0.66, 0.42), juice = 0.0, density = 300.0, spray = 0.0, sound = "soft", paint = PAINT, grows = "res://dough/loaf.gd"},
	dumpling = {axis = 2, hard = 0.002, skins = 0, snap = 1.0, glide = 1.0, saw = false, opens = 0.06, falls = 0.6, out = Color(0.86, 0.80, 0.66), juice = 0.05, density = 1190.0, spray = 0.0, sound = "soft", paint = PAINT},
}
var shapes := {
	loaf = {spine = [Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04), Vector3(0, 0.03, 0.04)], from = -0.08, to = 0.08},
	dumpling = {spine = [Vector3(0, 0.012, 0.0055), Vector3(0, 0.012, 0.010), Vector3(0, 0.012, 0.012), Vector3(0, 0.012, 0.012), Vector3(0, 0.012, 0.0116), Vector3(0, 0.012, 0.0119), Vector3(0, 0.012, 0.0124), Vector3(0, 0.012, 0.0105), Vector3(0, 0.012, 0.0055)], from = -0.019, to = 0.020},
	turnover = {spine = [Vector3(0, 0.012, 0.0055), Vector3(0, 0.012, 0.010), Vector3(0, 0.012, 0.012), Vector3(0, 0.012, 0.012), Vector3(0, 0.012, 0.0116), Vector3(0, 0.012, 0.0119), Vector3(0, 0.012, 0.0124), Vector3(0, 0.012, 0.0105), Vector3(0, 0.012, 0.0055)], from = -0.019, to = 0.020},
	clump = {spine = [Vector3(0, 0.012, 0.0055), Vector3(0, 0.012, 0.010), Vector3(0, 0.012, 0.012), Vector3(0, 0.012, 0.012), Vector3(0, 0.012, 0.0116), Vector3(0, 0.012, 0.0119), Vector3(0, 0.012, 0.0124), Vector3(0, 0.012, 0.0105), Vector3(0, 0.012, 0.0055)], from = -0.019, to = 0.020},
}
var drinks := {
	turnover = {colour = Color(0.86, 0.80, 0.66), tint = 0.3, thick = 0.7, fat = 0.0, cloud = 0.5},
	clump = {colour = Color(0.60, 0.44, 0.28), tint = 0.3, thick = 0.7, fat = 0.0, cloud = 0.5},
	dumpling = {colour = Color(0.86, 0.80, 0.66), tint = 0.4, thick = 0.9, fat = 0.0, cloud = 0.6},      # its flour makes the soup a little creamy
}
