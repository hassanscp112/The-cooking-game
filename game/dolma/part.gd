extends RefCounted
## Rice and dolma: the table behind the cart, the clay stove, the wide pot that is turned over onto the tray. See core/plugs.gd

var title := "Dolma"
var node := "res://dolma/dolma.gd"

const FILE := "res://dolma/kit.glb"
const PAINT := "res://dolma/kit.png"
const THING := "res://dolma/thing.gd"
const BOWL := [[0.074, 0.0185], [0.122, 0.040], [0.153, 0.076], [0.166, 0.110]]

var cards := {
	rice_sack = {own = THING, model = "Rice_Sack", file = FILE, paint = PAINT, mass = 3.0, sound = "wicker", two = true, grains = {rice = 4500.0}, refills = true,
		solid = [{wall = [[0.108, 0.030], [0.116, 0.120], [0.110, 0.200], [0.112, 0.252]], thick = 0.026, floor = 0.026}],
		heap = [[0.100, 0.028], [0.114, 0.100], [0.113, 0.150], [0.110, 0.200], [0.108, 0.240]], grips = [{rim = 0.142, y = 0.150}]},
	scoop = {own = THING, model = "Rice_Scoop", file = FILE, paint = PAINT, mass = 0.18, sound = "wood", scoops = true, lifts = 330.0, clings = 0.95, points = 0.30,
		solid = [{wall = [[0.020, 0.0075], [0.039, 0.016], [0.051, 0.034], [0.056, 0.058]], thick = 0.005, floor = 0.006}, {bar = Vector3(0, 0.066, 0.064), to = Vector3(0, 0.069, 0.210), r = 0.0125}],
		grips = [{bar = Vector3(0, 0.067, 0.100), to = Vector3(0, 0.069, 0.185), r = 0.0125, back = Vector3(1, 0.5, 0), diag = 40.0, any = true}]},
	wash_bowl = {own = THING, model = "Wash_Bowl", file = FILE, paint = PAINT, most = 900.0, mass = 1.1, sound = "copper", two = true, holds = BOWL,
		solid = [{wall = BOWL, thick = 0.010, floor = 0.018}], grips = [{rim = 0.176, y = 0.085}]},
	filling_bowl = {own = THING, model = "Wash_Bowl", file = FILE, paint = PAINT, scale = 0.82, mass = 1.0, sound = "copper", two = true, holds = BOWL, tint = Color(0.86, 0.70, 0.60),
		grains = {rice = 760.0, lamb = 780.0, onion = 240.0, parsley = 48.0, dill = 30.0, tomato_paste = 72.0, pomegranate_molasses = 40.0, "~salt" = 17.0}, layered = true,
		solid = [{wall = BOWL, thick = 0.010, floor = 0.018}], grips = [{rim = 0.176, y = 0.085}]},
	wide_pot = {own = THING, model = "Wide_Pot", packs = true, bends = 0.26, most = 900.0, scale = 0.84, file = FILE, paint = PAINT, mass = 3.0, sound = "copper", two = true, holds = [[0.150, 0.0115], [0.158, 0.022], [0.1595, 0.090], [0.1605, 0.172]],
		solid = [{wall = [[0.150, 0.012], [0.159, 0.030], [0.1605, 0.172]], thick = 0.010, floor = 0.011}, {bar = Vector3(0.220, 0.113, -0.026), to = Vector3(0.220, 0.113, 0.026), r = 0.0095}, {bar = Vector3(-0.220, 0.113, -0.026), to = Vector3(-0.220, 0.113, 0.026), r = 0.0095}],
		grips = [{bar = Vector3(0.220, 0.113, 0.020), to = Vector3(0.220, 0.113, -0.020), r = 0.0095, loop = true, diag = 34.0}, {bar = Vector3(-0.220, 0.113, 0.020), to = Vector3(-0.220, 0.113, -0.020), r = 0.0095, loop = true, diag = 34.0}]},
	cloth_lid = {own = THING, model = "Cloth_Lid", scale = 0.84, file = FILE, paint = PAINT, mass = 0.7, sound = "soft", covers = "wide_pot",
		solid = [{can = 0.0, to_y = 0.028, r = 0.182}, {can = 0.028, to_y = 0.060, r = 0.10}, {ball = Vector3(0, 0.108, 0), r = 0.024}, {can = 0.060, to_y = 0.095, r = 0.018}],
		grips = [{ball = Vector3(0, 0.108, 0), r = 0.024}]},
	big_tray = {own = THING, model = "Big_Tray", heaped = 0.12, takes_flip = true, eaten = {how = "share"}, file = FILE, paint = PAINT, scale = 0.80, mass = 1.6, sound = "copper", two = true, holds = [[0.207, 0.0055], [0.234, 0.0085], [0.262, 0.0265]],
		solid = [{wall = [[0.207, 0.0055], [0.234, 0.0085], [0.262, 0.0265]], thick = 0.010, floor = 0.0055}], grips = [{rim = 0.272, y = 0.022}]},
	pot_weight = {own = THING, model = "Weight", scale = 0.84, file = FILE, paint = PAINT, mass = 0.8, sound = "clay", solid = [{can = 0.0, to_y = 0.0165, r = 0.138}, {can = 0.0165, to_y = 0.0275, r = 0.057}], grips = [{edge = Vector2(0.115, 0.115), y = 0.009}], goes_in = true},
	turner = {own = THING, turns = true, scoops = true, heap = [[0.046, 0.004], [0.054, 0.006], [0.060, 0.011]], lifts = 260.0, clings = 1.25, model = "Turner", file = FILE, paint = PAINT, mass = 0.25, sound = "copper", points = 0.25, tray = Vector3(0.040, 0.006, 0.040), carry = Vector3(18, 0, 0),
		solid = [{can = 0.0, to_y = 0.008, r = 0.058}, {bar = Vector3(0, 0.012, 0.060), to = Vector3(0, 0.122, 0.330), r = 0.0095}],
		grips = [{bar = Vector3(0, 0.084, 0.236), to = Vector3(0, 0.116, 0.316), r = 0.010, back = Vector3(1, 0.1, 0), diag = -14.0}]},
	leaf_dish = {own = THING, model = "Dish", file = FILE, paint = PAINT, mass = 0.6, sound = "clay", solid = [{wall = [[0.085, 0.012], [0.108, 0.026], [0.126, 0.040]], thick = 0.007, floor = 0.012}], grips = [{rim = 0.130, y = 0.036}]},
	rib_dish = {own = THING, model = "Dish", file = FILE, paint = PAINT, tint = Color(0.92, 0.80, 0.70), mass = 0.6, sound = "clay", solid = [{wall = [[0.085, 0.012], [0.108, 0.026], [0.126, 0.040]], thick = 0.007, floor = 0.012}], grips = [{rim = 0.130, y = 0.036}]},
	roll_board = {own = "res://dolma/board.gd", model = "Roll_Board", file = FILE, paint = PAINT, mass = 1.0, sound = "wood", two = true, solid = [{box = Vector3(0, 0.011, 0), half = Vector3(0.205, 0.011, 0.135)}],
		grips = [{edge = Vector2(0.205, 0.135), y = 0.011}], tray = Vector3(0.195, 0.022, 0.125)},
	rolls = {own = "res://dolma/rolls.gd", model = "", mass = 0.15, sound = "soft", solid = [{box = Vector3(0, 0.028, 0), half = Vector3(0.044, 0.028, 0.046)}], grips = [{ball = Vector3(0, 0.026, 0), r = 0.045}], palm = 12.0, goes_in = true},
	veg_basket = {own = THING, model = "Flat_Basket", file = FILE, paint = PAINT, scale = 0.86, mass = 0.4, sound = "wicker", two = true, solid = [{wall = [[0.120, 0.012], [0.142, 0.030], [0.156, 0.066]], thick = 0.010, floor = 0.012}], grips = [{rim = 0.160, y = 0.050}]},
	saffron_cup = {own = THING, model = "Cup", file = FILE, paint = PAINT, filled = [{saffron_water = 70.0}, 30.0], refills = true, holds = [[0.022, 0.0085], [0.0312, 0.024], [0.0358, 0.057]], mass = 0.1, sound = "clay", solid = [{wall = [[0.022, 0.008], [0.031, 0.024], [0.0355, 0.057]], thick = 0.004, floor = 0.008}], grips = [{rim = 0.037, y = 0.038}], palm = 10.0},
	plate = {own = THING, model = "Plate", file = FILE, paint = PAINT, scale = 0.80, mass = 0.3, eaten = {how = "scoop", high = 0.040, wide = 0.080, lump = Color(0.62, 0.42, 0.24)}, sound = "wood", solid = [{wall = [[0.058, 0.0105], [0.088, 0.0165], [0.113, 0.0265]], thick = 0.006, floor = 0.0105}], grips = [{rim = 0.116, y = 0.022}]},
	water_jar = {own = THING, model = "Clay_Jug", mass = 1.2, sound = "clay", tint = Color(0.80, 0.86, 0.90), filled = [{water = 3060.0}, 18.0], refills = true, holds = JUG, solid = JUG_SOLID, grips = JUG_GRIPS},
	sauce_jug = {own = THING, model = "Clay_Jug", mass = 1.2, sound = "clay", tint = Color(2.5, 0.60, 0.48), filled = [{sour_red = 3060.0}, 18.0], refills = true, holds = JUG, solid = JUG_SOLID, grips = JUG_GRIPS},
}

