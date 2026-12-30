extends RefCounted
## How the green flower hills are painted and lit. What each word means: game/lands/README.md. The flowers, the wind and what flutters: game/lands/bloom/

const OWN := "res://lands/bloom/"
const PETALS := [Vector3(0.46, 0.12, 0.08), Vector3(0.46, 0.395, 0.155), Vector3(0.54, 0.52, 0.45), Vector3(0.27, 0.24, 0.46), Vector3(0.50, 0.50, 0.38)]
const LOOK := {
	light = Vector2(1.02, 1.32),
	grows = 1.15,
	mist_top = 14.0,
	near = 0.80,
	near_sun = 0.50,
	tiles = "res://assets/lands/bloom/tiles.png",
	wind = Vector4(0.44, 0.00085, 0.0040, 0.0020),
	sky = {climbs = 0.76, far_rock = Vector3(0.31, 0.37, 0.41), far_snow = Vector3(0.74, 0.79, 0.84)},
	paints = {
		near = {shader = OWN + "ground.gdshader", maps = "near", which = [7, 0, 1, 5, 2], tint = [Vector3(1.0, 1.0, 1.0), Vector3(0.84, 1.0, 0.86), Vector3(0.92, 0.88, 0.82), Vector3(0.95, 0.95, 0.90), 1.0]},
		far = {shader = OWN + "ground.gdshader", maps = "far", which = [7, 0, 1, 5, 2], tint = [Vector3(1.0, 1.0, 1.0), Vector3(0.84, 1.0, 0.86), Vector3(0.92, 0.88, 0.82), 1.0, 1.0]},
		carpet = {shader = OWN + "carpet.gdshader", maps = "near", picture = "stand.png", many = 96.0, gap = 0.34, ahead = 13.0},
		carpet_far = {shader = OWN + "carpet.gdshader", maps = "near", picture = "stand.png", many = 80.0, gap = 1.05, ahead = 34.0, from = 22.0, broad = 2.0, sheets = 1},
		bark = {shader = "rock", planted = 1.0, wrapped = 1.0, which = [6, 4, 0], tint = [Vector3(1.0, 0.96, 0.92), Vector3(0.80, 0.95, 0.60), 1.0], flat_ = 0.2},
		blossom = {shader = OWN + "blossom.gdshader", picture = "plants.png", sway = 0.10, tint = Vector3(0.86, 0.84, 0.90), other = Vector3(0.90, 0.81, 0.86), lives = 0.25, keeps = 0.30, lifts = 0.80, thin = 0.40},
		leaves = {shader = OWN + "leaf.gdshader", picture = "plants.png", sway = 0.10, tint = Vector3(0.88, 1.06, 1.6), other = Vector3(1.04, 1.08, 1.45), lives = 0.40},
		bush = {shader = OWN + "leaf.gdshader", picture = "plants.png", sway = 0.04, tint = Vector3(1.30, 1.36, 1.7), other = Vector3(1.45, 1.38, 1.5), lives = 0.35},
		may = {shader = OWN + "blossom.gdshader", picture = "plants.png", sway = 0.04, tint = Vector3(1.05, 1.10, 1.25), other = Vector3(1.15, 1.12, 1.15), lives = 0.30, lifts = 0.25},
		herb = {shader = OWN + "blossom.gdshader", picture = "plants.png", sway = 0.16, tint = Vector3(0.73, 0.76, 0.76), other = Vector3(0.79, 0.74, 0.67), lives = 0.35, keeps = 0.2, thin = 0.0},
		boulder = {shader = "rock", planted = 1.0, which = [3, 4, 0], tint = [Vector3(0.92, 0.93, 0.92), Vector3(0.95, 1.0, 0.80), 1.0], flat_ = 0.3},
		swing = {shader = "rock", planted = 1.0, which = [6, 4, 0], tint = [Vector3(1.55, 1.35, 1.10), 1.0, 1.0], flat_ = 0.3},
		pool = {shader = OWN + "pool.gdshader", bed = 5.0, bed_tint = Vector3(1.05, 1.05, 0.88)},
		far_trees = {shader = OWN + "far_tree.gdshader", picture = "trees.png"},
	},
	hours = [
		{at = 0.0, air = Vector3(0.085, 0.120, 0.160), glow = Vector3(0.03, 0.05, 0.07), top = Vector3(0.022, 0.038, 0.072), cloud = Vector3(0.13, 0.18, 0.23), under = Vector3(0.06, 0.09, 0.12), up = Vector3(0.22, 0.31, 0.39), down = Vector3(0.12, 0.16, 0.18), sun = Vector3(0.30, 0.42, 0.52), stars = 1.0, far = 2300.0, mist = 0.28},
		{at = 5.2, air = Vector3(0.16, 0.20, 0.24), glow = Vector3(0.05, 0.05, 0.06), top = Vector3(0.05, 0.08, 0.13), cloud = Vector3(0.20, 0.25, 0.30), under = Vector3(0.10, 0.13, 0.17), up = Vector3(0.25, 0.34, 0.40), down = Vector3(0.14, 0.17, 0.18), sun = Vector3(0.20, 0.30, 0.38), stars = 0.6, far = 1800.0, mist = 0.85},
		{at = 6.6, air = Vector3(0.58, 0.53, 0.49), glow = Vector3(0.33, 0.18, 0.08), top = Vector3(0.26, 0.34, 0.43), cloud = Vector3(0.90, 0.69, 0.57), under = Vector3(0.43, 0.42, 0.46), up = Vector3(0.52, 0.57, 0.61), down = Vector3(0.27, 0.28, 0.22), sun = Vector3(1.02, 0.60, 0.35), stars = 0.0, far = 1600.0, mist = 0.90},
		{at = 9.0, air = Vector3(0.59, 0.65, 0.66), glow = Vector3(0.16, 0.13, 0.07), top = Vector3(0.27, 0.42, 0.57), cloud = Vector3(0.98, 0.94, 0.87), under = Vector3(0.51, 0.54, 0.58), up = Vector3(0.64, 0.72, 0.75), down = Vector3(0.33, 0.36, 0.26), sun = Vector3(1.05, 0.88, 0.64), stars = 0.0, far = 1900.0, mist = 0.30},
		{at = 13.0, air = Vector3(0.58, 0.66, 0.69), glow = Vector3(0.08, 0.08, 0.05), top = Vector3(0.25, 0.42, 0.59), cloud = Vector3(1.00, 0.99, 0.95), under = Vector3(0.53, 0.57, 0.61), up = Vector3(0.67, 0.76, 0.78), down = Vector3(0.36, 0.40, 0.28), sun = Vector3(0.94, 0.85, 0.66), stars = 0.0, far = 2300.0, mist = 0.0},
		{at = 16.0, air = Vector3(0.60, 0.62, 0.58), glow = Vector3(0.19, 0.15, 0.06), top = Vector3(0.24, 0.37, 0.51), cloud = Vector3(1.02, 0.96, 0.84), under = Vector3(0.51, 0.54, 0.58), up = Vector3(0.62, 0.69, 0.71), down = Vector3(0.35, 0.37, 0.26), sun = Vector3(1.12, 0.91, 0.62), stars = 0.0, far = 2100.0, mist = 0.0},
		{at = 18.0, air = Vector3(0.60, 0.51, 0.42), glow = Vector3(0.36, 0.21, 0.07), top = Vector3(0.24, 0.34, 0.48), cloud = Vector3(0.99, 0.79, 0.59), under = Vector3(0.45, 0.44, 0.47), up = Vector3(0.50, 0.55, 0.57), down = Vector3(0.28, 0.28, 0.21), sun = Vector3(1.18, 0.79, 0.46), stars = 0.0, far = 1800.0, mist = 0.16},
		{at = 19.2, air = Vector3(0.39, 0.36, 0.38), glow = Vector3(0.37, 0.17, 0.06), top = Vector3(0.16, 0.21, 0.32), cloud = Vector3(0.70, 0.45, 0.39), under = Vector3(0.27, 0.27, 0.34), up = Vector3(0.40, 0.47, 0.54), down = Vector3(0.22, 0.23, 0.21), sun = Vector3(0.72, 0.33, 0.17), stars = 0.05, far = 2000.0, mist = 0.45},
		{at = 21.2, air = Vector3(0.100, 0.140, 0.180), glow = Vector3(0.03, 0.05, 0.07), top = Vector3(0.026, 0.046, 0.085), cloud = Vector3(0.14, 0.19, 0.24), under = Vector3(0.065, 0.095, 0.13), up = Vector3(0.24, 0.33, 0.41), down = Vector3(0.13, 0.17, 0.19), sun = Vector3(0.30, 0.42, 0.52), stars = 0.95, far = 2200.0, mist = 0.35},
	],
}
