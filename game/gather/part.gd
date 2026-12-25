extends RefCounted
## What the forest gives: mushrooms, herbs, walnuts, truffles, and the basket to bring them home in. See gather.gd
var title := "Gather"
var node := "res://gather/gather.gd"

const G := "res://gather/gather.glb"
const SHAPES := preload("res://gather/shapes.gd")

var shapes := SHAPES.ALL
var cards := {
	chanterelle = {model = "Chanterelle", file = G, mass = 0.05, sound = "soft", solid = [{egg = Vector3(0.006, 0.054, -0.004), half = Vector3(0.036, 0.014, 0.034)}, {can = 0.0, to_y = 0.045, r = 0.011}], grips = [{ball = Vector3(0.004, 0.046, -0.002), r = 0.026}], food = true, goes_in = true, palm = 14.0},
	penny_bun = {model = "Penny_Bun", file = G, mass = 0.24, sound = "soft", solid = [{egg = Vector3(-0.004, 0.070, 0.002), half = Vector3(0.052, 0.026, 0.052)}, {can = 0.0, to_y = 0.052, r = 0.024}], grips = [{ball = Vector3(-0.004, 0.066, 0.002), r = 0.047}], food = true, goes_in = true, palm = 14.0},
	oyster_mushroom = {model = "Oyster_Mushroom", file = G, mass = 0.09, sound = "soft", solid = [{egg = Vector3(-0.004, 0.020, 0.032), half = Vector3(0.062, 0.020, 0.040)}, {egg = Vector3(0.0, 0.046, 0.026), half = Vector3(0.036, 0.020, 0.030)}], grips = [{ball = Vector3(0, 0.030, 0.020), r = 0.034}], food = true, goes_in = true, palm = 14.0},
	truffle = {model = "Truffle", file = G, mass = 0.13, sound = "soft", solid = [{egg = Vector3(0.004, 0.025, 0), half = Vector3(0.036, 0.025, 0.034)}], grips = [{ball = Vector3(0.004, 0.025, 0), r = 0.033}], food = true, goes_in = true, palm = 14.0},
	mint = {model = "Mint", file = G, mass = 0.02, sound = "soft", solid = [{box = Vector3(0, 0.030, -0.030), half = Vector3(0.040, 0.024, 0.044)}, {bar = Vector3(0, 0.014, 0.050), to = Vector3(0, 0.014, 0.010), r = 0.009}], grips = [{bar = Vector3(0, 0.015, 0.052), to = Vector3(0, 0.016, 0.026), r = 0.009, back = Vector3(0, 1, 0), diag = 60.0}], food = true, goes_in = true, palm = 14.0},
	thyme = {model = "Thyme", file = G, mass = 0.02, sound = "soft", solid = [{box = Vector3(0, 0.017, -0.020), half = Vector3(0.036, 0.016, 0.050)}, {bar = Vector3(0, 0.014, 0.060), to = Vector3(0, 0.014, 0.020), r = 0.009}], grips = [{bar = Vector3(0, 0.015, 0.058), to = Vector3(0, 0.016, 0.030), r = 0.010, back = Vector3(0, 1, 0), diag = 60.0}], food = true, goes_in = true, palm = 14.0},
	wild_garlic = {model = "Wild_Garlic", file = G, mass = 0.025, sound = "soft", solid = [{box = Vector3(0, 0.024, -0.050), half = Vector3(0.034, 0.020, 0.060)}, {bar = Vector3(0, 0.014, 0.070), to = Vector3(0, 0.014, 0.010), r = 0.009}], grips = [{bar = Vector3(0, 0.015, 0.068), to = Vector3(0, 0.016, 0.034), r = 0.010, back = Vector3(0, 1, 0), diag = 60.0}], food = true, goes_in = true, palm = 14.0},
	sumac = {own = "res://gather/forest_thing.gd", model = "Sumac", file = G, mass = 0.02, sound = "soft", solid = [{bar = Vector3(0, 0.020, 0), to = Vector3(0, 0.100, 0), r = 0.020}], grips = [{ball = Vector3(0, 0.046, 0), r = 0.024}], food = true, goes_in = true, palm = 14.0, lay = Vector3(0, 0, 78)},
	# the arm goes through it along Z
	trug = {own = "res://gather/trug.gd", model = "Trug", file = G, mass = 0.8, sound = "wicker", solid = [{box = Vector3(0, 0.070, 0), half = Vector3(0.125, 0.070, 0.175)}, {bar = Vector3(-0.142, 0.16, 0), to = Vector3(-0.115, 0.28, 0), r = 0.012}, {bar = Vector3(0.142, 0.16, 0), to = Vector3(0.115, 0.28, 0), r = 0.012}, {bar = Vector3(-0.10, 0.32, 0), to = Vector3(0, 0.372, 0), r = 0.012}, {bar = Vector3(0.10, 0.32, 0), to = Vector3(0, 0.372, 0), r = 0.012}],
		grips = [{bar = Vector3(0.036, 0.371, 0), to = Vector3(-0.036, 0.371, 0), r = 0.009, back = Vector3(0, 1, 0), diag = 0.0, any = true}]},
	sorrel = {model = "Sorrel", file = G, mass = 0.025, sound = "soft", solid = [{box = Vector3(0, 0.022, -0.068), half = Vector3(0.050, 0.018, 0.066)}, {bar = Vector3(0, 0.014, 0.066), to = Vector3(0, 0.014, 0.0), r = 0.009}], grips = [{bar = Vector3(0, 0.015, 0.064), to = Vector3(0, 0.016, 0.030), r = 0.009, back = Vector3(0, 1, 0), diag = 60.0}], food = true, goes_in = true, palm = 14.0},
}

