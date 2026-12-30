extends RefCounted
## How the black volcanic land is painted and lit. What each word means: game/lands/README.md
## Its own stuffs (tools/art/lands/volcanic_stuffs.py): blacksand 0, blackgravel 1, lava 2, greymoss 3, moss 4, sinter 5, algae 6, path 7, coldgravel 8, rhyolite 9, snow 10,
## turf 11, oldwood 12, mud 13, basalt 14, stonewall 15

const MOSS := Vector3(0.62, 0.69, 0.62)                    # the grey moss of the lava field
const GREEN := Vector3(0.60, 0.68, 0.48)                   # the bright one where warm water runs
const LOOK := {
	tiles = "res://assets/lands/volcanic/tiles.png",
	light = Vector2(1.24, 1.80),                          # of the whole table below: the sky's, the sun's
	grows = 1.20,
	mist_top = 26.0,
	near = 0.78,
	near_sun = 0.50,
	wind = Vector4(0.42, 0.0010, 0.0026, -0.0011),
	sky = {climbs = 0.72, far_rock = Vector3(0.17, 0.18, 0.21), far_snow = Vector3(0.62, 0.68, 0.76), lights = Vector4(0.55, 0.15, -0.988, 0.0)},
	paints = {
		near = {shader = "res://lands/volcanic/ground.gdshader", maps = "near", which = [0, 3, 4, 2, 7, 5, 6, 8, 2], tint = [Vector3(0.92, 0.93, 0.96), MOSS, GREEN, Vector3(0.82, 0.84, 0.90), Vector3(0.66, 0.66, 0.66), Vector3(0.74, 0.78, 0.80), Vector3(0.80, 0.80, 0.80), Vector3(0.90, 0.92, 0.94), Vector3(0.78, 0.80, 0.86)], ripple = Vector4(0.80, -0.60, 0.55, 0.10), glints = 0.8},
		spring = {shader = "res://lands/volcanic/ground.gdshader", maps = "spring", wide = 128.0, mid = Vector2(-14.0, 44.0), which = [0, 3, 4, 2, 7, 5, 6, 13, 2], tint = [Vector3(0.92, 0.93, 0.96), MOSS, GREEN, Vector3(0.82, 0.84, 0.90), Vector3(0.66, 0.66, 0.66), Vector3(0.74, 0.78, 0.80), Vector3(0.80, 0.80, 0.80), Vector3(1.10, 1.13, 1.16), Vector3(0.78, 0.80, 0.86)], ripple = Vector4(0.80, -0.60, 0.55, 0.10), glints = 0.8, steep = Vector2(0.45, 0.32)},
		far = {shader = "res://lands/volcanic/ground.gdshader", maps = "far", which = [0, 3, 4, 2, 10, 9, 6, 8, 2], tint = [Vector3(0.88, 0.90, 0.95), MOSS, Vector3(0.70, 0.82, 0.52), Vector3(0.95, 0.90, 0.88), Vector3(1.16, 1.22, 1.30), Vector3(0.96, 0.90, 0.84), 1.0, Vector3(0.90, 0.92, 0.94), Vector3(0.90, 0.86, 0.84)], steep = Vector2(0.60, 0.48), ragged = 2.0, bands = Vector3(1.0, 0.0, 0.0)},
		basalt = {shader = "rock", tall = 40.0, which = [14, 3, 5], tint = [Vector3(1.35, 1.35, 1.42), Vector3(0.70, 0.78, 0.48), 1.0], flat_ = 0.9, ragged = 1.8},
		boulder = {shader = "rock", planted = 1.0, which = [2, 3, 5], tint = [Vector3(0.86, 0.87, 0.92), Vector3(0.68, 0.72, 0.56), 1.0], flat_ = 0.45, sparkle = 0.5},
		pillow = {shader = "rock", planted = 1.0, which = [2, 3, 4], tint = [Vector3(0.62, 0.60, 0.58), Vector3(0.70, 0.74, 0.58), 1.0], flat_ = 0.05},
		plants = {shader = "fine", picture = "plants.png", tint = Vector3(0.86, 0.90, 0.97), sway = 0.10, lives = 0.7},
		planks = {shader = "rock", planted = 1.0, wrapped = 1.0, which = [12, 3, 5], tint = [Vector3(1.10, 1.12, 1.12), 1.0, 1.0], flat_ = 0.5},
		turf = {shader = "rock", tall = 40.0, which = [15, 11, 5], tint = [Vector3(0.95, 0.95, 0.95), Vector3(0.86, 0.90, 0.80), 1.0], flat_ = 0.12},
		boards = {shader = "rock", tall = 40.0, which = [12, 12, 8], tint = [Vector3(0.42, 0.38, 0.36), Vector3(1.25, 1.22, 1.12), 1.0], flat_ = 0.9},
		lamp = {shader = "res://lands/volcanic/lamp.gdshader"},
		pool = {shader = "res://lands/volcanic/pool.gdshader", bed_mid = Vector2(-14.0, 44.0), bed_wide = 128.0, floor_tint = Vector3(0.92, 0.94, 0.92)},
		bath = {shader = "res://lands/volcanic/pool.gdshader", floor_ = 8.0, floor_tint = Vector3(0.95, 0.95, 0.9)},
		mud = {shader = "res://lands/volcanic/mud.gdshader", tint = Vector3(1.25, 1.24, 1.22)},
		steam = {shader = "res://lands/volcanic/steam.gdshader"},
		jet = {shader = "res://lands/volcanic/geyser.gdshader"},
		dome = {shader = "res://lands/volcanic/dome.gdshader"},
		fall = {shader = "res://lands/volcanic/fall.gdshader"},
	},
	hours = [
		{at = 0.0, air = Vector3(0.070, 0.095, 0.140), glow = Vector3(0.03, 0.05, 0.06), top = Vector3(0.018, 0.032, 0.062), cloud = Vector3(0.12, 0.16, 0.21), under = Vector3(0.05, 0.07, 0.11), up = Vector3(0.19, 0.26, 0.36), down = Vector3(0.10, 0.14, 0.21), sun = Vector3(0.20, 0.28, 0.37), stars = 1.0, far = 3000.0, mist = 0.10},
		{at = 5.0, air = Vector3(0.11, 0.14, 0.20), glow = Vector3(0.05, 0.05, 0.06), top = Vector3(0.032, 0.052, 0.095), cloud = Vector3(0.16, 0.19, 0.26), under = Vector3(0.07, 0.10, 0.15), up = Vector3(0.21, 0.28, 0.38), down = Vector3(0.11, 0.15, 0.22), sun = Vector3(0.18, 0.25, 0.33), stars = 0.8, far = 2500.0, mist = 0.40},
		{at = 6.4, air = Vector3(0.47, 0.42, 0.46), glow = Vector3(0.36, 0.17, 0.07), top = Vector3(0.18, 0.23, 0.35), cloud = Vector3(0.80, 0.56, 0.48), under = Vector3(0.32, 0.31, 0.38), up = Vector3(0.40, 0.44, 0.54), down = Vector3(0.20, 0.20, 0.24), sun = Vector3(0.90, 0.46, 0.24), stars = 0.0, far = 1900.0, mist = 0.75},
		{at = 7.8, air = Vector3(0.56, 0.54, 0.56), glow = Vector3(0.30, 0.18, 0.08), top = Vector3(0.24, 0.32, 0.44), cloud = Vector3(0.88, 0.75, 0.65), under = Vector3(0.42, 0.43, 0.49), up = Vector3(0.45, 0.50, 0.59), down = Vector3(0.23, 0.24, 0.27), sun = Vector3(0.88, 0.60, 0.38), stars = 0.0, far = 2300.0, mist = 0.50},
		{at = 10.0, air = Vector3(0.56, 0.61, 0.66), glow = Vector3(0.14, 0.11, 0.07), top = Vector3(0.25, 0.36, 0.49), cloud = Vector3(0.84, 0.83, 0.80), under = Vector3(0.46, 0.49, 0.54), up = Vector3(0.49, 0.55, 0.63), down = Vector3(0.25, 0.27, 0.29), sun = Vector3(0.68, 0.57, 0.44), stars = 0.0, far = 3400.0, mist = 0.14},
		{at = 13.0, air = Vector3(0.55, 0.61, 0.67), glow = Vector3(0.09, 0.08, 0.06), top = Vector3(0.23, 0.35, 0.49), cloud = Vector3(0.84, 0.84, 0.82), under = Vector3(0.47, 0.50, 0.56), up = Vector3(0.49, 0.55, 0.63), down = Vector3(0.25, 0.27, 0.29), sun = Vector3(0.64, 0.55, 0.43), stars = 0.0, far = 3700.0, mist = 0.08},
		{at = 16.0, air = Vector3(0.56, 0.57, 0.60), glow = Vector3(0.20, 0.14, 0.07), top = Vector3(0.23, 0.33, 0.46), cloud = Vector3(0.88, 0.79, 0.68), under = Vector3(0.43, 0.45, 0.51), up = Vector3(0.47, 0.52, 0.60), down = Vector3(0.25, 0.26, 0.28), sun = Vector3(0.88, 0.67, 0.44), stars = 0.0, far = 3300.0, mist = 0.10},
		{at = 18.0, air = Vector3(0.53, 0.45, 0.45), glow = Vector3(0.38, 0.18, 0.06), top = Vector3(0.20, 0.26, 0.38), cloud = Vector3(0.92, 0.63, 0.46), under = Vector3(0.36, 0.34, 0.40), up = Vector3(0.40, 0.43, 0.52), down = Vector3(0.22, 0.21, 0.24), sun = Vector3(1.02, 0.56, 0.28), stars = 0.0, far = 2700.0, mist = 0.24},
		{at = 19.1, air = Vector3(0.35, 0.30, 0.36), glow = Vector3(0.38, 0.15, 0.05), top = Vector3(0.12, 0.16, 0.26), cloud = Vector3(0.68, 0.40, 0.36), under = Vector3(0.21, 0.22, 0.30), up = Vector3(0.31, 0.35, 0.46), down = Vector3(0.17, 0.18, 0.23), sun = Vector3(0.68, 0.29, 0.16), stars = 0.05, far = 2500.0, mist = 0.34},
		{at = 20.2, air = Vector3(0.155, 0.18, 0.25), glow = Vector3(0.09, 0.05, 0.05), top = Vector3(0.048, 0.076, 0.135), cloud = Vector3(0.22, 0.24, 0.31), under = Vector3(0.10, 0.125, 0.18), up = Vector3(0.24, 0.30, 0.41), down = Vector3(0.13, 0.16, 0.23), sun = Vector3(0.12, 0.17, 0.22), stars = 0.5, far = 2700.0, mist = 0.20},
		{at = 21.5, air = Vector3(0.078, 0.105, 0.155), glow = Vector3(0.03, 0.05, 0.06), top = Vector3(0.020, 0.035, 0.068), cloud = Vector3(0.125, 0.165, 0.22), under = Vector3(0.055, 0.075, 0.115), up = Vector3(0.20, 0.27, 0.37), down = Vector3(0.105, 0.145, 0.215), sun = Vector3(0.20, 0.28, 0.37), stars = 1.0, far = 3000.0, mist = 0.12},
	],
}
