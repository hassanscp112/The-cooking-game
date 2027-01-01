extends RefCounted
## What stands in the pantry: the small crates on the rack beside the cart, the salt cellar, spice bowls, oil, honey and the tasting spoon.
## Crates of foods that nobody has made yet are left out by themselves, see Pantry.lines().

var title := "Tasting"
var node := "res://pantry/tasting.gd"

const FILE := "res://pantry/art/spices.glb"
const PAINT := "res://pantry/art/spices.png"
const FOODS := "res://pantry/art/foods.glb"
const DOLMA := "res://dolma/kit.glb"

## dry, grain, pinch: what falls out of it while it is sprinkled, see input/jobs/sprinkle.gd
var cards := {
	salt_cellar = {model = "Salt_Cellar", file = FILE, paint = PAINT, mass = 0.5, sound = "wood", solid = [{can = 0.0, to_y = 0.054, r = 0.065}],
		grips = [{rim = 0.067, y = 0.034}], dry = "salt", grain = "crystal", pinch = 3.0},
	pepper_bowl = {model = "Pepper_Bowl", file = FILE, paint = PAINT, mass = 0.25, sound = "clay", solid = [{can = 0.0, to_y = 0.044, r = 0.049}],
		grips = [{rim = 0.052, y = 0.030}], dry = "black_pepper", grain = "powder", pinch = 1.0, dust = Color(0.20, 0.17, 0.14)},
	turmeric_bowl = {model = "Turmeric_Bowl", file = FILE, paint = PAINT, mass = 0.25, sound = "clay", solid = [{can = 0.0, to_y = 0.044, r = 0.049}],
		grips = [{rim = 0.052, y = 0.030}], dry = "turmeric", grain = "powder", pinch = 1.0, dust = Color(0.86, 0.58, 0.14)},
	oil_cruet = {model = "Oil_Cruet", file = FILE, paint = PAINT, mass = 0.6, sound = "clay", holds = [[0.030, 0.008], [0.050, 0.024], [0.056, 0.046], [0.050, 0.070], [0.034, 0.090], [0.020, 0.102], [0.019, 0.110], [0.026, 0.131]],
		solid = [{wall = [[0.019, 0.100], [0.019, 0.110], [0.026, 0.131]], thick = 0.005, floor = 0.096}, {can = 0.0, to_y = 0.022, r = 0.050}, {can = 0.022, to_y = 0.075, r = 0.060}, {can = 0.075, to_y = 0.096, r = 0.036},
			{bar = Vector3(0.070, 0.064, 0), to = Vector3(0.072, 0.108, 0), r = 0.008}],
		grips = [{bar = Vector3(0.071, 0.066, 0), to = Vector3(0.072, 0.108, 0), r = 0.009, back = Vector3(1, 0, 0), diag = 8.0, mug = true}], filled = [{oil = 380.0}, 18.0], refills = true, most = 60.0},
	honey_pot = {model = "Honey_Pot", file = FILE, paint = PAINT, mass = 0.9, sound = "clay", holds = [[0.050, 0.010], [0.062, 0.026], [0.066, 0.050], [0.061, 0.076], [0.050, 0.092], [0.048, 0.101], [0.053, 0.110]],
		solid = [{wall = [[0.050, 0.012], [0.063, 0.040], [0.061, 0.076], [0.050, 0.094], [0.053, 0.110]], thick = 0.006, floor = 0.010}],
		grips = [{rim = 0.072, y = 0.060}], filled = [{honey = 620.0}, 18.0], refills = true, most = 45.0},
	lentil_sack = sack({lentils = 1500.0}, Color(1.0, 0.86, 0.74)),
	pea_sack = sack({peas = 1400.0}, Color(0.88, 0.95, 0.80)),
	chickpea_sack = sack({chickpeas = 1600.0}, Color(1.0, 0.93, 0.80)),
	small_rice_sack = sack({rice = 1500.0}, Color.WHITE),
	flour_sack = sack({flour = 1000.0}, Color(1.08, 1.06, 1.02)),
	sack_scoop = {own = "res://dolma/thing.gd", model = "Rice_Scoop", file = DOLMA, paint = "res://dolma/kit.png", mass = 0.18, sound = "wood", scoops = true, points = 0.30,      # the rice station has one like it
		solid = [{wall = [[0.020, 0.0075], [0.039, 0.016], [0.051, 0.034], [0.056, 0.058]], thick = 0.005, floor = 0.006}, {bar = Vector3(0, 0.066, 0.064), to = Vector3(0, 0.069, 0.210), r = 0.0125}],
		grips = [{bar = Vector3(0, 0.067, 0.100), to = Vector3(0, 0.069, 0.185), r = 0.0125, back = Vector3(1, 0.5, 0), diag = 40.0, any = true}]},
	tasting_spoon = {model = "Tasting_Spoon", file = FILE, paint = PAINT, mass = 0.05, sound = "wood", solid = [{bar = Vector3(0, 0.012, -0.128), to = Vector3(0, 0.012, 0.126), r = 0.010}],
		grips = [{bar = Vector3(0, 0.022, 0.020), to = Vector3(0, 0.023, 0.090), r = 0.007, back = Vector3(0.5, 1, 0), diag = 30.0, any = true}], points = 0.15},
	tomato = {model = "Tomato", file = FOODS, mass = 0.29, sound = "soft", solid = [{egg = Vector3(0, 0.0310, 0), half = Vector3(0.0440, 0.0310, 0.0440)}], grips = [{ball = Vector3(0, 0.0320, 0), r = 0.0405}],
		food = true, goes_in = true, palm = 14.0},
	lemon = {model = "Lemon", file = FOODS, mass = 0.20, sound = "soft", solid = [{egg = Vector3(0, 0.0324, 0), half = Vector3(0.0330, 0.0324, 0.0440)}, {bar = Vector3(0, 0.0324, -0.044), to = Vector3(0, 0.0324, 0.044), r = 0.007}],
		grips = [{ball = Vector3(0, 0.0324, 0), r = 0.0325}], food = true, goes_in = true, palm = 14.0},
	chili = {model = "Chili", file = FOODS, mass = 0.035, sound = "soft", solid = [{bar = Vector3(0.012, 0.0200, -0.052), to = Vector3(0.001, 0.0130, 0.010), r = 0.0085}, {bar = Vector3(0.001, 0.0130, 0.010), to = Vector3(-0.002, 0.0130, 0.064), r = 0.0115}],
		grips = [{bar = Vector3(0.002, 0.0135, 0.050), to = Vector3(0.003, 0.0135, -0.020), r = 0.0120, back = Vector3(0, 1, 0), diag = 74.0, any = true}], food = true, goes_in = true, palm = 14.0},
	pumpkin = {model = "Pumpkin", file = FOODS, mass = 0.90, sound = "soft", solid = [{egg = Vector3(0, 0.0380, 0), half = Vector3(0.0735, 0.0400, 0.0735)}, {can = 0.0, to_y = 0.012, r = 0.040}], grips = [{ball = Vector3(0, 0.0400, 0), r = 0.0640}],
		food = true, goes_in = true, palm = 14.0},
}


