extends RefCounted
## What grows and is made in the far east, for whoever cooks as they do there: ginger, Chinese cabbage, tofu. README.md says how each of them behaves.
## Never in here: soy sauce, rice wine and vinegar (Hassan decides about the first, the others are never in the game).

var title := "East"
var node := "res://east/stall.gd"

const FILE := "res://east/art/foods.glb"
const JARS := "res://east/art/jars.glb"
const JARS_PAINT := "res://east/art/jars.png"

## the stall: see TABLES in core/places.gd and BODY in stations/stations.gd. Its steps are the same numbers as in tools/stations/far_stall.py
const STALL := "far"
const APART := 0.352
const STEP := Vector2(0.2867, 0.130)
const LOW := 0.88
const FRONT := -0.430

var cards := {
	ginger = {model = "Ginger", file = FILE, mass = 0.13, sound = "soft", solid = [{bar = Vector3(-0.005, 0.0190, -0.064), to = Vector3(0.000, 0.0170, 0.000), r = 0.0150}, {bar = Vector3(0.000, 0.0170, 0.000), to = Vector3(-0.006, 0.0200, 0.064), r = 0.0150}, {box = Vector3(0, 0.0165, -0.005), half = Vector3(0.0280, 0.0130, 0.0300)}],
		grips = [{bar = Vector3(0, 0.0180, -0.030), to = Vector3(-0.002, 0.0180, 0.030), r = 0.0170, back = Vector3(0, 1, 0), diag = 74.0, any = true}], food = true, goes_in = true, palm = 14.0},
	cabbage = {model = "Cabbage", file = FILE, mass = 0.62, sound = "soft", solid = [{bar = Vector3(0.004, 0.0460, -0.058), to = Vector3(0.004, 0.0460, 0.064), r = 0.0445}],
		grips = [{bar = Vector3(0.004, 0.0460, -0.030), to = Vector3(0.004, 0.0460, 0.050), r = 0.0455, back = Vector3(0, 1, 0), diag = 74.0, any = true}], food = true, goes_in = true, palm = 14.0},
	tofu = {model = "Tofu", file = FILE, mass = 0.56, sound = "wet", solid = [{box = Vector3(0, 0.0237, 0), half = Vector3(0.0475, 0.0234, 0.0603)}],
		grips = [{ball = Vector3(0, 0.0250, 0), r = 0.0440}], food = true, goes_in = true, palm = 14.0},
	star_anise = {model = "Star_Anise", file = FILE, mass = 0.003, sound = "wood", solid = [{can = 0.0, to_y = 0.0075, r = 0.0190}],
		grips = [{ball = Vector3(0, 0.0050, 0), r = 0.0110}], food = true, goes_in = true, palm = 14.0},
	# dry ones, folded into a nest of eight coins' width: the same thing as the noodles one pulls by hand, only white, flat and thin, see noodles/bundle.gd
	rice_noodles = {own = "res://noodles/bundle.gd", model = "Noodle_Nest", file = JARS, paint = JARS_PAINT, called = "Rice noodles", mass = 0.12, sound = "soft", food = true, goes_in = true,
		solid = [{can = 0.0, to_y = 0.034, r = 0.062}], grips = [{ball = Vector3(0, 0.014, 0), r = 0.044, lean = 0.1}]},
	# roasted sesame seeds, pressed: nearly brown, and a little of it is enough
	sesame_jug = {model = "Sesame_Jug", file = JARS, paint = JARS_PAINT, mass = 0.7, sound = "clay", holds = [[0.036, 0.008], [0.059, 0.020], [0.066, 0.036], [0.060, 0.054], [0.042, 0.070], [0.026, 0.080], [0.023, 0.090], [0.029, 0.105], [0.032, 0.110]],
		solid = [{wall = [[0.023, 0.082], [0.023, 0.090], [0.032, 0.110]], thick = 0.005, floor = 0.078}, {can = 0.0, to_y = 0.018, r = 0.058}, {can = 0.018, to_y = 0.058, r = 0.071}, {can = 0.058, to_y = 0.078, r = 0.046},
			{bar = Vector3(0.079, 0.052, 0), to = Vector3(0.079, 0.096, 0), r = 0.008}],
		grips = [{bar = Vector3(0.080, 0.056, 0), to = Vector3(0.080, 0.096, 0), r = 0.009, back = Vector3(1, 0, 0), diag = 8.0, mug = true}], filled = [{sesame_oil = 480.0}, 18.0], refills = true, most = 60.0},
	sichuan_bowl = {model = "Sichuan_Bowl", file = JARS, paint = JARS_PAINT, mass = 0.25, sound = "clay", solid = [{can = 0.0, to_y = 0.045, r = 0.051}],
		grips = [{rim = 0.0535, y = 0.030}], dry = "sichuan_pepper", grain = "pod", pinch = 1.0, dust = Color(0.52, 0.22, 0.13)},
}