const JUG := [[0.055, 0.012], [0.078, 0.060], [0.086, 0.105], [0.075, 0.140], [0.048, 0.178], [0.038, 0.215], [0.042, 0.264]]
const JUG_SOLID := [{wall = [[0.044, 0.165], [0.040, 0.200], [0.042, 0.264]], thick = 0.008, floor = 0.160}, {can = 0.0, to_y = 0.03, r = 0.066}, {can = 0.03, to_y = 0.16, r = 0.088},
	{bar = Vector3(0.124, 0.122, 0), to = Vector3(0.153, 0.174, 0), r = 0.009}, {bar = Vector3(0.154, 0.178, 0), to = Vector3(0.144, 0.235, 0), r = 0.009}]
const JUG_GRIPS := [{bar = Vector3(0.151, 0.166, 0), to = Vector3(0.151, 0.218, 0), r = 0.010, back = Vector3(1, 0, 0), diag = 8.0, mug = true}]

var drinks := {
	sour_red = {colour = Color(0.78, 0.43, 0.18), tint = 3.0, thick = 0.16, fat = 0.3, cloud = 0.75},       # tomato, pomegranate molasses, lemon
	saffron_water = {colour = Color(0.97, 0.66, 0.05), tint = 7.0, thick = 0.02, fat = 0.0, cloud = 0.1},     # threads that drew in hot water: streaks on white rice
	starch = {colour = Color(0.97, 0.94, 0.86), tint = 9.0, thick = 0.10, fat = 0.0, cloud = 0.95},          # what washing takes off the rice
}
