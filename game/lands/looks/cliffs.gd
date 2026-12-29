extends RefCounted
## How the cliffs by the cold sea are painted and lit. What each word means: game/lands/README.md, for the sea: game/lands/sea/README.md

const HUES := [Vector3(0.72, 0.74, 0.70), Vector3(0.70, 0.73, 0.72), Vector3(0.72, 0.72, 0.72), Vector3(0.70, 0.72, 0.74), Vector3(0.68, 0.70, 0.74), Vector3(0.70, 0.74, 0.76), Vector3(0.80, 0.80, 0.80), Vector3(0.86, 0.86, 0.86),
		Vector3(0.70, 0.74, 0.76), Vector3(0.84, 0.82, 0.80), Vector3(0.80, 0.82, 0.86), Vector3(0.74, 0.76, 0.80)]      # turf, long turf, moor grass, heather, ling, bell heather, sea pinks, cotton grass, bracken, vetch, rushes, dry heather
const LOOK := {
	tiles = "res://assets/lands/cliffs/tiles.png",
	light = Vector2(1.25, 1.70),
	grows = 1.15,
	mist_top = 24.0,
	near = 0.80,
	near_sun = 0.52,
	wind = Vector4(0.62, 0.00105, -0.0105, 0.0028),
	sky = {climbs = 0.80, far_rock = Vector3(0.25, 0.28, 0.32), far_snow = Vector3(0.25, 0.28, 0.32)},
	paints = {
		near = {shader = "ground", maps = "near", which = [0, 2, 1, 10, 7, 4], tint = [Vector3(0.98, 0.98, 0.96), 0.86, Vector3(1.0, 1.0, 0.96), Vector3(0.95, 0.95, 0.95), 0.9, 0.9], steep = Vector2(0.66, 0.52)},
		far = {shader = "ground", maps = "far", which = [0, 10, 11, 1, 8, 4], tint = [Vector3(0.98, 0.98, 0.96), Vector3(0.95, 0.95, 0.95), 1.0, Vector3(1.0, 1.0, 0.96), 0.8, 0.9], steep = Vector2(0.55, 0.42), ragged = 2.0},
		cliff = {shader = "res://lands/cliffs/cliff.gdshader", which = [3, 4, 0, 6, 5], tint = [Vector3(0.90, 0.90, 0.89), Vector3(0.90, 0.93, 0.96), Vector3(0.96, 1.0, 0.90), Vector3(0.62, 0.64, 0.66), Vector3(1.35, 1.10, 0.62)]},
		turf = {shader = "res://lands/cliffs/turf.gdshader", picture = "plants.png", hue = HUES},
		turf_far = {shader = "res://lands/cliffs/turf.gdshader", picture = "plants.png", hue = HUES},
		deck = {shader = "res://lands/cliffs/deck.gdshader"},
		rain = {shader = "res://lands/cliffs/rain.gdshader"},
		spray = {shader = "res://lands/cliffs/spray.gdshader"},
		fall = {shader = "res://lands/cliffs/fall.gdshader"},
		brook = {shader = "res://lands/cliffs/brook.gdshader"},
		sea = {shader = "res://lands/sea/thick.gdshader", high = 1.7, long_ = 62.0, sharp = 0.7, uneven = 0.6, comes = Vector2(0.988, -0.156),
				deep = Vector3(0.050, 0.105, 0.120), shoal = Vector3(0.10, 0.20, 0.19), clear = 1.6, through = Vector3(0.10, 0.27, 0.23), grey = 0.35, ripples = 0.10, white = 0.42},
	},
	hours = [
		{at = 0.0, air = Vector3(0.080, 0.115, 0.160), glow = Vector3(0.03, 0.05, 0.06), top = Vector3(0.018, 0.034, 0.062), cloud = Vector3(0.13, 0.17, 0.22), under = Vector3(0.055, 0.08, 0.115), up = Vector3(0.17, 0.25, 0.34), down = Vector3(0.09, 0.13, 0.18), sun = Vector3(0.24, 0.32, 0.40), stars = 1.0, far = 3000.0, mist = 0.05},
		{at = 5.2, air = Vector3(0.12, 0.155, 0.21), glow = Vector3(0.05, 0.05, 0.06), top = Vector3(0.035, 0.058, 0.10), cloud = Vector3(0.17, 0.20, 0.26), under = Vector3(0.075, 0.10, 0.145), up = Vector3(0.20, 0.27, 0.36), down = Vector3(0.10, 0.14, 0.19), sun = Vector3(0.20, 0.27, 0.35), stars = 0.8, far = 2600.0, mist = 0.15},
		{at = 6.5, air = Vector3(0.47, 0.45, 0.48), glow = Vector3(0.30, 0.15, 0.07), top = Vector3(0.19, 0.25, 0.34), cloud = Vector3(0.80, 0.60, 0.52), under = Vector3(0.33, 0.33, 0.39), up = Vector3(0.38, 0.42, 0.50), down = Vector3(0.20, 0.23, 0.25), sun = Vector3(0.85, 0.46, 0.25), stars = 0.0, far = 1900.0, mist = 0.35},
		{at = 8.0, air = Vector3(0.56, 0.59, 0.61), glow = Vector3(0.22, 0.15, 0.08), top = Vector3(0.25, 0.35, 0.45), cloud = Vector3(0.88, 0.80, 0.70), under = Vector3(0.42, 0.45, 0.49), up = Vector3(0.44, 0.49, 0.55), down = Vector3(0.24, 0.27, 0.27), sun = Vector3(0.84, 0.64, 0.42), stars = 0.0, far = 2400.0, mist = 0.18},
		{at = 11.0, air = Vector3(0.55, 0.61, 0.65), glow = Vector3(0.10, 0.09, 0.06), top = Vector3(0.22, 0.34, 0.46), cloud = Vector3(0.88, 0.88, 0.85), under = Vector3(0.44, 0.48, 0.52), up = Vector3(0.46, 0.52, 0.58), down = Vector3(0.26, 0.29, 0.29), sun = Vector3(0.78, 0.70, 0.55), stars = 0.0, far = 3200.0, mist = 0.04},
		{at = 14.0, air = Vector3(0.55, 0.60, 0.64), glow = Vector3(0.10, 0.09, 0.06), top = Vector3(0.21, 0.33, 0.45), cloud = Vector3(0.88, 0.87, 0.84), under = Vector3(0.44, 0.47, 0.52), up = Vector3(0.45, 0.51, 0.58), down = Vector3(0.26, 0.29, 0.29), sun = Vector3(0.80, 0.70, 0.54), stars = 0.0, far = 3300.0, mist = 0.02},
		{at = 16.5, air = Vector3(0.56, 0.57, 0.58), glow = Vector3(0.20, 0.14, 0.07), top = Vector3(0.21, 0.31, 0.42), cloud = Vector3(0.90, 0.81, 0.69), under = Vector3(0.41, 0.43, 0.48), up = Vector3(0.42, 0.47, 0.54), down = Vector3(0.24, 0.27, 0.27), sun = Vector3(0.92, 0.70, 0.45), stars = 0.0, far = 3000.0, mist = 0.03},
		{at = 18.2, air = Vector3(0.52, 0.45, 0.44), glow = Vector3(0.38, 0.19, 0.07), top = Vector3(0.18, 0.25, 0.36), cloud = Vector3(0.95, 0.64, 0.45), under = Vector3(0.33, 0.32, 0.40), up = Vector3(0.35, 0.39, 0.48), down = Vector3(0.20, 0.22, 0.24), sun = Vector3(1.02, 0.56, 0.28), stars = 0.0, far = 2700.0, mist = 0.06},
		{at = 19.2, air = Vector3(0.36, 0.31, 0.36), glow = Vector3(0.38, 0.15, 0.05), top = Vector3(0.11, 0.16, 0.26), cloud = Vector3(0.72, 0.40, 0.33), under = Vector3(0.19, 0.21, 0.29), up = Vector3(0.27, 0.32, 0.42), down = Vector3(0.15, 0.17, 0.21), sun = Vector3(0.68, 0.29, 0.16), stars = 0.05, far = 2500.0, mist = 0.08},
		{at = 20.3, air = Vector3(0.16, 0.19, 0.25), glow = Vector3(0.08, 0.05, 0.05), top = Vector3(0.05, 0.08, 0.14), cloud = Vector3(0.22, 0.24, 0.30), under = Vector3(0.10, 0.12, 0.17), up = Vector3(0.21, 0.27, 0.36), down = Vector3(0.11, 0.14, 0.19), sun = Vector3(0.12, 0.16, 0.20), stars = 0.5, far = 2700.0, mist = 0.06},
		{at = 21.6, air = Vector3(0.088, 0.122, 0.170), glow = Vector3(0.03, 0.05, 0.06), top = Vector3(0.020, 0.038, 0.070), cloud = Vector3(0.14, 0.18, 0.23), under = Vector3(0.058, 0.085, 0.12), up = Vector3(0.18, 0.26, 0.35), down = Vector3(0.095, 0.135, 0.185), sun = Vector3(0.24, 0.32, 0.40), stars = 1.0, far = 3000.0, mist = 0.05},
	],
}
