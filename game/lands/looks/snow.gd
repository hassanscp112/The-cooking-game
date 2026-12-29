extends RefCounted
## How the snow land is painted and lit. What each word means: game/lands/README.md

const LOOK := {
	light = Vector2(1.14, 1.72),                          # of the whole table below: the sky's, the sun's
	carries = true,                                       # one walks on its water
	grows = 1.25,
	mist_top = 26.0,
	near = 0.80,
	near_sun = 0.50,
	wind = Vector4(0.35, 0.0011, 0.0022, 0.0009),
	sky = {climbs = 0.75, far_rock = Vector3(0.30, 0.33, 0.40), far_snow = Vector3(0.80, 0.86, 0.95), lights = Vector4(1.0, 0.15, -0.988, 0.0)},
	paints = {
		near = {shader = "ground", maps = "near", which = [0, 1, 1, 2, 4, 2], tint = [Vector3(0.92, 0.95, 1.0), Vector3(0.72, 0.79, 0.91), Vector3(0.46, 0.54, 0.69), 1.0, 1.0, Vector3(0.9, 0.94, 1.0)], steep = Vector2(0.62, 0.50), sparkle = 0.55},
		far = {shader = "ground", maps = "far", mirrored = true, which = [0, 1, 22, 2, 4, 4], tint = [Vector3(0.92, 0.95, 1.0), Vector3(0.88, 0.92, 1.0), Vector3(0.52, 0.64, 0.72), 1.0, Vector3(0.62, 0.68, 0.80), Vector3(0.62, 0.68, 0.80)], steep = Vector2(0.52, 0.42), ragged = 2.0},
		spruce = {shader = "rock", planted = 1.0, which = [5, 0, 0], tint = [Vector3(0.42, 0.52, 0.48), Vector3(0.93, 0.96, 1.0), 1.0], sparkle = 0.35, flat_ = 0.15},
		twigs = {shader = "plant", picture = "plants.png", sway = 0.02, tint = Vector3(0.95, 1.0, 1.0), other = Vector3(0.75, 0.86, 0.90), lives = 0.3},
		dry = {shader = "plant", picture = "plants.png", sway = 0.10, gone = 60.0, lives = 0.8},
		boulder = {shader = "rock", planted = 1.0, which = [3, 0, 0], tint = [Vector3(0.80, 0.83, 0.90), Vector3(0.93, 0.96, 1.0), 1.0], sparkle = 0.35, flat_ = 0.3},
		birch = {shader = "rock", tall = 24.0, which = [20, 0, 0], tint = [Vector3(0.66, 0.62, 0.62), Vector3(0.93, 0.96, 1.0), 1.0], sparkle = 0.35, flat_ = 0.1},
		crag = {shader = "rock", tall = 24.0, which = [10, 0, 2], tint = [Vector3(0.74, 0.62, 0.54), Vector3(0.93, 0.96, 1.0), Vector3(0.58, 0.74, 0.80)], sparkle = 0.35, flat_ = 0.45, layered = 0.35, mirrored = true},
		icicle = {shader = "res://lands/snow/ice.gdshader", mirrored = true},
		flakes = {shader = "res://lands/snow/flakes.gdshader"},
		veil = {shader = "res://lands/snow/flag.gdshader"},
		frost = {shader = "plant", picture = "plants.png", sway = 0.05, tint = Vector3(1.0, 1.0, 1.05), lives = 0.8},
		print = {shader = "rock", planted = 1.0, which = [0, 0, 0], tint = [Vector3(0.44, 0.54, 0.74), 1.0, 1.0], flat_ = 0.0},
		slab = {shader = "rock", which = [2, 0, 0], tint = [Vector3(0.42, 0.72, 0.78), Vector3(0.90, 0.95, 1.0), 1.0], flat_ = 1.0, sparkle = 0.3},
		ice = {shader = "water", ice = 1.0, deep = Vector3(0.030, 0.105, 0.135), shoal = Vector3(0.12, 0.27, 0.31), waves = 0.02},
		far_trees = {shader = "sprite", picture = "trees.png", mirrored = true, first = Vector3(0.105, 0.145, 0.135), third = Vector3(0.14, 0.18, 0.165), second = Vector3(0.72, 0.78, 0.86), calm = Vector3(0.16, 160.0, 620.0)},
	},
	hours = [
		{at = 0.0, air = Vector3(0.085, 0.125, 0.185), glow = Vector3(0.03, 0.05, 0.07), top = Vector3(0.020, 0.038, 0.075), cloud = Vector3(0.13, 0.18, 0.25), under = Vector3(0.06, 0.09, 0.14), up = Vector3(0.19, 0.28, 0.40), down = Vector3(0.13, 0.18, 0.27), sun = Vector3(0.22, 0.31, 0.42), stars = 1.0, far = 3450.0, mist = 0.10},
		{at = 5.2, air = Vector3(0.12, 0.16, 0.23), glow = Vector3(0.05, 0.05, 0.06), top = Vector3(0.035, 0.06, 0.11), cloud = Vector3(0.17, 0.21, 0.29), under = Vector3(0.08, 0.11, 0.17), up = Vector3(0.21, 0.30, 0.42), down = Vector3(0.14, 0.19, 0.28), sun = Vector3(0.20, 0.28, 0.38), stars = 0.8, far = 3150.0, mist = 0.25},
		{at = 6.4, air = Vector3(0.50, 0.46, 0.54), glow = Vector3(0.34, 0.15, 0.07), top = Vector3(0.20, 0.27, 0.41), cloud = Vector3(0.82, 0.58, 0.55), under = Vector3(0.36, 0.35, 0.45), up = Vector3(0.38, 0.45, 0.60), down = Vector3(0.28, 0.30, 0.39), sun = Vector3(0.85, 0.42, 0.24), stars = 0.0, far = 2550.0, mist = 0.55},
		{at = 7.6, air = Vector3(0.62, 0.60, 0.65), glow = Vector3(0.30, 0.17, 0.08), top = Vector3(0.27, 0.37, 0.52), cloud = Vector3(0.92, 0.76, 0.69), under = Vector3(0.46, 0.47, 0.56), up = Vector3(0.44, 0.53, 0.68), down = Vector3(0.33, 0.37, 0.46), sun = Vector3(0.88, 0.58, 0.37), stars = 0.0, far = 2850.0, mist = 0.40},
		{at = 10.0, air = Vector3(0.62, 0.68, 0.74), glow = Vector3(0.14, 0.11, 0.07), top = Vector3(0.26, 0.40, 0.56), cloud = Vector3(0.88, 0.87, 0.85), under = Vector3(0.52, 0.56, 0.63), up = Vector3(0.48, 0.58, 0.71), down = Vector3(0.36, 0.42, 0.50), sun = Vector3(0.60, 0.50, 0.39), stars = 0.0, far = 4050.0, mist = 0.12},
		{at = 13.0, air = Vector3(0.61, 0.68, 0.75), glow = Vector3(0.09, 0.08, 0.06), top = Vector3(0.24, 0.39, 0.56), cloud = Vector3(0.88, 0.88, 0.87), under = Vector3(0.54, 0.58, 0.65), up = Vector3(0.48, 0.58, 0.70), down = Vector3(0.37, 0.43, 0.51), sun = Vector3(0.56, 0.48, 0.38), stars = 0.0, far = 4350.0, mist = 0.05},
		{at = 16.0, air = Vector3(0.61, 0.63, 0.68), glow = Vector3(0.19, 0.13, 0.06), top = Vector3(0.25, 0.37, 0.53), cloud = Vector3(0.91, 0.83, 0.74), under = Vector3(0.50, 0.52, 0.60), up = Vector3(0.45, 0.54, 0.67), down = Vector3(0.35, 0.39, 0.47), sun = Vector3(0.80, 0.62, 0.43), stars = 0.0, far = 3900.0, mist = 0.08},
		{at = 18.0, air = Vector3(0.56, 0.49, 0.53), glow = Vector3(0.36, 0.17, 0.06), top = Vector3(0.22, 0.30, 0.45), cloud = Vector3(0.93, 0.65, 0.51), under = Vector3(0.41, 0.39, 0.49), up = Vector3(0.38, 0.45, 0.60), down = Vector3(0.29, 0.31, 0.40), sun = Vector3(0.98, 0.52, 0.27), stars = 0.0, far = 3300.0, mist = 0.18},
		{at = 19.1, air = Vector3(0.38, 0.35, 0.44), glow = Vector3(0.36, 0.14, 0.05), top = Vector3(0.13, 0.19, 0.32), cloud = Vector3(0.70, 0.42, 0.41), under = Vector3(0.24, 0.26, 0.37), up = Vector3(0.30, 0.37, 0.52), down = Vector3(0.22, 0.25, 0.34), sun = Vector3(0.65, 0.27, 0.16), stars = 0.05, far = 3000.0, mist = 0.25},
		{at = 20.2, air = Vector3(0.18, 0.22, 0.31), glow = Vector3(0.08, 0.05, 0.05), top = Vector3(0.055, 0.09, 0.165), cloud = Vector3(0.24, 0.27, 0.36), under = Vector3(0.12, 0.15, 0.22), up = Vector3(0.24, 0.32, 0.45), down = Vector3(0.17, 0.21, 0.30), sun = Vector3(0.12, 0.17, 0.22), stars = 0.5, far = 3150.0, mist = 0.16},
		{at = 21.5, air = Vector3(0.095, 0.135, 0.20), glow = Vector3(0.03, 0.05, 0.07), top = Vector3(0.022, 0.042, 0.082), cloud = Vector3(0.14, 0.19, 0.26), under = Vector3(0.065, 0.095, 0.145), up = Vector3(0.20, 0.29, 0.41), down = Vector3(0.14, 0.19, 0.28), sun = Vector3(0.22, 0.31, 0.42), stars = 1.0, far = 3450.0, mist = 0.10},
	],
}
