extends RefCounted
## How the salt flat is painted and lit. What each word means: game/lands/README.md, and for its own shaders game/lands/salt/

const CRUST := [
	Vector3(0.80, 0.805, 0.82),                            # plate
	Vector3(0.84, 0.84, 0.845),                          # ridge
	Vector3(0.80, 0.76, 0.72),                            # mud with salt
	Vector3(0.90, 0.90, 0.95),                            # sand
	Vector3(1.05, 1.02, 0.98),                            # reef gravel
	Vector3(1.02, 0.99, 0.95),                            # steep: reef
	Vector3(0.90, 1.0, 1.0),                              # the wall of a hole
	Vector3(1.0, 1.0, 1.0),
]
const LOOK := {
	light = Vector2(1.10, 1.45),
	grows = 1.35,
	mist_top = 10.0,
	near = 0.80,
	near_sun = 0.52,
	wind = Vector4(0.30, 0.00025, 0.0024, 0.0011),
	carries = true,
	tiles = "res://assets/lands/salt/tiles.png",
	sky = {climbs = 0.72, far_rock = Vector3(0.36, 0.33, 0.36), far_snow = Vector3(0.80, 0.84, 0.90)},
	paints = {
		near = {shader = "res://lands/salt/crust.gdshader", maps = "near", mirrored = true, way_wide = 5.0, which = [14, 1, 2, 3, 4, 5, 6, 7], tint = CRUST},
		far = {shader = "res://lands/salt/crust.gdshader", maps = "far", mirrored = true, streaks = 1.0, which = [14, 1, 2, 3, 8, 9, 6, 7],
			tint = [Vector3(0.80, 0.805, 0.82), Vector3(0.84, 0.84, 0.845), Vector3(0.80, 0.76, 0.72), Vector3(0.90, 0.90, 0.95), Vector3(0.78, 0.74, 0.70), Vector3(0.80, 0.76, 0.76), Vector3(1.25, 1.35, 1.25), Vector3(0.95, 0.90, 0.92)]},
		reef = {shader = "rock", planted = 1.0, mirrored = true, which = [5, 1, 4], tint = [Vector3(1.06, 1.03, 0.98), Vector3(0.86, 0.86, 0.86), Vector3(1.0, 0.97, 0.93)], flat_ = 0.25},
		stones = {shader = "rock", planted = 1.0, which = [5, 1, 4], tint = [Vector3(1.06, 1.03, 0.98), Vector3(0.86, 0.86, 0.86), Vector3(1.0, 0.97, 0.93)], flat_ = 0.25},
		arch = {shader = "rock", tall = 24.0, mirrored = true, which = [5, 1, 4], tint = [Vector3(1.06, 1.03, 0.98), Vector3(0.86, 0.86, 0.86), Vector3(1.0, 0.97, 0.93)], flat_ = 0.25},
		cactus = {shader = "res://lands/salt/cactus.gdshader", mirrored = true, which = [10, 11], tint = [Vector3(1.75, 1.45, 1.35), Vector3(1.05, 1.02, 0.97)]},
		spines = {shader = "plant", picture = "plants.png", sway = 0.0, tint = Vector3(0.93, 0.84, 0.72), other = Vector3(0.98, 0.86, 0.68), lives = 0.7},
		cactus_far = {shader = "sprite", picture = "trees.png", mirrored = true, first = Vector3(0.215, 0.250, 0.120), third = Vector3(0.270, 0.290, 0.140), second = Vector3(0.60, 0.46, 0.26), calm = Vector3(0.34, 60.0, 160.0)},
		dry = {shader = "plant", picture = "plants.png", sway = 0.10, gone = 84.0, lives = 0.9, tint = Vector3(0.92, 0.88, 0.80), other = Vector3(1.0, 0.94, 0.80)},
		block = {shader = "rock", planted = 1.0, mirrored = true, which = [13, 0, 0], tint = [Vector3(1.36, 1.33, 1.28), 1.0, 1.0], flat_ = 0.9, sparkle = 0.3},
		slab = {shader = "rock", planted = 1.0, mirrored = true, which = [14, 13, 0], tint = [Vector3(0.90, 0.90, 0.91), Vector3(0.96, 0.95, 0.93), 1.0], flat_ = 0.9},
		bird = {shader = "res://lands/salt/bird.gdshader", mirrored = true},
	},
	# down: white salt throws a lot of light back up
	hours = [
		{at = 0.0, air = Vector3(0.080, 0.112, 0.175), glow = Vector3(0.03, 0.05, 0.07), top = Vector3(0.016, 0.030, 0.066), cloud = Vector3(0.12, 0.16, 0.23), under = Vector3(0.055, 0.080, 0.125), up = Vector3(0.244, 0.329, 0.476), down = Vector3(0.218, 0.281, 0.405), sun = Vector3(0.24, 0.33, 0.45), stars = 1.25, far = 5200.0, mist = 0.0},
		{at = 5.2, air = Vector3(0.150, 0.170, 0.250), glow = Vector3(0.07, 0.06, 0.06), top = Vector3(0.036, 0.058, 0.120), cloud = Vector3(0.20, 0.22, 0.31), under = Vector3(0.10, 0.12, 0.18), up = Vector3(0.317, 0.390, 0.549), down = Vector3(0.296, 0.342, 0.483), sun = Vector3(0.18, 0.25, 0.34), stars = 0.8, far = 4600.0, mist = 0.10},
		{at = 6.4, air = Vector3(0.58, 0.47, 0.50), glow = Vector3(0.38, 0.19, 0.06), top = Vector3(0.19, 0.25, 0.42), cloud = Vector3(0.94, 0.62, 0.54), under = Vector3(0.40, 0.35, 0.46), up = Vector3(0.488, 0.512, 0.683), down = Vector3(0.530, 0.483, 0.608), sun = Vector3(0.98, 0.52, 0.28), stars = 0.0, far = 4000.0, mist = 0.16},
		{at = 7.8, air = Vector3(0.63, 0.60, 0.61), glow = Vector3(0.28, 0.17, 0.07), top = Vector3(0.20, 0.31, 0.50), cloud = Vector3(0.95, 0.80, 0.69), under = Vector3(0.46, 0.46, 0.55), up = Vector3(0.537, 0.610, 0.756), down = Vector3(0.592, 0.592, 0.670), sun = Vector3(0.96, 0.66, 0.42), stars = 0.0, far = 4400.0, mist = 0.08},
		{at = 10.0, air = Vector3(0.60, 0.66, 0.70), glow = Vector3(0.14, 0.11, 0.06), top = Vector3(0.15, 0.30, 0.52), cloud = Vector3(0.92, 0.90, 0.86), under = Vector3(0.50, 0.54, 0.61), up = Vector3(0.561, 0.647, 0.769), down = Vector3(0.654, 0.686, 0.732), sun = Vector3(0.72, 0.61, 0.47), stars = 0.0, far = 5200.0, mist = 0.0},
		{at = 13.0, air = Vector3(0.58, 0.66, 0.72), glow = Vector3(0.08, 0.07, 0.05), top = Vector3(0.12, 0.28, 0.52), cloud = Vector3(0.93, 0.92, 0.89), under = Vector3(0.52, 0.57, 0.64), up = Vector3(0.561, 0.647, 0.769), down = Vector3(0.670, 0.701, 0.748), sun = Vector3(0.66, 0.58, 0.46), stars = 0.0, far = 5600.0, mist = 0.0},
		{at = 16.0, air = Vector3(0.61, 0.62, 0.62), glow = Vector3(0.20, 0.14, 0.06), top = Vector3(0.14, 0.28, 0.49), cloud = Vector3(0.95, 0.86, 0.74), under = Vector3(0.48, 0.50, 0.57), up = Vector3(0.537, 0.610, 0.732), down = Vector3(0.623, 0.623, 0.654), sun = Vector3(0.84, 0.65, 0.44), stars = 0.0, far = 5200.0, mist = 0.0},
		{at = 18.0, air = Vector3(0.62, 0.49, 0.45), glow = Vector3(0.40, 0.21, 0.05), top = Vector3(0.17, 0.24, 0.43), cloud = Vector3(0.98, 0.68, 0.48), under = Vector3(0.43, 0.37, 0.46), up = Vector3(0.488, 0.525, 0.695), down = Vector3(0.560, 0.514, 0.592), sun = Vector3(1.05, 0.60, 0.30), stars = 0.0, far = 4600.0, mist = 0.0},
		{at = 19.1, air = Vector3(0.46, 0.35, 0.42), glow = Vector3(0.46, 0.18, 0.04), top = Vector3(0.105, 0.145, 0.300), cloud = Vector3(0.84, 0.44, 0.38), under = Vector3(0.27, 0.25, 0.38), up = Vector3(0.403, 0.427, 0.622), down = Vector3(0.437, 0.405, 0.560), sun = Vector3(0.74, 0.30, 0.17), stars = 0.05, far = 4300.0, mist = 0.0},
		{at = 20.2, air = Vector3(0.20, 0.205, 0.32), glow = Vector3(0.14, 0.07, 0.04), top = Vector3(0.046, 0.074, 0.165), cloud = Vector3(0.27, 0.25, 0.37), under = Vector3(0.12, 0.14, 0.23), up = Vector3(0.305, 0.378, 0.561), down = Vector3(0.296, 0.342, 0.514), sun = Vector3(0.13, 0.18, 0.24), stars = 0.6, far = 4500.0, mist = 0.0},
		{at = 21.5, air = Vector3(0.088, 0.120, 0.190), glow = Vector3(0.03, 0.05, 0.07), top = Vector3(0.018, 0.034, 0.074), cloud = Vector3(0.13, 0.17, 0.25), under = Vector3(0.06, 0.085, 0.135), up = Vector3(0.256, 0.342, 0.488), down = Vector3(0.234, 0.296, 0.420), sun = Vector3(0.24, 0.33, 0.45), stars = 1.2, far = 5200.0, mist = 0.0},
	],
}