## how they are drawn on the slate, seven by seven dots, see pantry/slate.gd
var chalk := {
	chanterelle = {picture = ["#..#..#", "#######", ".#####.", "..###..", "..##...", "..##...", "..#...."], colour = Color(0.90, 0.66, 0.26), order = 3.1},
	penny_bun = {picture = ["..###..", ".#####.", "#######", "#######", "..###..", ".#####.", ".#####."], colour = Color(0.70, 0.46, 0.26), order = 3.2},
	oyster_mushroom = {picture = [".####..", "######.", "#####..", "...####", ".######", "..####.", "......."], colour = Color(0.72, 0.68, 0.60), order = 3.3},
	truffle = {picture = ["..##...", ".#####.", "###.###", "#.####.", "####.##", ".##.##.", "..###.."], colour = Color(0.52, 0.42, 0.34), order = 3.4},
	wild_garlic = {picture = ["#.....#", "##...##", "##.#.##", ".##.##.", ".#####.", "..###..", "...#..."], colour = Color(0.52, 0.70, 0.36), order = 4.5},
	sorrel = {picture = ["...#...", "..###..", "..###..", ".#####.", ".#####.", "##.#.##", "...#..."], colour = Color(0.66, 0.70, 0.32), order = 4.6},
	mint = {picture = ["...#...", "..#.#..", ".##.##.", ".##.##.", ".##.##.", "..#.#..", "...#..."], colour = Color(0.46, 0.68, 0.48), order = 4.7},
	thyme = {picture = ["...#...", "..##...", "...##..", "..##...", "...##..", "..##...", "...#..."], colour = Color(0.60, 0.64, 0.44), order = 4.8},
	sumac = {picture = ["...#...", "..##...", "..###..", ".##.#..", ".#.###.", ".#####.", "...#..."], colour = Color(0.72, 0.26, 0.22), order = 4.9},
}
## and how they colour a soup, see liquid/brew.gd
var drinks := {
	chanterelle = {colour = Color(0.80, 0.55, 0.15), tint = 7.0, thick = 0.4, fat = 0.1, cloud = 0.7},
	penny_bun = {colour = Color(0.45, 0.29, 0.13), tint = 9.0, thick = 0.5, fat = 0.1, cloud = 0.9},
	oyster_mushroom = {colour = Color(0.58, 0.46, 0.30), tint = 6.0, thick = 0.5, fat = 0.1, cloud = 0.8},
	truffle = {colour = Color(0.48, 0.32, 0.17), tint = 7.0, thick = 0.3, fat = 0.3, cloud = 0.7},
	wild_garlic = {colour = Color(0.60, 0.58, 0.20), tint = 6.0, thick = 0.3, fat = 0.0, cloud = 0.5},
	sorrel = {colour = Color(0.60, 0.55, 0.17), tint = 8.0, thick = 0.8, fat = 0.0, cloud = 0.7},
	mint = {colour = Color(0.62, 0.58, 0.24), tint = 4.0, thick = 0.1, fat = 0.0, cloud = 0.3},
	thyme = {colour = Color(0.52, 0.45, 0.18), tint = 4.0, thick = 0.1, fat = 0.0, cloud = 0.3},
	sumac = {colour = Color(0.70, 0.26, 0.14), tint = 9.0, thick = 0.2, fat = 0.0, cloud = 0.5},
}