## how the knife goes through them, see cutting/foods.gd
var foods := {
	ginger = {axis = 2, hard = 0.006, skins = 1, snap = 0.90, glide = 0.70, saw = false, opens = 0.06, falls = 0.9, out = Color(0.86, 0.74, 0.40), juice = 0.45, density = 1020.0, spray = 0.08, wet = Color(0.93, 0.86, 0.56), sound = "dense",
		paint = "res://east/art/ginger.png", browns = 0.45, dark = Color(0.36, 0.21, 0.09), light = Color(0.84, 0.66, 0.32)},
	cabbage = {axis = 2, hard = 0.004, skins = 6, snap = 1.0, glide = 0.85, saw = false, opens = 0.05, falls = 0.5, out = Color(0.74, 0.74, 0.44), juice = 0.30, density = 1400.0, spray = 0.05, wet = Color(0.90, 0.92, 0.74), sound = "leaf", leaves = true,
		paint = "res://east/art/cabbage.png", done = Color(0.94, 0.94, 0.84), pale = 0.35, lift = 1.0, tint = Color(0.96, 0.92, 0.74)},
	tofu = {axis = 2, hard = 0.0, skins = 0, snap = 1.0, glide = 1.25, saw = false, opens = 0.03, falls = 0.5, out = Color(0.86, 0.83, 0.72), juice = 0.35, density = 1000.0, spray = 0.0, sound = "wet",
		paint = "res://east/art/tofu.png", done = Color(0.99, 0.98, 0.95), pale = 0.30, lift = 1.0, tint = Color(0.99, 0.98, 0.94)},
	star_anise = {axis = 1, hard = 0.010, skins = 0, snap = 0.5, glide = 0.5, saw = false, opens = 0.10, falls = 0.9, out = Color(0.44, 0.25, 0.12), juice = 0.0, density = 380.0, spray = 0.0, sound = "hard",
		paint = "res://east/art/star_anise.png", done = Color(0.72, 0.60, 0.50), dark = Color(0.16, 0.09, 0.05), light = Color(0.50, 0.30, 0.16)},
}

## made by tools/art/east_foods.py: where the middle of each runs, and how wide it is there
var shapes := {
	ginger = {from = -0.0816, to = 0.0815, volume = 1.281e-04, spine = [Vector3(-0.0031, 0.0238, 0.0328), Vector3(-0.0031, 0.0202, 0.0328), Vector3(-0.0031, 0.0202, 0.0328), Vector3(-0.0067, 0.0188, 0.0312), Vector3(-0.0067, 0.0185, 0.0311), Vector3(-0.0081, 0.0163, 0.0295), Vector3(-0.0041, 0.0155, 0.0314), Vector3(-0.0016, 0.0155, 0.0343), Vector3(0.0042, 0.0166, 0.0336), Vector3(0.0072, 0.0166, 0.0302), Vector3(0.0076, 0.0166, 0.0297), Vector3(0.0033, 0.0182, 0.0278), Vector3(0.0006, 0.0199, 0.0247), Vector3(-0.0050, 0.0223, 0.0216), Vector3(-0.0062, 0.0223, 0.0223), Vector3(-0.0100, 0.0230, 0.0180)]},
	cabbage = {from = -0.1068, to = 0.1101, volume = 5.475e-04, spine = [Vector3(-0.0004, 0.0463, 0.0311), Vector3(0.0006, 0.0463, 0.0351), Vector3(0.0016, 0.0463, 0.0410), Vector3(0.0025, 0.0463, 0.0469), Vector3(0.0032, 0.0463, 0.0463), Vector3(0.0038, 0.0463, 0.0476), Vector3(0.0043, 0.0463, 0.0493), Vector3(0.0045, 0.0463, 0.0493), Vector3(0.0044, 0.0463, 0.0489), Vector3(0.0042, 0.0463, 0.0493), Vector3(0.0037, 0.0463, 0.0484), Vector3(0.0031, 0.0463, 0.0462), Vector3(0.0023, 0.0463, 0.0422), Vector3(0.0013, 0.0463, 0.0390), Vector3(0.0003, 0.0463, 0.0385), Vector3(-0.0007, 0.0463, 0.0280)]},
	tofu = {from = -0.0608, to = 0.0608, volume = 5.591e-04, spine = [Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552), Vector3(0.0000, 0.0237, 0.0552)]},
	star_anise = {from = 0.0000, to = 0.0114, volume = 3.229e-06, spine = [Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256), Vector3(0.0000, 0.0000, 0.0256)]},
}


## where everything stands: column 0 to 4 from the left as one stands before the stall, step 0 to 2
static func _at(column: float, step: int, more := {}) -> Dictionary:
	return {by = STALL, at = Vector3((2.0 - column) * APART, FRONT + STEP.x * (step + 0.5), 0), floor = LOW + STEP.y * step, late = true}.merged(more, true)