## The rice station's sack, only smaller, with something else in it. It is never empty, see grains/grains.gd
static func sack(what: Dictionary, tint: Color) -> Dictionary:
	return {own = "res://dolma/thing.gd", model = "Rice_Sack", file = DOLMA, paint = "res://dolma/kit.png", scale = 0.66, tint = tint, mass = 1.5, sound = "wicker", two = true, grains = what, refills = true,
		solid = [{wall = [[0.108, 0.030], [0.116, 0.120], [0.110, 0.200], [0.112, 0.252]], thick = 0.026, floor = 0.026}],
		heap = [[0.100, 0.028], [0.114, 0.100], [0.113, 0.150], [0.110, 0.200], [0.108, 0.240]], grips = [{rim = 0.142, y = 0.150}]}


## how the knife goes through them, see cutting/foods.gd
var foods := {
	tomato = {rooms = "tomato", axis = 1, hard = 0.003, skins = 1, snap = 1.0, glide = 0.85, saw = false, opens = 0.10, falls = 0.6, out = Color(0.80, 0.19, 0.07), juice = 0.85, density = 980.0, spray = 0.40, wet = Color(0.84, 0.24, 0.10), sound = "wet",
		paint = "res://pantry/art/tomato.png", stain = Color(0.52, 0.09, 0.04), done = Color(0.92, 0.60, 0.42), pale = 0.30, tint = Color(1.0, 0.72, 0.50)},
	lemon = {rooms = "lemon", axis = 2, hard = 0.007, skins = 1, snap = 1.0, glide = 0.70, saw = false, opens = 0.08, falls = 0.7, out = Color(0.94, 0.86, 0.38), juice = 0.80, density = 970.0, spray = 0.50, wet = Color(0.97, 0.92, 0.60), sound = "wet",
		paint = "res://pantry/art/lemon.png", done = Color(0.92, 0.84, 0.55), pale = 0.40, tint = Color(1.0, 0.93, 0.70)},
	chili = {axis = 2, hard = 0.002, skins = 1, snap = 1.0, glide = 1.0, saw = false, opens = 0.07, falls = 0.9, out = Color(0.86, 0.20, 0.05), juice = 0.50, density = 930.0, spray = 0.06, wet = Color(0.92, 0.34, 0.16), sound = "onion",
		paint = "res://pantry/art/chili.png", leaf = 0.068, done = Color(0.80, 0.58, 0.45), pale = 0.30, tint = Color(1.0, 0.70, 0.55)},
	pumpkin = {rooms = "pumpkin", axis = 1, hard = 0.022, skins = 0, snap = 0.62, glide = 0.36, saw = false, opens = 0.07, falls = 0.5, out = Color(0.94, 0.58, 0.14), juice = 0.40, density = 1000.0, spray = 0.05, wet = Color(0.95, 0.62, 0.22), sound = "hard",
		paint = "res://pantry/art/pumpkin.png", done = Color(0.98, 0.78, 0.52), pale = 0.25, tint = Color(1.0, 0.90, 0.66)},
}

