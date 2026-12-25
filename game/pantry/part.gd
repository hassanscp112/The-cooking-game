extends RefCounted
## What stands in the pantry: the small crates on the rack beside the cart, the salt cellar, spice bowls, oil, honey and the tasting spoon.
## Crates of foods that nobody has made yet are left out by themselves, see Pantry.lines().

var title := "Tasting"
var node := "res://pantry/tasting.gd"

const FILE := "res://pantry/art/spices.glb"
const PAINT := "res://pantry/art/spices.png"

## dry, grain, pinch: what falls out of it while it is sprinkled, see input/jobs/sprinkle.gd
var cards := {
	salt_cellar = {model = "Salt_Cellar", file = FILE, paint = PAINT, mass = 0.5, sound = "wood", solid = [{can = 0.0, to_y = 0.054, r = 0.065}],
		grips = [{rim = 0.067, y = 0.034}], dry = "salt", grain = "crystal", pinch = 3.0},
	pepper_bowl = {model = "Pepper_Bowl", file = FILE, paint = PAINT, mass = 0.25, sound = "clay", solid = [{can = 0.0, to_y = 0.044, r = 0.049}],
		grips = [{rim = 0.052, y = 0.030}], dry = "black_pepper", grain = "powder", pinch = 1.0},
	turmeric_bowl = {model = "Turmeric_Bowl", file = FILE, paint = PAINT, mass = 0.25, sound = "clay", solid = [{can = 0.0, to_y = 0.044, r = 0.049}],
		grips = [{rim = 0.052, y = 0.030}], dry = "turmeric", grain = "powder", pinch = 1.0},
	oil_cruet = {model = "Oil_Cruet", file = FILE, paint = PAINT, mass = 0.6, sound = "clay", holds = [[0.030, 0.008], [0.050, 0.024], [0.056, 0.046], [0.050, 0.070], [0.034, 0.090], [0.020, 0.102], [0.019, 0.110], [0.026, 0.131]],
		solid = [{wall = [[0.019, 0.100], [0.019, 0.110], [0.026, 0.131]], thick = 0.005, floor = 0.096}, {can = 0.0, to_y = 0.022, r = 0.050}, {can = 0.022, to_y = 0.075, r = 0.060}, {can = 0.075, to_y = 0.096, r = 0.036},
			{bar = Vector3(0.070, 0.064, 0), to = Vector3(0.072, 0.108, 0), r = 0.008}],
		grips = [{bar = Vector3(0.071, 0.066, 0), to = Vector3(0.072, 0.108, 0), r = 0.009, back = Vector3(1, 0, 0), diag = 8.0, mug = true}], filled = [{oil = 380.0}, 18.0], most = 60.0},
	honey_pot = {model = "Honey_Pot", file = FILE, paint = PAINT, mass = 0.9, sound = "clay", holds = [[0.050, 0.010], [0.062, 0.026], [0.066, 0.050], [0.061, 0.076], [0.050, 0.092], [0.048, 0.101], [0.053, 0.110]],
		solid = [{wall = [[0.050, 0.012], [0.063, 0.040], [0.061, 0.076], [0.050, 0.094], [0.053, 0.110]], thick = 0.006, floor = 0.010}],
		grips = [{rim = 0.072, y = 0.060}], filled = [{honey = 620.0}, 18.0], most = 45.0},
	tasting_spoon = {model = "Tasting_Spoon", file = FILE, paint = PAINT, mass = 0.05, sound = "wood", solid = [{bar = Vector3(0, 0.012, -0.128), to = Vector3(0, 0.012, 0.126), r = 0.010}],
		grips = [{bar = Vector3(0, 0.022, 0.020), to = Vector3(0, 0.023, 0.090), r = 0.007, back = Vector3(0.5, 1, 0), diag = 30.0, any = true}], points = 0.15},
}

## what flows out of the cruet and the honey pot, see brew.gd
var drinks := {
	oil = {colour = Color(0.93, 0.72, 0.20), tint = 0.8, thick = 0.12, fat = 1.0, cloud = 0.12},
	honey = {colour = Color(0.80, 0.48, 0.10), tint = 2.0, thick = 0.75, fat = 0.0, cloud = 0.25},
}

## rack: Vector2(column from the left, step from the front)
var crates := {
	salt = {thing = "salt_cellar", at = Vector3(0.17, -0.505, 0)},
	spoon = {thing = "tasting_spoon", at = Vector3(-0.105, -0.565, 8)},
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
	pumpkin = {rack = Vector2(3.6, 2), bare = true},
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
	honey = {picture = ["..###..", ".#####.", "..###..", ".#####.", "#######", "#######", ".#####."], colour = Color(0.88, 0.60, 0.16), order = 7.4},
}
