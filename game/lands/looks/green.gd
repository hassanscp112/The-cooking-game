extends RefCounted
## How the green valley is painted and lit. A first try, nothing in it is settled. What each word means: game/lands/README.md

const LOOK := {
	light = Vector2(1.0, 1.35),
	grows = 1.2,
	mist_top = 30.0,
	near = 0.80,
	near_sun = 0.50,
	wind = Vector4(0.55, 0.0009, 0.0040, 0.0016),
	sky = {climbs = 0.8, far_rock = Vector3(0.30, 0.34, 0.38), far_snow = Vector3(0.80, 0.86, 0.92)},
	paints = {
		near = {shader = "ground", maps = "near", which = [7, 11, 8, 12, 5, 9], tint = [Vector3(0.95, 1.0, 0.85), Vector3(0.95, 0.90, 0.82), Vector3(0.62, 0.76, 0.50), Vector3(0.80, 0.82, 0.78), Vector3(0.80, 0.86, 0.68), Vector3(0.8, 0.88, 0.72)], steep = Vector2(0.66, 0.54)},
		far = {shader = "ground", maps = "far", mirrored = true, which = [7, 23, 0, 8, 3, 10], tint = [Vector3(0.92, 1.0, 0.82), 1.0, Vector3(0.92, 0.95, 1.0), Vector3(0.60, 0.74, 0.48), Vector3(0.80, 0.82, 0.80), Vector3(0.80, 0.82, 0.80)], steep = Vector2(0.56, 0.44)},
		wall = {shader = "wall", mirrored = true, reliefs = "reliefs.png", which = [10, 3, 7], tint = [Vector3(0.86, 0.87, 0.84), Vector3(0.70, 0.73, 0.72), Vector3(0.80, 0.92, 0.64)]},
		fall = {shader = "fall", mirrored = true},
		veil = {shader = "veil"},
		river = {shader = "water", deep = Vector3(0.05, 0.13, 0.13), shoal = Vector3(0.20, 0.30, 0.27), waves = 0.05, runs = Vector2(-0.3, 1.7), bed = 12.0},
		bark = {shader = "rock", planted = 1.0, wrapped = 1.0, which = [20, 9, 0], tint = [1.0, Vector3(0.8, 0.95, 0.6), 1.0], flat_ = 0.2},
		trunk = {shader = "rock", planted = 1.0, wrapped = 1.0, which = [6, 9, 0], tint = [0.8, 1.0, 1.0], flat_ = 0.0},
		leaves = {shader = "plant", picture = "plants.png", sway = 0.10, tint = Vector3(0.95, 1.0, 0.85), other = Vector3(1.06, 1.02, 0.72), lives = 0.9},
		grass = {shader = "plant", picture = "plants.png", sway = 0.12, gone = 40.0, tint = Vector3(0.95, 1.0, 0.86), other = Vector3(1.05, 1.0, 0.74), lives = 0.8},
		boulder = {shader = "rock", planted = 1.0, which = [3, 9, 0], tint = [Vector3(0.80, 0.82, 0.80), Vector3(0.72, 0.90, 0.56), 1.0], flat_ = 0.3},
		laid = {shader = "rock", planted = 1.0, which = [3, 9, 0], tint = [Vector3(0.78, 0.78, 0.75), Vector3(0.72, 0.90, 0.56), 1.0], flat_ = 0.2},
		far_trees = {shader = "sprite", picture = "trees.png", mirrored = true, first = Vector3(0.075, 0.115, 0.060), third = Vector3(0.085, 0.120, 0.070), second = Vector3(0.250, 0.330, 0.140)},
	},
	hours = [
		{at = 0.0, air = Vector3(0.085, 0.125, 0.165), glow = Vector3(0.03, 0.05, 0.07), top = Vector3(0.022, 0.040, 0.072), cloud = Vector3(0.13, 0.18, 0.23), under = Vector3(0.06, 0.09, 0.12), up = Vector3(0.21, 0.31, 0.38), down = Vector3(0.12, 0.16, 0.18), sun = Vector3(0.28, 0.40, 0.50), stars = 1.0, far = 2300.0, mist = 0.18},
		{at = 5.2, air = Vector3(0.15, 0.20, 0.24), glow = Vector3(0.05, 0.05, 0.06), top = Vector3(0.05, 0.08, 0.13), cloud = Vector3(0.20, 0.25, 0.30), under = Vector3(0.10, 0.13, 0.17), up = Vector3(0.25, 0.35, 0.40), down = Vector3(0.14, 0.17, 0.18), sun = Vector3(0.20, 0.30, 0.38), stars = 0.6, far = 1800.0, mist = 0.55},
		{at = 6.6, air = Vector3(0.54, 0.52, 0.50), glow = Vector3(0.34, 0.17, 0.07), top = Vector3(0.24, 0.32, 0.42), cloud = Vector3(0.84, 0.64, 0.55), under = Vector3(0.40, 0.40, 0.45), up = Vector3(0.52, 0.58, 0.62), down = Vector3(0.26, 0.28, 0.24), sun = Vector3(1.00, 0.56, 0.32), stars = 0.0, far = 1500.0, mist = 0.70},
		{at = 9.0, air = Vector3(0.58, 0.64, 0.64), glow = Vector3(0.18, 0.14, 0.07), top = Vector3(0.25, 0.38, 0.50), cloud = Vector3(0.88, 0.84, 0.78), under = Vector3(0.48, 0.52, 0.55), up = Vector3(0.66, 0.74, 0.76), down = Vector3(0.34, 0.38, 0.28), sun = Vector3(1.05, 0.84, 0.58), stars = 0.0, far = 2100.0, mist = 0.35},
		{at = 13.0, air = Vector3(0.56, 0.65, 0.68), glow = Vector3(0.09, 0.09, 0.06), top = Vector3(0.23, 0.38, 0.52), cloud = Vector3(0.90, 0.89, 0.85), under = Vector3(0.50, 0.55, 0.59), up = Vector3(0.70, 0.80, 0.80), down = Vector3(0.38, 0.43, 0.30), sun = Vector3(1.02, 0.90, 0.66), stars = 0.0, far = 2700.0, mist = 0.10},
		{at = 16.0, air = Vector3(0.58, 0.62, 0.58), glow = Vector3(0.20, 0.15, 0.06), top = Vector3(0.25, 0.37, 0.48), cloud = Vector3(0.92, 0.84, 0.70), under = Vector3(0.48, 0.50, 0.52), up = Vector3(0.64, 0.71, 0.70), down = Vector3(0.36, 0.38, 0.26), sun = Vector3(1.16, 0.88, 0.54), stars = 0.0, far = 2300.0, mist = 0.10},
		{at = 18.0, air = Vector3(0.55, 0.49, 0.42), glow = Vector3(0.36, 0.19, 0.06), top = Vector3(0.24, 0.31, 0.41), cloud = Vector3(0.92, 0.67, 0.48), under = Vector3(0.42, 0.40, 0.44), up = Vector3(0.50, 0.55, 0.57), down = Vector3(0.28, 0.27, 0.20), sun = Vector3(1.25, 0.70, 0.32), stars = 0.0, far = 1900.0, mist = 0.22},
		{at = 19.2, air = Vector3(0.36, 0.35, 0.38), glow = Vector3(0.36, 0.15, 0.05), top = Vector3(0.14, 0.20, 0.30), cloud = Vector3(0.68, 0.43, 0.37), under = Vector3(0.24, 0.26, 0.33), up = Vector3(0.36, 0.43, 0.48), down = Vector3(0.20, 0.21, 0.19), sun = Vector3(0.70, 0.30, 0.15), stars = 0.05, far = 1800.0, mist = 0.35},
		{at = 21.2, air = Vector3(0.10, 0.145, 0.185), glow = Vector3(0.03, 0.05, 0.07), top = Vector3(0.026, 0.048, 0.085), cloud = Vector3(0.14, 0.19, 0.24), under = Vector3(0.065, 0.095, 0.13), up = Vector3(0.23, 0.33, 0.40), down = Vector3(0.13, 0.17, 0.19), sun = Vector3(0.28, 0.40, 0.50), stars = 0.95, far = 2200.0, mist = 0.20},
	],
}