## made by tools/art/soup_foods_2.py: where the middle of each runs, and how wide it is there
var shapes := {
	tomato = {from = 0.0000, to = 0.0601, volume = 2.953e-04, spine = [Vector3(0.0000, 0.0000, 0.0051), Vector3(0.0000, 0.0000, 0.0259), Vector3(0.0000, 0.0000, 0.0338), Vector3(0.0000, 0.0000, 0.0384), Vector3(0.0000, 0.0000, 0.0407), Vector3(0.0000, 0.0000, 0.0427), Vector3(0.0000, 0.0000, 0.0435), Vector3(0.0000, 0.0000, 0.0440), Vector3(0.0000, 0.0000, 0.0440), Vector3(0.0000, 0.0000, 0.0437), Vector3(0.0000, 0.0000, 0.0432), Vector3(0.0000, 0.0000, 0.0422), Vector3(0.0000, 0.0000, 0.0410), Vector3(0.0000, 0.0000, 0.0390), Vector3(0.0000, 0.0000, 0.0363), Vector3(0.0000, 0.0000, 0.0325)]},
	lemon = {from = -0.0499, to = 0.0499, volume = 2.055e-04, spine = [Vector3(0.0000, 0.0324, 0.0038), Vector3(0.0004, 0.0324, 0.0094), Vector3(0.0008, 0.0324, 0.0188), Vector3(0.0011, 0.0324, 0.0253), Vector3(0.0013, 0.0324, 0.0292), Vector3(0.0015, 0.0324, 0.0319), Vector3(0.0015, 0.0324, 0.0328), Vector3(0.0015, 0.0324, 0.0335), Vector3(0.0013, 0.0324, 0.0332), Vector3(0.0010, 0.0324, 0.0323), Vector3(0.0007, 0.0324, 0.0307), Vector3(0.0003, 0.0324, 0.0279), Vector3(-0.0001, 0.0324, 0.0240), Vector3(-0.0005, 0.0324, 0.0182), Vector3(-0.0009, 0.0324, 0.0103), Vector3(-0.0012, 0.0324, 0.0038)]},
	chili = {from = -0.0717, to = 0.0717, volume = 3.731e-05, spine = [Vector3(0.0218, 0.0202, 0.0020), Vector3(0.0179, 0.0209, 0.0032), Vector3(0.0144, 0.0209, 0.0048), Vector3(0.0110, 0.0200, 0.0059), Vector3(0.0080, 0.0185, 0.0071), Vector3(0.0054, 0.0166, 0.0080), Vector3(0.0031, 0.0146, 0.0089), Vector3(0.0011, 0.0127, 0.0097), Vector3(-0.0004, 0.0114, 0.0104), Vector3(-0.0015, 0.0108, 0.0110), Vector3(-0.0022, 0.0110, 0.0115), Vector3(-0.0026, 0.0119, 0.0118), Vector3(-0.0026, 0.0135, 0.0120), Vector3(-0.0023, 0.0155, 0.0117), Vector3(-0.0016, 0.0175, 0.0106), Vector3(-0.0007, 0.0192, 0.0020)], wide = Vector2(1.0, 0.94)},
	pumpkin = {from = 0.0000, to = 0.0691, volume = 8.962e-04, spine = [Vector3(0.0000, 0.0000, 0.0500), Vector3(0.0000, 0.0000, 0.0572), Vector3(0.0000, 0.0000, 0.0642), Vector3(0.0000, 0.0000, 0.0673), Vector3(0.0000, 0.0000, 0.0703), Vector3(0.0000, 0.0000, 0.0721), Vector3(0.0000, 0.0000, 0.0728), Vector3(0.0000, 0.0000, 0.0735), Vector3(0.0000, 0.0000, 0.0731), Vector3(0.0000, 0.0000, 0.0724), Vector3(0.0000, 0.0000, 0.0716), Vector3(0.0000, 0.0000, 0.0691), Vector3(0.0000, 0.0000, 0.0666), Vector3(0.0000, 0.0000, 0.0627), Vector3(0.0000, 0.0000, 0.0575), Vector3(0.0000, 0.0000, 0.0405)]},
}

