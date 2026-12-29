extends RefCounted
## How the red canyon is painted and lit. What each word means: game/lands/README.md
## tiles: earth 0, gravel 1, track 2, mud 3, dry grass 4, hard rock 5, soft rock 6, green 7, bark 8, driftwood 9, scree 10

const HERE := "res://lands/canyon/"
const LOOK := {
	tiles = "res://assets/lands/canyon/tiles.png",
	light = Vector2(1.0, 1.45),
	grows = 1.15,
	mist_top = 24.0,
	near = 0.80,
	near_sun = 0.50,
	wind = Vector4(0.0, 0.0011, 0.0022, 0.0009),
	sky = {climbs = 0.70, far_rock = Vector3(0.44, 0.25, 0.19), far_snow = Vector3(0.62, 0.42, 0.30)},
	paints = {
		near = {shader = HERE + "floor.gdshader", maps = "near", lush = Vector4(0.90, 0.88, 0.88, 7.0), which = [0, 2, 1, 3, 4, 10], tint = [Vector3(0.80, 0.78, 0.78), Vector3(0.89, 0.94, 1.03), Vector3(1.06, 1.05, 1.09), Vector3(1.00, 1.11, 1.19), Vector3(0.83, 0.86, 0.97), Vector3(0.84, 0.82, 0.84)]},
		far = {shader = HERE + "floor.gdshader", maps = "far", which = [0, 4, 1, 7, 10, 10], tint = [Vector3(0.80, 0.78, 0.78), Vector3(0.83, 0.86, 0.97), Vector3(1.30, 1.29, 1.31), Vector3(0.68, 0.73, 0.71), Vector3(0.84, 0.82, 0.84), Vector3(0.84, 0.82, 0.84)]},
		wall = {shader = HERE + "strata.gdshader", tall = 120.0},
		block = {shader = HERE + "strata.gdshader", fallen = 1.0, flat_ = 0.45},
		bark = {shader = "rock", planted = 1.0, wrapped = 1.0, which = [8, 0, 0], tint = [Vector3(0.80, 0.76, 0.72), 1.0, 1.0], flat_ = 0.2},
		old = {shader = "rock", planted = 1.0, wrapped = 1.0, which = [9, 0, 0], tint = [Vector3(0.80, 0.70, 0.62), 1.0, 1.0], flat_ = 0.2},
		drift = {shader = "rock", planted = 1.0, which = [9, 0, 0], tint = [Vector3(1.02, 0.96, 0.90), 1.0, 1.0], flat_ = 0.25},
		leaves = {shader = HERE + "leaves.gdshader", picture = "plants.png", sway = 0.12, tint = Vector3(0.90, 0.91, 0.86), other = Vector3(1.02, 0.92, 0.78), lives = 0.6},
		grass = {shader = HERE + "straw.gdshader", picture = "plants.png", sway = 0.12, gone = 30.0, tint = Vector3(0.74, 0.71, 0.66), other = Vector3(0.84, 0.74, 0.62), lives = 0.45},
		reed = {shader = HERE + "straw.gdshader", picture = "plants.png", sway = 0.12, gone = 50.0, tint = Vector3(1.0, 0.98, 0.90), other = Vector3(1.10, 1.0, 0.82), lives = 0.45},
		bush = {shader = HERE + "leaves.gdshader", picture = "plants.png", sway = 0.05, tint = Vector3(0.82, 0.82, 0.78), other = Vector3(0.92, 0.82, 0.70), lives = 0.6},
		shrub = {shader = HERE + "straw.gdshader", picture = "plants.png", sway = 0.05, gone = 78.0, tint = Vector3(0.82, 0.82, 0.78), other = Vector3(0.92, 0.82, 0.70), lives = 0.6},
		leaf = {shader = "plant", picture = "plants.png", sway = 0.02, tint = Vector3(0.66, 0.66, 0.62), other = Vector3(0.80, 0.64, 0.56), lives = 0.25},
		far_trees = {shader = "sprite", picture = "trees.png", first = Vector3(0.090, 0.110, 0.055), third = Vector3(0.115, 0.120, 0.055), second = Vector3(0.280, 0.300, 0.125)},
		trickle = {shader = HERE + "trickle.gdshader", bed_tint = Vector3(1.0, 1.0, 1.0)},
		flood = {shader = HERE + "trickle.gdshader", red = 1.0},
		drops = {shader = HERE + "drops.gdshader"},
	},
	hours = [
		{at = 0.0, air = Vector3(0.100, 0.115, 0.165), glow = Vector3(0.03, 0.04, 0.06), top = Vector3(0.020, 0.032, 0.070), cloud = Vector3(0.14, 0.16, 0.22), under = Vector3(0.06, 0.08, 0.12), up = Vector3(0.322, 0.383, 0.510), down = Vector3(0.265, 0.210, 0.218), sun = Vector3(0.27, 0.33, 0.42), stars = 1.0, far = 2600.0, mist = 0.0},
		{at = 5.0, air = Vector3(0.17, 0.17, 0.22), glow = Vector3(0.06, 0.05, 0.05), top = Vector3(0.045, 0.065, 0.125), cloud = Vector3(0.22, 0.22, 0.28), under = Vector3(0.10, 0.11, 0.16), up = Vector3(0.376, 0.422, 0.536), down = Vector3(0.296, 0.224, 0.218), sun = Vector3(0.20, 0.25, 0.33), stars = 0.6, far = 2300.0, mist = 0.05},
		{at = 6.6, air = Vector3(0.60, 0.47, 0.42), glow = Vector3(0.32, 0.16, 0.06), top = Vector3(0.23, 0.29, 0.40), cloud = Vector3(0.90, 0.62, 0.50), under = Vector3(0.42, 0.37, 0.42), up = Vector3(0.645, 0.634, 0.715), down = Vector3(0.513, 0.337, 0.258), sun = Vector3(1.02, 0.54, 0.29), stars = 0.0, far = 1900.0, mist = 0.10},
		{at = 9.0, air = Vector3(0.63, 0.57, 0.52), glow = Vector3(0.18, 0.12, 0.06), top = Vector3(0.22, 0.34, 0.46), cloud = Vector3(0.90, 0.83, 0.75), under = Vector3(0.52, 0.50, 0.52), up = Vector3(0.697, 0.752, 0.816), down = Vector3(0.621, 0.435, 0.322), sun = Vector3(1.08, 0.82, 0.55), stars = 0.0, far = 2500.0, mist = 0.0},
		{at = 13.0, air = Vector3(0.61, 0.60, 0.57), glow = Vector3(0.09, 0.08, 0.05), top = Vector3(0.19, 0.34, 0.48), cloud = Vector3(0.90, 0.87, 0.82), under = Vector3(0.55, 0.54, 0.56), up = Vector3(0.738, 0.818, 0.868), down = Vector3(0.683, 0.491, 0.361), sun = Vector3(1.02, 0.87, 0.63), stars = 0.0, far = 3000.0, mist = 0.0},
		{at = 16.0, air = Vector3(0.65, 0.56, 0.48), glow = Vector3(0.20, 0.14, 0.06), top = Vector3(0.21, 0.33, 0.45), cloud = Vector3(0.94, 0.83, 0.69), under = Vector3(0.52, 0.48, 0.48), up = Vector3(0.697, 0.752, 0.804), down = Vector3(0.652, 0.448, 0.322), sun = Vector3(1.16, 0.84, 0.50), stars = 0.0, far = 2500.0, mist = 0.0},
		{at = 18.0, air = Vector3(0.62, 0.45, 0.36), glow = Vector3(0.36, 0.18, 0.05), top = Vector3(0.22, 0.28, 0.39), cloud = Vector3(0.95, 0.64, 0.44), under = Vector3(0.45, 0.37, 0.41), up = Vector3(0.604, 0.607, 0.689), down = Vector3(0.543, 0.351, 0.258), sun = Vector3(1.28, 0.68, 0.32), stars = 0.0, far = 2100.0, mist = 0.0},
		{at = 19.2, air = Vector3(0.42, 0.32, 0.34), glow = Vector3(0.36, 0.14, 0.04), top = Vector3(0.13, 0.17, 0.28), cloud = Vector3(0.72, 0.42, 0.35), under = Vector3(0.26, 0.24, 0.32), up = Vector3(0.457, 0.488, 0.613), down = Vector3(0.389, 0.281, 0.245), sun = Vector3(0.74, 0.29, 0.14), stars = 0.05, far = 2000.0, mist = 0.0},
		{at = 21.0, air = Vector3(0.12, 0.13, 0.185), glow = Vector3(0.04, 0.04, 0.06), top = Vector3(0.025, 0.040, 0.085), cloud = Vector3(0.16, 0.18, 0.24), under = Vector3(0.07, 0.09, 0.13), up = Vector3(0.349, 0.409, 0.536), down = Vector3(0.279, 0.224, 0.232), sun = Vector3(0.27, 0.33, 0.42), stars = 0.95, far = 2500.0, mist = 0.0},
	],
}
