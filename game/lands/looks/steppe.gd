extends RefCounted
## How the wide steppe is painted and lit. What each word means: game/lands/README.md, and for its own shaders game/lands/steppe/

const TURF := [
	Vector3(0.72, 0.73, 0.64),                            # turf
	Vector3(0.72, 0.69, 0.64),                            # bare earth, the way
	Vector3(0.80, 0.82, 0.68),                            # green turf
	Vector3(0.88, 0.87, 0.80),                            # feather grass: the same turf, paler
	Vector3(0.72, 0.73, 0.70),                            # gravel
	Vector3(0.66, 0.66, 0.70),                            # black lava
	Vector3(0.80, 0.66, 0.56),                            # red earth
	Vector3(1.0, 1.0, 1.0),                               # larches from far away
	Vector3(0.76, 0.76, 0.74),                            # river pebbles
	Vector3(0.62, 0.60, 0.58),                            # what is steep
]
const BENT := Vector3(1.24, 1.24, 1.20)
const LOOK := {
	light = Vector2(1.0, 1.35),
	grows = 1.25,
	mist_top = 14.0,
	near = 0.80,
	near_sun = 0.52,
	wind = Vector4(0.50, 0.00021, -0.0030, -0.0015),
	tiles = "res://assets/lands/steppe/tiles.png",
	sky = {climbs = 0.85, far_rock = Vector3(0.30, 0.34, 0.40), far_snow = Vector3(0.80, 0.86, 0.92)},
	paints = {
		near = {shader = "res://lands/steppe/ground.gdshader", maps = "near", which = [11, 1, 2, 11, 3, 4, 5, 10, 6, 4], tint = TURF, bent_tint = BENT, steep = Vector2(0.66, 0.54)},
		far = {shader = "res://lands/steppe/ground.gdshader", maps = "far", mirrored = true, which = [11, 1, 2, 11, 3, 4, 5, 10, 6, 4], tint = TURF, bent_tint = BENT, steep = Vector2(0.70, 0.58)},
		grass = {shader = "res://lands/steppe/grass.gdshader", picture = "grass.png", maps = "near", turf = Vector3(0.70, 0.74, 0.74), green = Vector3(0.72, 0.76, 0.70), silver = Vector3(0.58, 0.59, 0.53), bent_tint = BENT},
		storm = {shader = "res://lands/steppe/storm.gdshader"},
		tumble = {shader = "res://lands/steppe/tumble.gdshader", picture = "tumble.png", tint = Vector3(0.80, 0.80, 0.78)},
		seeds = {shader = "res://lands/steppe/seeds.gdshader", tint = Vector3(0.86, 0.82, 0.70)},
		river = {shader = "water", deep = Vector3(0.045, 0.095, 0.110), shoal = Vector3(0.18, 0.22, 0.19), waves = 0.03, runs = Vector2(0.9, -0.3), bed = 6.0, bed_tint = Vector3(0.62, 0.62, 0.58)},
		granite = {shader = "rock", planted = 1.0, which = [7, 8, 0], tint = [Vector3(0.76, 0.73, 0.70), Vector3(0.76, 0.70, 0.56), Vector3(0.72, 0.73, 0.64)], flat_ = 0.35},
		bark = {shader = "rock", planted = 1.0, wrapped = 1.0, which = [9, 9, 9], tint = [Vector3(0.70, 0.66, 0.62), 1.0, 1.0], flat_ = 0.15},
		larches = {shader = "sprite", picture = "trees.png", cells = Vector2(4, 1), first = Vector3(0.080, 0.100, 0.044), third = Vector3(0.105, 0.120, 0.050), second = Vector3(0.16, 0.18, 0.08), mirrored = true},
		leaves = {shader = "plant", picture = "plants.png", sway = 0.16, tint = Vector3(0.95, 0.98, 0.84), other = Vector3(1.06, 1.00, 0.74), lives = 0.8},
		bush = {shader = "res://lands/steppe/bush.gdshader", picture = "plants.png", sway = 0.10, gone = 220.0, tint = Vector3(0.96, 0.98, 0.86), other = Vector3(1.04, 0.96, 0.78), lives = 0.7},
	},
	hours = [
		{at = 0.0, air = Vector3(0.080, 0.118, 0.165), glow = Vector3(0.03, 0.05, 0.07), top = Vector3(0.018, 0.034, 0.066), cloud = Vector3(0.12, 0.17, 0.23), under = Vector3(0.055, 0.085, 0.12), up = Vector3(0.20, 0.29, 0.38), down = Vector3(0.12, 0.15, 0.18), sun = Vector3(0.28, 0.39, 0.50), stars = 1.0, far = 3000.0, mist = 0.15},
		{at = 5.2, air = Vector3(0.145, 0.185, 0.235), glow = Vector3(0.05, 0.05, 0.06), top = Vector3(0.045, 0.075, 0.13), cloud = Vector3(0.20, 0.24, 0.30), under = Vector3(0.10, 0.13, 0.17), up = Vector3(0.35, 0.44, 0.53), down = Vector3(0.20, 0.23, 0.25), sun = Vector3(0.20, 0.29, 0.38), stars = 0.6, far = 2600.0, mist = 0.50},
		{at = 6.6, air = Vector3(0.56, 0.50, 0.46), glow = Vector3(0.36, 0.18, 0.07), top = Vector3(0.22, 0.30, 0.42), cloud = Vector3(0.86, 0.63, 0.52), under = Vector3(0.40, 0.38, 0.43), up = Vector3(0.48, 0.53, 0.60), down = Vector3(0.28, 0.27, 0.22), sun = Vector3(1.05, 0.58, 0.30), stars = 0.0, far = 2300.0, mist = 0.75},
		{at = 9.0, air = Vector3(0.57, 0.62, 0.65), glow = Vector3(0.20, 0.15, 0.08), top = Vector3(0.21, 0.35, 0.51), cloud = Vector3(0.90, 0.86, 0.79), under = Vector3(0.46, 0.50, 0.56), up = Vector3(0.58, 0.66, 0.72), down = Vector3(0.36, 0.36, 0.27), sun = Vector3(1.02, 0.86, 0.62), stars = 0.0, far = 3600.0, mist = 0.22},
		{at = 13.0, air = Vector3(0.55, 0.63, 0.68), glow = Vector3(0.10, 0.09, 0.06), top = Vector3(0.18, 0.34, 0.52), cloud = Vector3(0.92, 0.91, 0.87), under = Vector3(0.48, 0.53, 0.60), up = Vector3(0.60, 0.70, 0.76), down = Vector3(0.40, 0.40, 0.29), sun = Vector3(0.98, 0.88, 0.69), stars = 0.0, far = 4300.0, mist = 0.04},
		{at = 16.0, air = Vector3(0.59, 0.61, 0.60), glow = Vector3(0.22, 0.16, 0.07), top = Vector3(0.20, 0.33, 0.48), cloud = Vector3(0.95, 0.86, 0.71), under = Vector3(0.46, 0.49, 0.54), up = Vector3(0.56, 0.63, 0.67), down = Vector3(0.38, 0.36, 0.25), sun = Vector3(1.12, 0.89, 0.58), stars = 0.0, far = 3900.0, mist = 0.05},
		{at = 18.0, air = Vector3(0.59, 0.49, 0.41), glow = Vector3(0.40, 0.21, 0.06), top = Vector3(0.20, 0.28, 0.41), cloud = Vector3(0.96, 0.68, 0.46), under = Vector3(0.42, 0.38, 0.42), up = Vector3(0.49, 0.54, 0.60), down = Vector3(0.33, 0.30, 0.22), sun = Vector3(1.28, 0.78, 0.36), stars = 0.0, far = 3300.0, mist = 0.15},
		{at = 19.2, air = Vector3(0.40, 0.35, 0.37), glow = Vector3(0.42, 0.17, 0.05), top = Vector3(0.12, 0.18, 0.30), cloud = Vector3(0.74, 0.43, 0.35), under = Vector3(0.24, 0.25, 0.33), up = Vector3(0.47, 0.53, 0.61), down = Vector3(0.30, 0.29, 0.25), sun = Vector3(0.74, 0.31, 0.15), stars = 0.05, far = 2900.0, mist = 0.28},
		{at = 20.3, air = Vector3(0.19, 0.22, 0.29), glow = Vector3(0.10, 0.06, 0.05), top = Vector3(0.050, 0.085, 0.16), cloud = Vector3(0.24, 0.26, 0.34), under = Vector3(0.11, 0.14, 0.20), up = Vector3(0.38, 0.47, 0.58), down = Vector3(0.22, 0.24, 0.26), sun = Vector3(0.15, 0.20, 0.25), stars = 0.5, far = 2900.0, mist = 0.22},
		{at = 21.5, air = Vector3(0.092, 0.135, 0.185), glow = Vector3(0.03, 0.05, 0.07), top = Vector3(0.022, 0.042, 0.080), cloud = Vector3(0.13, 0.18, 0.24), under = Vector3(0.06, 0.09, 0.13), up = Vector3(0.22, 0.31, 0.40), down = Vector3(0.13, 0.16, 0.19), sun = Vector3(0.28, 0.39, 0.50), stars = 1.0, far = 3000.0, mist = 0.18},
	],
}