## rack: Vector2(column from the left, step from the front)
var crates := {
	salt = {thing = "salt_cellar", counter = "salt", floor = 1.0 + Places.tray_floor()},      # both on the tray before the pot
	spoon = {thing = "tasting_spoon", counter = "spoon", floor = 1.0 + Places.tray_floor()},
	garlic = {rack = Vector2(0, 0)},
	lemon = {rack = Vector2(1, 0)},
	parsley = {rack = Vector2(2, 0)},
	black_pepper = {thing = "pepper_bowl", rack = Vector2(2.80, 0)},
	turmeric = {thing = "turmeric_bowl", rack = Vector2(3.22, 0), turn = 60},
	oil = {thing = "oil_cruet", rack = Vector2(3.72, 0), turn = 25},
	honey = {thing = "honey_pot", rack = Vector2(4.26, 0), turn = -20},
	potato = {rack = Vector2(0, 1)},
	beetroot = {rack = Vector2(1, 1)},
	tomato = {rack = Vector2(2, 1)},
	chili = {rack = Vector2(3, 1)},
	spinach = {rack = Vector2(4, 1)},
	chicken = {rack = Vector2(0, 2)},
	bone = {rack = Vector2(1, 2)},
	pepper = {rack = Vector2(2, 2)},
	marinated_beef = {rack = Vector2(2.96, 2), bare = [[0.0, 0.046, 0.0]]},
	marinated_chicken = {rack = Vector2(3.91, 2), bare = [[0.0, 0.046, 0.0]]},
	# the low back of the wagon
	lentils = {thing = "lentil_sack", tail = Vector3(-0.090, -0.112, 20), also = ["sack_scoop"]},
	peas = {thing = "pea_sack", tail = Vector3(-0.090, 0.084, 130), also = ["sack_scoop"]},
	rice = {thing = "small_rice_sack", tail = Vector3(0.100, 0.084, 250), also = ["sack_scoop"]},
	flour = {thing = "flour_sack", tail = Vector3(0.100, -0.112, 300), also = ["sack_scoop"]},
	sack_scoop = {thing = "sack_scoop", tail = Vector3(-0.115, -0.268, 88)},
	pumpkin = {tail = Vector3(-0.330, -0.270, 40), floor = 0.0, bare = [[0.0, 0.0, 12.0], [0.030, 0.165, 200.0]]},      # two on the ground beside it
	chickpeas = {thing = "chickpea_sack", tail = Vector3(-0.312, 0.070, 90), floor = 0.0, also = ["sack_scoop"]},      # whole ones, and so is their sack. Nearer than Moves.NEAR, or it stays behind when somebody carries the pantry away
}