var crates := {
	ginger = _at(0, 0),
	cabbage = _at(1, 0, {heap = {many = [[2, 1, 0.045, 0.110, 0.0]], turn = 7.0, tip = 2.0, yaw = 4.0, high = 0.095}, places = [[0.004, 0.092, 0.004, 0.0, 176.0, 0.0]]}),
	tofu = _at(2, 0, {heap = {many = [[2, 1, 0.024, 0.108, 0.0]], turn = 2.0, tip = 0.0, high = 0.060}, places = [[0.000, 0.0475, 0.002, 0.0, 88.0, 0.0]]}),
	rice_noodles = _at(3, 0, {own = "res://east/noodle_crate.gd"}),
	sesame_oil = _at(4.20, 0, {thing = "sesame_jug"}),
	star_anise = _at(0, 1, {half = Vector3(0.110, 0.030, 0.090)}),
	sichuan_pepper = _at(3.78, 0, {thing = "sichuan_bowl"}),
}

## seven dots by seven for the slate, nothing like a cross
var chalk := {
	ginger = {picture = [".##....", "####.#.", ".######", "..####.", ".####..", "###.##.", ".#...#."], colour = Color(0.86, 0.68, 0.40), order = 3.46},
	cabbage = {picture = ["..###..", ".#####.", ".##.##.", ".##.##.", "..###..", "..###..", "...#..."], colour = Color(0.80, 0.84, 0.52), order = 3.47},
	tofu = {picture = [".......", "#######", "#######", "##...##", "#######", "#######", "......."], colour = Color(0.92, 0.90, 0.82), order = 3.48},
	rice_noodles = {picture = [".#####.", "#.....#", "#.###.#", "#.#.#.#", "#.###.#", "#.....#", ".#####."], colour = Color(0.94, 0.93, 0.88), order = 6.45},
	sesame_oil = {picture = ["..###..", "..#.#..", "...#.##", ".#####.", "######.", "######.", ".####.."], colour = Color(0.70, 0.44, 0.18), order = 7.41},
	star_anise = {picture = ["...#...", ".#.#.#.", "..###..", ".##.##.", "##.#.##", "..#.#..", ".#...#."], colour = Color(0.62, 0.34, 0.18), order = 7.42},
	sichuan_pepper = {picture = [".##....", ".##..##", ".....##", "..##...", "..##...", "##...##", "##...##"], colour = Color(0.72, 0.30, 0.20), order = 7.43},
}

## how each of them colours what it cooks in, see liquid/brew.gd
var drinks := {
	ginger = {colour = Color(0.90, 0.78, 0.44), tint = 5.0, thick = 0.0, fat = 0.0, cloud = 0.6, rich = 0.2},
	cabbage = {colour = Color(0.84, 0.84, 0.56), tint = 1.1, thick = 0.1, fat = 0.0, cloud = 0.3, rich = 0.4},
	tofu = {colour = Color(0.94, 0.91, 0.80), tint = 2.0, thick = 0.4, fat = 0.2, cloud = 1.0, rich = 0.1},
	star_anise = {colour = Color(0.60, 0.36, 0.13), tint = 26.0, thick = 0.0, fat = 0.0, cloud = 0.5, rich = 0.1},
	rice_noodles = {colour = Color(0.95, 0.93, 0.86), tint = 3.0, thick = 1.4, fat = 0.0, cloud = 0.9, rich = 0.0},
	sesame_oil = {colour = Color(0.62, 0.36, 0.10), tint = 1.6, thick = 0.25, fat = 1.0, cloud = 0.35},
	sichuan_pepper = {colour = Color(0.56, 0.32, 0.16), tint = 5.0, thick = 0.2, fat = 0.0, cloud = 0.7},
}

## Travelers bring them. No `parts`: the stall is no way of cooking one has to get first, it comes by itself with its first crate, see stall.gd
var gifts := [
	{id = "east_1", parts = [], after = "sack_8", price = 24, look = "Crate", foods = ["ginger", "cabbage", "tofu"], stands = _before(), say = "From where the sun gets up. The white one trembles, don't scare it."},
	{id = "east_2", parts = [], after = "east_1", price = 28, look = "Crate", foods = ["rice_noodles", "sesame_oil"], stands = _before(), say = "Noodles made of rice, and an oil that smells of roasting."},
	{id = "east_3", parts = [], after = "east_2", price = 34, look = "Crate", foods = ["star_anise", "sichuan_pepper"], stands = _before(), say = "Small stars, and a pepper that makes your tongue hum."},
]


## where somebody sets such a crate down: before the stall
static func _before() -> Vector3:
	var p := Places.on_table(STALL, 0.0, -0.95, 0.0)
	return Vector3(p.x, 0.0, p.z)
