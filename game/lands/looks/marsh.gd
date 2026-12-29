extends RefCounted
## How the reed marsh is painted and lit. What each word means: game/lands/README.md
## Its own stuffs (tools/art/lands/marsh_tiles.py): mud 0, sedge 1, crackmud 2, palesand 3, drygrass 4, bed 5, tar 6, wood 7, rope 8, hide 9, thatch 10, bundle 11, mat 12,
## litter 13, stacked 14, tops 15, trodden 16, palm 17

const LITTER := Vector3(0.80, 0.80, 0.86)
const GREEN := Vector3(0.86, 0.80, 0.78)
const DRY := Vector3(0.74, 0.74, 0.76)
const SAND := Vector3(0.76, 0.80, 0.88)
const LOOK := {
	tiles = "res://assets/lands/marsh/tiles.png",
	light = Vector2(1.0, 1.35),
	grows = 1.2,
	mist_top = 7.0,
	near = 0.80,
	near_sun = 0.50,
	wind = Vector4(0.25, 0.0009, 0.0030, 0.0012),
	sky = {climbs = 0.85, far_rock = Vector3(0.34, 0.33, 0.30), far_snow = Vector3(0.44, 0.42, 0.38)},
	paints = {
		near = {shader = "res://lands/marsh/ground.gdshader", maps = "near", which = [0, 13, 1, 3, 2, 14], tint = [Vector3(0.92, 0.90, 0.88), LITTER, GREEN, SAND, Vector3(0.82, 0.82, 0.86), Vector3(0.62, 0.60, 0.62)], steep = Vector2(0.72, 0.60), north = 4.0, north_tint = DRY},
		far = {shader = "res://lands/marsh/ground.gdshader", maps = "far", mirrored = true, which = [15, 4, 3, 2, 0, 15], tint = [Vector3(1.0, 0.92, 0.86), DRY, SAND, Vector3(0.82, 0.82, 0.86), 1.0, Vector3(0.80, 0.74, 0.68)], steep = Vector2(0.5, 0.4), ragged = 2.0},
		mere = {shader = "res://lands/marsh/mere.gdshader"},
		reeds = {shader = "res://lands/marsh/reeds.gdshader", mirrored = true, picture = "plants.png", tint = Vector3(0.94, 0.96, 0.90), other = Vector3(1.04, 0.96, 0.88)},
		edge = {shader = "res://lands/marsh/edge.gdshader", mirrored = true, picture = "plants.png", tint = Vector3(0.94, 0.96, 0.90), other = Vector3(1.04, 0.96, 0.88)},
		crown = {shader = "res://lands/marsh/crown.gdshader", tile = 15.0, tint = Vector3(1.0, 0.92, 0.86)},
		woven = {shader = "res://lands/marsh/woven.gdshader", mirrored = true},
		fray = {shader = "plant", picture = "plants.png", mirrored = true, sway = 0.02, tint = Vector3(0.86, 0.82, 0.80), other = Vector3(0.94, 0.88, 0.84), lives = 0.5},
		weed = {shader = "plant", picture = "plants.png", mirrored = true, sway = 0.0, tint = Vector3(0.50, 0.58, 0.46), other = Vector3(0.58, 0.60, 0.44), lives = 0.05},
		bent = {shader = "res://lands/marsh/reeds.gdshader", mirrored = true, picture = "plants.png", tint = Vector3(0.96, 0.96, 0.90), other = Vector3(0.96, 0.96, 0.90), low_tint = Vector3(0.62, 0.56, 0.46), sway = 0.4},
		beams = {shader = "res://lands/marsh/beams.gdshader"},
		starlings = {shader = "res://lands/marsh/birds.gdshader", kind = 0.0, home = Vector3(-110.0, 36.0, 26.0)},
		geese = {shader = "res://lands/marsh/birds.gdshader", kind = 1.0, home = Vector3(0.0, 72.0, -170.0)},
		motes = {shader = "res://lands/marsh/motes.gdshader"},
		mist = {shader = "res://lands/marsh/mist.gdshader"},
		lily = {shader = "plant", picture = "plants.png", sway = 0.0, tint = Vector3(0.80, 0.86, 0.78), other = Vector3(0.92, 0.88, 0.74), lives = 0.15},
		grass = {shader = "plant", picture = "plants.png", sway = 0.10, gone = 46.0, tint = Vector3(0.88, 0.90, 0.82), other = Vector3(1.0, 0.92, 0.80), lives = 0.7},
		palmwood = {shader = "rock", planted = 1.0, wrapped = 1.0, mirrored = true, which = [17, 0, 0], tint = [Vector3(0.84, 0.80, 0.78), 1.0, 1.0], flat_ = 0.0},
		fronds = {shader = "plant", picture = "plants.png", mirrored = true, sway = 0.16, tint = Vector3(0.74, 0.76, 0.68), other = Vector3(0.84, 0.80, 0.68), lives = 0.5},
		bark = {shader = "rock", planted = 1.0, wrapped = 1.0, which = [7, 0, 0], tint = [Vector3(0.80, 0.70, 0.62), 1.0, 1.0], flat_ = 0.0},
		boughs = {shader = "plant", picture = "plants.png", sway = 0.10, tint = Vector3(0.62, 0.66, 0.54), other = Vector3(0.72, 0.68, 0.60), lives = 0.35},
		far_trees = {shader = "sprite", picture = "trees.png", mirrored = true, first = Vector3(0.090, 0.088, 0.062), third = Vector3(0.115, 0.100, 0.075), second = Vector3(0.300, 0.300, 0.190)},
	},
	hours = [
		{at = 0.0, air = Vector3(0.085, 0.115, 0.155), glow = Vector3(0.03, 0.045, 0.065), top = Vector3(0.020, 0.036, 0.068), cloud = Vector3(0.13, 0.17, 0.23), under = Vector3(0.06, 0.085, 0.12), up = Vector3(0.26, 0.35, 0.45), down = Vector3(0.16, 0.19, 0.22), sun = Vector3(0.26, 0.36, 0.46), stars = 1.0, far = 2000.0, mist = 0.20},
		{at = 5.2, air = Vector3(0.17, 0.18, 0.23), glow = Vector3(0.07, 0.05, 0.05), top = Vector3(0.045, 0.070, 0.125), cloud = Vector3(0.19, 0.22, 0.29), under = Vector3(0.09, 0.12, 0.17), up = Vector3(0.24, 0.31, 0.40), down = Vector3(0.15, 0.17, 0.20), sun = Vector3(0.18, 0.25, 0.34), stars = 0.7, far = 1500.0, mist = 0.55},
		{at = 6.3, air = Vector3(0.62, 0.51, 0.47), glow = Vector3(0.34, 0.17, 0.07), top = Vector3(0.27, 0.32, 0.41), cloud = Vector3(0.86, 0.65, 0.56), under = Vector3(0.44, 0.40, 0.44), up = Vector3(0.50, 0.52, 0.56), down = Vector3(0.29, 0.26, 0.23), sun = Vector3(0.95, 0.52, 0.30), stars = 0.0, far = 1100.0, mist = 0.72},
		{at = 7.6, air = Vector3(0.68, 0.62, 0.55), glow = Vector3(0.28, 0.17, 0.08), top = Vector3(0.30, 0.38, 0.47), cloud = Vector3(0.92, 0.79, 0.67), under = Vector3(0.52, 0.50, 0.51), up = Vector3(0.57, 0.61, 0.62), down = Vector3(0.33, 0.31, 0.25), sun = Vector3(1.04, 0.70, 0.43), stars = 0.0, far = 1300.0, mist = 0.45},
		{at = 10.0, air = Vector3(0.65, 0.66, 0.62), glow = Vector3(0.16, 0.12, 0.07), top = Vector3(0.29, 0.40, 0.49), cloud = Vector3(0.88, 0.85, 0.78), under = Vector3(0.55, 0.56, 0.57), up = Vector3(0.61, 0.67, 0.67), down = Vector3(0.36, 0.36, 0.28), sun = Vector3(0.95, 0.79, 0.56), stars = 0.0, far = 1800.0, mist = 0.18},
		{at = 13.0, air = Vector3(0.64, 0.67, 0.65), glow = Vector3(0.10, 0.09, 0.06), top = Vector3(0.28, 0.40, 0.50), cloud = Vector3(0.88, 0.87, 0.83), under = Vector3(0.56, 0.58, 0.60), up = Vector3(0.62, 0.69, 0.69), down = Vector3(0.38, 0.38, 0.29), sun = Vector3(0.90, 0.78, 0.58), stars = 0.0, far = 2000.0, mist = 0.08},
		{at = 16.0, air = Vector3(0.66, 0.62, 0.55), glow = Vector3(0.22, 0.15, 0.06), top = Vector3(0.29, 0.38, 0.46), cloud = Vector3(0.91, 0.82, 0.68), under = Vector3(0.54, 0.51, 0.51), up = Vector3(0.58, 0.62, 0.62), down = Vector3(0.36, 0.33, 0.25), sun = Vector3(1.04, 0.79, 0.50), stars = 0.0, far = 1800.0, mist = 0.10},
		{at = 18.0, air = Vector3(0.64, 0.50, 0.42), glow = Vector3(0.38, 0.20, 0.07), top = Vector3(0.27, 0.32, 0.41), cloud = Vector3(0.93, 0.67, 0.48), under = Vector3(0.47, 0.40, 0.43), up = Vector3(0.48, 0.50, 0.53), down = Vector3(0.31, 0.26, 0.21), sun = Vector3(1.16, 0.66, 0.35), stars = 0.0, far = 1600.0, mist = 0.18},
		{at = 19.1, air = Vector3(0.46, 0.35, 0.37), glow = Vector3(0.38, 0.16, 0.05), top = Vector3(0.17, 0.20, 0.31), cloud = Vector3(0.74, 0.44, 0.37), under = Vector3(0.29, 0.26, 0.34), up = Vector3(0.36, 0.38, 0.47), down = Vector3(0.23, 0.21, 0.22), sun = Vector3(0.72, 0.30, 0.16), stars = 0.05, far = 1500.0, mist = 0.28},
		{at = 20.2, air = Vector3(0.20, 0.195, 0.255), glow = Vector3(0.10, 0.06, 0.05), top = Vector3(0.055, 0.080, 0.150), cloud = Vector3(0.25, 0.25, 0.33), under = Vector3(0.13, 0.145, 0.20), up = Vector3(0.24, 0.30, 0.40), down = Vector3(0.15, 0.17, 0.21), sun = Vector3(0.12, 0.17, 0.23), stars = 0.5, far = 1700.0, mist = 0.26},
		{at = 21.5, air = Vector3(0.095, 0.130, 0.170), glow = Vector3(0.03, 0.045, 0.065), top = Vector3(0.022, 0.040, 0.075), cloud = Vector3(0.14, 0.18, 0.24), under = Vector3(0.065, 0.09, 0.13), up = Vector3(0.27, 0.36, 0.46), down = Vector3(0.16, 0.195, 0.225), sun = Vector3(0.26, 0.36, 0.46), stars = 1.0, far = 2000.0, mist = 0.20},
	],
}
