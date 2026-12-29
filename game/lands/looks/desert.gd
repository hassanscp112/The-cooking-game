extends RefCounted
## How the desert is painted and lit. What each word means: game/lands/README.md
## Its own stuffs (tools/art/lands/desert_tiles.py): sand 0, palesand 1, hamada 2, grit 3, mud 4, stone 5, dark 6, smooth 7, pits 8, cap 9, rubble 10, bark 11, wet 12, green 13, palm 14

const SAND := Vector3(0.74, 0.84, 0.98)
const LOOK := {
	tiles = "res://assets/lands/desert/tiles.png",
	light = Vector2(1.12, 1.75),
	grows = 1.15,
	mist_top = 40.0,
	near = 0.80,
	near_sun = 0.50,
	wind = Vector4(0.0, 0.0011, 0.0022, 0.0009),
	sky = {climbs = 0.75, far_rock = Vector3(0.36, 0.26, 0.27), far_snow = Vector3(0.62, 0.46, 0.42), lights = Vector4(0.0, 0.15, -0.988, 0.0)},
	paints = {
		near = {shader = "res://lands/desert/sand.gdshader", maps = "near", which = [0, 2, 4, 1, 3, 10], tint = [SAND, Vector3(1.0, 0.95, 0.98), Vector3(0.90, 0.84, 0.86), Vector3(0.88, 0.82, 0.88), Vector3(0.84, 0.98, 1.10), 1.0], steep = Vector2(0.42, 0.30), ripples = 0.17, snakes = 0.8},
		far = {shader = "res://lands/desert/sand.gdshader", maps = "far", which = [0, 2, 4, 1, 3, 10], tint = [SAND, Vector3(1.0, 0.95, 0.98), 1.0, Vector3(0.88, 0.82, 0.88), Vector3(0.84, 0.98, 1.10), 1.0], steep = Vector2(0.42, 0.30), ragged = 2.0},
		rock = {shader = "res://lands/desert/sandstone.gdshader", which = [5, 6, 9, 0, 8], tint = [Vector3(0.66, 0.74, 0.84), Vector3(0.70, 0.78, 0.88), Vector3(0.74, 0.70, 0.74), SAND, 1.0], reliefs = "wax.png", wax = 40.0, waxed = 0.8, banded = 0.8},
		tower = {shader = "res://lands/desert/sandstone.gdshader", which = [5, 6, 9, 0, 8], tint = [Vector3(0.66, 0.74, 0.84), Vector3(0.70, 0.78, 0.88), Vector3(0.74, 0.70, 0.74), SAND, 1.0], reliefs = "wax.png", wax = 160.0, waxed = 0.6},
		low = {shader = "res://lands/desert/sandstone.gdshader", which = [5, 6, 9, 0, 8], tint = [Vector3(0.66, 0.74, 0.84), Vector3(0.70, 0.78, 0.88), Vector3(0.74, 0.70, 0.74), SAND, 1.0], reliefs = "wax.png", wax = 22.0, waxed = 0.7, skin = 0.55, banded = 0.7},
		plume = {shader = "res://lands/desert/plume.gdshader"},
		pool = {shader = "res://lands/desert/pool.gdshader"},
		wood = {shader = "rock", planted = 1.0, wrapped = 1.0, which = [11, 0, 0], tint = [Vector3(1.35, 1.22, 1.12), 1.0, 1.0], flat_ = 0.0},
		bone = {shader = "rock", planted = 1.0, wrapped = 1.0, which = [11, 0, 0], tint = [Vector3(1.75, 1.62, 1.50), 1.0, 1.0], flat_ = 0.0},
		palmwood = {shader = "rock", planted = 1.0, wrapped = 1.0, which = [14, 0, 0], tint = [Vector3(0.92, 0.90, 0.90), 1.0, 1.0], flat_ = 0.0},
		twigs = {shader = "plant", picture = "plants.png", sway = 0.05, tint = Vector3(0.88, 0.94, 0.92), other = Vector3(1.0, 0.95, 0.88), lives = 0.45},
		fronds = {shader = "plant", picture = "plants.png", sway = 0.16, tint = Vector3(0.96, 0.98, 0.90), other = Vector3(1.04, 0.98, 0.82), lives = 0.6},
		grass = {shader = "plant", picture = "plants.png", sway = 0.10, gone = 44.0, tint = Vector3(1.0, 0.97, 0.92), other = Vector3(1.05, 0.95, 0.84), lives = 0.6},
		vine = {shader = "plant", picture = "plants.png", sway = 0.0, tint = Vector3(0.92, 0.95, 0.88), lives = 0.1},
		far_plants = {shader = "sprite", picture = "far_plants.png", first = Vector3(0.130, 0.125, 0.090), third = Vector3(0.170, 0.145, 0.105), second = Vector3(0.400, 0.380, 0.280)},
		block = {shader = "rock", planted = 1.0, which = [5, 9, 0], tint = [Vector3(0.70, 0.72, 0.80), Vector3(0.72, 0.64, 0.66), SAND], flat_ = 0.25},
		pebble = {shader = "rock", planted = 1.0, which = [6, 9, 0], tint = [Vector3(0.80, 0.86, 0.95), 1.0, 1.0], flat_ = 0.6},
		gourd = {shader = "rock", planted = 1.0, wrapped = 1.0, which = [1, 0, 0], tint = [Vector3(0.98, 1.02, 0.52), 1.0, 1.0], flat_ = 0.0},
	},
	hours = [
		{at = 0.0, air = Vector3(0.085, 0.105, 0.175), glow = Vector3(0.03, 0.04, 0.06), top = Vector3(0.018, 0.030, 0.068), cloud = Vector3(0.13, 0.16, 0.24), under = Vector3(0.06, 0.08, 0.13), up = Vector3(0.19, 0.25, 0.39), down = Vector3(0.14, 0.15, 0.22), sun = Vector3(0.22, 0.29, 0.40), stars = 1.0, far = 3600.0, mist = 0.0},
		{at = 5.2, air = Vector3(0.17, 0.16, 0.23), glow = Vector3(0.07, 0.05, 0.05), top = Vector3(0.035, 0.055, 0.11), cloud = Vector3(0.17, 0.19, 0.27), under = Vector3(0.08, 0.10, 0.16), up = Vector3(0.22, 0.27, 0.40), down = Vector3(0.16, 0.17, 0.24), sun = Vector3(0.18, 0.24, 0.34), stars = 0.8, far = 3200.0, mist = 0.05},
		{at = 6.4, air = Vector3(0.60, 0.47, 0.48), glow = Vector3(0.32, 0.15, 0.06), top = Vector3(0.23, 0.27, 0.39), cloud = Vector3(0.84, 0.60, 0.53), under = Vector3(0.40, 0.34, 0.41), up = Vector3(0.42, 0.42, 0.54), down = Vector3(0.36, 0.28, 0.29), sun = Vector3(0.82, 0.42, 0.24), stars = 0.0, far = 2300.0, mist = 0.18},
		{at = 7.6, air = Vector3(0.70, 0.60, 0.56), glow = Vector3(0.26, 0.15, 0.07), top = Vector3(0.28, 0.37, 0.50), cloud = Vector3(0.92, 0.77, 0.67), under = Vector3(0.52, 0.47, 0.51), up = Vector3(0.47, 0.50, 0.60), down = Vector3(0.42, 0.34, 0.33), sun = Vector3(0.90, 0.62, 0.41), stars = 0.0, far = 2500.0, mist = 0.12},
		{at = 10.0, air = Vector3(0.70, 0.67, 0.65), glow = Vector3(0.14, 0.10, 0.06), top = Vector3(0.26, 0.40, 0.55), cloud = Vector3(0.88, 0.85, 0.80), under = Vector3(0.58, 0.57, 0.59), up = Vector3(0.50, 0.55, 0.63), down = Vector3(0.46, 0.38, 0.35), sun = Vector3(0.64, 0.54, 0.43), stars = 0.0, far = 3000.0, mist = 0.04},
		{at = 13.0, air = Vector3(0.71, 0.69, 0.66), glow = Vector3(0.09, 0.07, 0.05), top = Vector3(0.25, 0.40, 0.55), cloud = Vector3(0.88, 0.86, 0.82), under = Vector3(0.60, 0.59, 0.60), up = Vector3(0.47, 0.50, 0.57), down = Vector3(0.44, 0.37, 0.34), sun = Vector3(0.56, 0.49, 0.41), stars = 0.0, far = 3000.0, mist = 0.0},
		{at = 16.0, air = Vector3(0.70, 0.63, 0.58), glow = Vector3(0.19, 0.12, 0.05), top = Vector3(0.26, 0.38, 0.52), cloud = Vector3(0.91, 0.81, 0.69), under = Vector3(0.56, 0.51, 0.52), up = Vector3(0.48, 0.51, 0.60), down = Vector3(0.45, 0.36, 0.32), sun = Vector3(0.80, 0.63, 0.46), stars = 0.0, far = 2800.0, mist = 0.0},
		{at = 18.0, air = Vector3(0.66, 0.49, 0.44), glow = Vector3(0.36, 0.18, 0.06), top = Vector3(0.24, 0.30, 0.42), cloud = Vector3(0.93, 0.64, 0.47), under = Vector3(0.47, 0.38, 0.42), up = Vector3(0.42, 0.42, 0.52), down = Vector3(0.38, 0.28, 0.27), sun = Vector3(0.95, 0.58, 0.36), stars = 0.0, far = 2400.0, mist = 0.06},
		{at = 19.1, air = Vector3(0.46, 0.33, 0.38), glow = Vector3(0.36, 0.14, 0.04), top = Vector3(0.15, 0.18, 0.31), cloud = Vector3(0.72, 0.42, 0.37), under = Vector3(0.29, 0.25, 0.34), up = Vector3(0.33, 0.33, 0.46), down = Vector3(0.28, 0.22, 0.26), sun = Vector3(0.65, 0.27, 0.15), stars = 0.05, far = 2300.0, mist = 0.08},
		{at = 20.2, air = Vector3(0.20, 0.18, 0.27), glow = Vector3(0.10, 0.05, 0.05), top = Vector3(0.055, 0.075, 0.155), cloud = Vector3(0.25, 0.24, 0.33), under = Vector3(0.13, 0.14, 0.20), up = Vector3(0.24, 0.28, 0.41), down = Vector3(0.18, 0.18, 0.25), sun = Vector3(0.12, 0.16, 0.22), stars = 0.5, far = 2900.0, mist = 0.04},
		{at = 21.5, air = Vector3(0.095, 0.115, 0.185), glow = Vector3(0.03, 0.04, 0.06), top = Vector3(0.020, 0.033, 0.074), cloud = Vector3(0.14, 0.17, 0.25), under = Vector3(0.065, 0.085, 0.135), up = Vector3(0.20, 0.26, 0.40), down = Vector3(0.15, 0.16, 0.23), sun = Vector3(0.22, 0.29, 0.40), stars = 1.0, far = 3600.0, mist = 0.0},
	],
}
