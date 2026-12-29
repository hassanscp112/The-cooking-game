extends RefCounted
## How the savanna is painted and lit. What each word means: game/lands/README.md. Its stuffs by number: STUFFS in tools/art/lands/savanna.py
## straw 0, redearth 1, dust 2, green 3, crackmud 4, granite 5, lichen 6, baobab 7, acacia 8, clay 9, deadwood 10, sand 11, litter 12, bush 13

const LOOK := {
	light = Vector2(1.06, 1.42),
	tiles = "res://assets/lands/savanna/tiles.png",
	grows = 1.15,
	mist_top = 34.0,
	near = 0.80,
	near_sun = 0.50,
	wind = Vector4(0.50, 0.0010, 0.0036, 0.0014),
	sky = {climbs = 0.85, far_rock = Vector3(0.34, 0.33, 0.36), far_snow = Vector3(0.40, 0.38, 0.38)},
	paints = {
		near = {shader = "ground", maps = "near", mirrored = true, which = [0, 1, 3, 4, 11, 1], tint = [1.0, Vector3(1.0, 0.92, 0.84), Vector3(0.90, 0.98, 0.78), Vector3(0.86, 0.80, 0.74), 1.0, 0.9], steep = Vector2(0.66, 0.54)},
		far = {shader = "ground", maps = "far", mirrored = true, which = [0, 13, 1, 3, 5, 5], tint = [1.0, 1.0, Vector3(1.05, 0.92, 0.80), Vector3(0.70, 0.80, 0.58), Vector3(0.92, 0.82, 0.74), Vector3(0.92, 0.80, 0.70)], steep = Vector2(0.62, 0.50), ragged = 2.0},
		granite = {shader = "rock", tall = 24.0, planted = 1.0, mirrored = true, which = [5, 6, 0], tint = [1.0, Vector3(0.80, 0.78, 0.76), 1.0], flat_ = 0.25},
		boulder = {shader = "rock", planted = 1.0, which = [5, 6, 0], tint = [Vector3(0.95, 0.93, 0.90), Vector3(0.80, 0.78, 0.76), 1.0], flat_ = 0.3},
		clay = {shader = "rock", planted = 1.0, which = [9, 1, 0], tint = [Vector3(1.05, 0.88, 0.76), 1.0, 1.0], flat_ = 0.3},
		deadwood = {shader = "rock", planted = 1.0, which = [10, 0, 0], tint = [1.0, 1.0, 1.0], flat_ = 0.2},
		baobab = {shader = "rock", planted = 1.0, which = [7, 1, 0], tint = [1.0, 0.85, 1.0], flat_ = 0.2},
		bark = {shader = "rock", planted = 1.0, wrapped = 1.0, mirrored = true, which = [8, 0, 0], tint = [1.0, 1.0, 1.0], flat_ = 0.0},
		leaves = {shader = "plant", picture = "plants.png", mirrored = true, sway = 0.10, tint = Vector3(0.92, 0.98, 0.96), other = Vector3(1.04, 1.0, 0.86), lives = 0.55},
		twigs = {shader = "plant", picture = "plants.png", sway = 0.03, lives = 0.3},
		bushes = {shader = "plant", picture = "plants.png", sway = 0.08, gone = 120.0, tint = Vector3(1.0, 1.0, 0.95), other = Vector3(1.12, 1.0, 0.82), lives = 0.6},
		low = {shader = "plant", picture = "plants.png", sway = 0.12, gone = 60.0, other = Vector3(1.1, 0.96, 0.82), lives = 0.8},
		straw = {shader = "res://lands/savanna/straw.gdshader", gold = Vector3(0.86, 0.85, 0.80)},
		water = {shader = "water", deep = Vector3(0.10, 0.10, 0.075), shoal = Vector3(0.24, 0.20, 0.14), waves = 0.012, bed = 4.0, bed_tint = Vector3(0.62, 0.56, 0.48)},
		far_trees = {shader = "sprite", picture = "trees.png", mirrored = true, first = Vector3(0.150, 0.125, 0.100), third = Vector3(0.165, 0.135, 0.100), second = Vector3(0.350, 0.360, 0.185)},
		far_baobabs = {shader = "sprite", picture = "trees.png", first = Vector3(0.33, 0.275, 0.245), third = Vector3(0.35, 0.29, 0.25), second = Vector3(0.40, 0.40, 0.24)},
	},
	hours = [
		{at = 0.0, air = Vector3(0.095, 0.125, 0.165), glow = Vector3(0.03, 0.05, 0.07), top = Vector3(0.020, 0.036, 0.070), cloud = Vector3(0.14, 0.18, 0.23), under = Vector3(0.06, 0.085, 0.12), up = Vector3(0.21, 0.29, 0.37), down = Vector3(0.12, 0.14, 0.16), sun = Vector3(0.28, 0.38, 0.48), stars = 1.0, far = 1900.0, mist = 0.15},
		{at = 5.2, air = Vector3(0.17, 0.19, 0.23), glow = Vector3(0.07, 0.05, 0.05), top = Vector3(0.05, 0.075, 0.13), cloud = Vector3(0.22, 0.24, 0.30), under = Vector3(0.11, 0.13, 0.17), up = Vector3(0.25, 0.33, 0.39), down = Vector3(0.14, 0.16, 0.17), sun = Vector3(0.20, 0.28, 0.36), stars = 0.6, far = 1500.0, mist = 0.40},
		{at = 6.6, air = Vector3(0.62, 0.50, 0.42), glow = Vector3(0.36, 0.17, 0.06), top = Vector3(0.28, 0.33, 0.42), cloud = Vector3(0.90, 0.64, 0.50), under = Vector3(0.44, 0.39, 0.42), up = Vector3(0.50, 0.52, 0.55), down = Vector3(0.28, 0.25, 0.21), sun = Vector3(1.05, 0.56, 0.28), stars = 0.0, far = 1050.0, mist = 0.50},
		{at = 9.0, air = Vector3(0.66, 0.62, 0.54), glow = Vector3(0.20, 0.14, 0.06), top = Vector3(0.28, 0.39, 0.49), cloud = Vector3(0.90, 0.83, 0.73), under = Vector3(0.52, 0.51, 0.51), up = Vector3(0.60, 0.65, 0.65), down = Vector3(0.36, 0.33, 0.25), sun = Vector3(1.00, 0.80, 0.55), stars = 0.0, far = 1500.0, mist = 0.22},
		{at = 13.0, air = Vector3(0.64, 0.64, 0.59), glow = Vector3(0.10, 0.09, 0.05), top = Vector3(0.26, 0.40, 0.52), cloud = Vector3(0.90, 0.87, 0.80), under = Vector3(0.55, 0.55, 0.55), up = Vector3(0.64, 0.70, 0.70), down = Vector3(0.40, 0.37, 0.28), sun = Vector3(1.00, 0.84, 0.58), stars = 0.0, far = 1900.0, mist = 0.10},
		{at = 16.0, air = Vector3(0.67, 0.61, 0.50), glow = Vector3(0.22, 0.15, 0.06), top = Vector3(0.28, 0.38, 0.47), cloud = Vector3(0.94, 0.82, 0.64), under = Vector3(0.52, 0.49, 0.47), up = Vector3(0.58, 0.62, 0.60), down = Vector3(0.38, 0.34, 0.24), sun = Vector3(1.08, 0.84, 0.54), stars = 0.0, far = 1500.0, mist = 0.14},
		{at = 18.0, air = Vector3(0.66, 0.49, 0.34), glow = Vector3(0.38, 0.19, 0.05), top = Vector3(0.28, 0.32, 0.39), cloud = Vector3(0.96, 0.66, 0.42), under = Vector3(0.46, 0.38, 0.38), up = Vector3(0.48, 0.49, 0.48), down = Vector3(0.32, 0.26, 0.18), sun = Vector3(1.20, 0.70, 0.34), stars = 0.0, far = 1150.0, mist = 0.24},
		{at = 19.2, air = Vector3(0.44, 0.32, 0.30), glow = Vector3(0.40, 0.15, 0.04), top = Vector3(0.17, 0.19, 0.28), cloud = Vector3(0.74, 0.42, 0.32), under = Vector3(0.27, 0.24, 0.30), up = Vector3(0.36, 0.38, 0.43), down = Vector3(0.22, 0.20, 0.18), sun = Vector3(0.74, 0.30, 0.13), stars = 0.05, far = 1100.0, mist = 0.32},
		{at = 21.2, air = Vector3(0.11, 0.14, 0.18), glow = Vector3(0.03, 0.05, 0.07), top = Vector3(0.024, 0.044, 0.080), cloud = Vector3(0.15, 0.19, 0.24), under = Vector3(0.065, 0.09, 0.13), up = Vector3(0.23, 0.31, 0.38), down = Vector3(0.13, 0.15, 0.17), sun = Vector3(0.28, 0.38, 0.48), stars = 0.95, far = 1800.0, mist = 0.18},
	],
}