const DARK := Color(0.20, 0.11, 0.05)
var foods := {
	chanterelle = {axis = 1, hard = 0.0, skins = 0, snap = 1.0, glide = 1.2, saw = false, opens = 0.05, falls = 0.8, out = Color(0.80, 0.58, 0.22), juice = 0.10, density = 700.0, spray = 0.0, sound = "soft", browns = 0.45, dark = Color(0.36, 0.17, 0.05), light = Color(0.86, 0.56, 0.18), dots = 96.0, paint = "res://gather/chanterelle.png"},
	penny_bun = {axis = 1, hard = 0.002, skins = 0, snap = 1.0, glide = 1.0, saw = false, opens = 0.05, falls = 0.7, out = Color(0.42, 0.26, 0.12), juice = 0.08, density = 640.0, spray = 0.0, sound = "soft", browns = 0.6, dark = Color(0.24, 0.12, 0.05), light = Color(0.72, 0.50, 0.27), dots = 96.0, paint = "res://gather/penny_bun.png"},
	oyster_mushroom = {axis = 1, hard = 0.0, skins = 0, snap = 1.0, glide = 1.3, saw = false, opens = 0.05, falls = 0.6, out = Color(0.60, 0.50, 0.38), juice = 0.10, density = 640.0, spray = 0.0, sound = "soft", browns = 0.6, dark = Color(0.22, 0.13, 0.07), light = Color(0.76, 0.56, 0.32), paint = "res://gather/oyster_mushroom.png"},
	truffle = {axis = 1, hard = 0.004, skins = 0, snap = 0.8, glide = 0.7, saw = false, opens = 0.04, falls = 0.9, out = Color(0.50, 0.36, 0.22), juice = 0.05, density = 950.0, spray = 0.0, sound = "soft", browns = 0.4, dark = Color(0.26, 0.14, 0.07), light = Color(0.74, 0.55, 0.35), paint = "res://gather/truffle.png"},
	mint = {axis = 2, hard = 0.0, skins = 0, snap = 1.0, glide = 1.5, saw = false, opens = 0.02, falls = 0.3, out = Color(0.42, 0.56, 0.24), juice = 0.12, density = 1100.0, spray = 0.0, sound = "soft", browns = 0.5, dark = Color(0.10, 0.15, 0.05), light = Color(0.34, 0.42, 0.16), paint = "res://gather/mint.png"},
	thyme = {axis = 2, hard = 0.0, skins = 0, snap = 1.0, glide = 1.5, saw = false, opens = 0.02, falls = 0.3, out = Color(0.50, 0.50, 0.26), juice = 0.05, density = 700.0, spray = 0.0, sound = "soft", browns = 0.4, dark = Color(0.14, 0.14, 0.07), light = Color(0.44, 0.46, 0.26), paint = "res://gather/thyme.png"},
	wild_garlic = {axis = 2, hard = 0.0, skins = 0, snap = 1.0, glide = 1.5, saw = false, opens = 0.02, falls = 0.3, out = Color(0.44, 0.62, 0.22), juice = 0.15, density = 900.0, spray = 0.0, sound = "soft", browns = 0.4, dark = Color(0.10, 0.19, 0.05), light = Color(0.40, 0.52, 0.18), paint = "res://gather/wild_garlic.png"},
	sorrel = {axis = 2, hard = 0.0, skins = 0, snap = 1.0, glide = 1.5, saw = false, opens = 0.02, falls = 0.3, out = Color(0.52, 0.58, 0.20), juice = 0.12, density = 1000.0, spray = 0.0, sound = "soft", browns = 0.6, dark = Color(0.17, 0.17, 0.05), light = Color(0.48, 0.46, 0.17), paint = "res://gather/sorrel.png"},
}