## seven dots by seven, nothing like a cross
var chalk := {
	potato = {picture = [".......", "..###..", ".#####.", "####.##", "#######", ".#####.", "..##..."], colour = Color(0.80, 0.66, 0.40), order = 1.2},
	beetroot = {picture = ["#..#..#", ".#.#.#.", "..###..", ".#####.", ".#####.", "..###..", "...#..."], colour = Color(0.76, 0.28, 0.46), order = 1.3},
	tomato = {picture = ["..#.#..", "...#...", ".##.##.", "#######", "#######", "#######", ".#####."], colour = Color(0.86, 0.30, 0.20), order = 1.4},
	pumpkin = {picture = ["...##..", "...#...", ".#####.", "#.#.#.#", "#.#.#.#", "#.#.#.#", ".#####."], colour = Color(0.92, 0.52, 0.16), order = 1.5},
	garlic = {picture = ["...#...", "..##...", "..###..", ".#####.", "##.#.##", "##.#.##", ".#####."], colour = Color(0.88, 0.84, 0.74), order = 2.5},
	chili = {picture = ["#......", "##.....", ".###...", "..###..", "...###.", "....##.", "......#"], colour = Color(0.84, 0.22, 0.16), order = 2.6},
	spinach = {picture = ["...##..", "..####.", ".#####.", ".####..", ".###...", ".#.....", "#......"], colour = Color(0.40, 0.62, 0.28), order = 3.1},
	parsley = {picture = [".##.##.", "#######", ".#####.", "..#.#..", "...#...", "...#...", "...#..."], colour = Color(0.46, 0.68, 0.34), order = 3.2},
	lemon = {picture = [".......", "..###..", ".#####.", "#######", ".#####.", "..###..", "......."], colour = Color(0.90, 0.80, 0.30), order = 3.3},
	chicken = {picture = [".###...", "#####..", "#####..", ".####..", "...##..", "....##.", ".....##"], colour = Color(0.86, 0.66, 0.44), order = 0.2},
	bone = {picture = ["##.....", "###....", ".###...", "..###..", "...###.", "....###", ".....##"], colour = Color(0.88, 0.84, 0.72), order = 0.3},
	lentils = {picture = [".......", ".##.##.", ".##.##.", ".......", "##.##.#", "##.##.#", "......."], colour = Color(0.90, 0.56, 0.24), order = 3.6},
	rice = {picture = ["..#...#", ".#...#.", ".......", "#..#..#", "..#..#.", ".......", ".#..#.."], colour = Color(0.90, 0.88, 0.80), order = 3.7},
	peas = {picture = [".......", "##..##.", "##..##.", ".......", "..##..#", "..##..#", "......."], colour = Color(0.52, 0.68, 0.28), order = 3.8},
	chickpeas = {picture = [".#.....", "###..#.", "###.###", "....###", ".##....", "####...", ".##...."], colour = Color(0.88, 0.72, 0.42), order = 3.9},
	honey = {picture = ["..###..", ".#####.", "..###..", ".#####.", "#######", "#######", ".#####."], colour = Color(0.88, 0.60, 0.16), order = 7.4},
}
