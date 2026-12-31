extends RefCounted
## How the open sea is painted and lit. What each word means: game/lands/README.md, for the water: game/lands/water/README.md

const LOOK := {
	light = Vector2(1.25, 1.70),
	grows = 1.35,
	mist_top = 14.0,
	near = 0.80,
	near_sun = 0.52,
	wind = Vector4(0.62, 0.00075, -0.0075, 0.0020),
	sky = {climbs = 0.80, far_rock = Vector3(0.25, 0.28, 0.32), far_snow = Vector3(0.25, 0.28, 0.32)},
	paints = {
		bed = {shader = "res://lands/ocean/bed.gdshader"},
		open = {shader = "res://lands/water/open.gdshader", cells = 128, finest = 0.4, rings = 8},
		deck = {shader = "res://lands/cliffs/deck.gdshader"},
		overcast = {shader = "res://lands/ocean/overcast.gdshader"},
		boat = {shader = "res://lands/water/afloat.gdshader"},
		whale = {shader = "res://lands/water/afloat.gdshader"},
		spume = {shader = "res://lands/water/spume.gdshader"},
		downpour = {shader = "res://lands/water/downpour.gdshader"},
		glider = {shader = "res://lands/ocean/glider.gdshader"},
		breath = {shader = "res://lands/ocean/breath.gdshader"},
		rain = {shader = "res://lands/cliffs/rain.gdshader"},
	},
	hours = [
		{at = 0.0, air = Vector3(0.080, 0.115, 0.160), glow = Vector3(0.03, 0.05, 0.06), top = Vector3(0.018, 0.034, 0.062), cloud = Vector3(0.13, 0.17, 0.22), under = Vector3(0.055, 0.08, 0.115), up = Vector3(0.17, 0.25, 0.34), down = Vector3(0.09, 0.13, 0.18), sun = Vector3(0.24, 0.32, 0.40), stars = 1.0, far = 3000.0, mist = 0.05},
		{at = 5.2, air = Vector3(0.12, 0.155, 0.21), glow = Vector3(0.05, 0.05, 0.06), top = Vector3(0.035, 0.058, 0.10), cloud = Vector3(0.17, 0.20, 0.26), under = Vector3(0.075, 0.10, 0.145), up = Vector3(0.270, 0.365, 0.486), down = Vector3(0.135, 0.189, 0.257), sun = Vector3(0.20, 0.27, 0.35), stars = 0.8, far = 2600.0, mist = 0.15},
		{at = 6.5, air = Vector3(0.47, 0.45, 0.48), glow = Vector3(0.30, 0.15, 0.07), top = Vector3(0.19, 0.25, 0.34), cloud = Vector3(0.80, 0.60, 0.52), under = Vector3(0.33, 0.33, 0.39), up = Vector3(0.448, 0.496, 0.590), down = Vector3(0.236, 0.271, 0.295), sun = Vector3(0.935, 0.506, 0.275), stars = 0.0, far = 1900.0, mist = 0.35},
		{at = 8.0, air = Vector3(0.56, 0.59, 0.61), glow = Vector3(0.22, 0.15, 0.08), top = Vector3(0.25, 0.35, 0.45), cloud = Vector3(0.88, 0.80, 0.70), under = Vector3(0.42, 0.45, 0.49), up = Vector3(0.598, 0.666, 0.748), down = Vector3(0.326, 0.367, 0.367), sun = Vector3(1.025, 0.781, 0.512), stars = 0.0, far = 2400.0, mist = 0.18},
		{at = 11.0, air = Vector3(0.55, 0.61, 0.65), glow = Vector3(0.10, 0.09, 0.06), top = Vector3(0.22, 0.34, 0.46), cloud = Vector3(0.88, 0.88, 0.85), under = Vector3(0.44, 0.48, 0.52), up = Vector3(0.644, 0.728, 0.812), down = Vector3(0.364, 0.406, 0.406), sun = Vector3(0.983, 0.882, 0.693), stars = 0.0, far = 3200.0, mist = 0.04},
		{at = 14.0, air = Vector3(0.55, 0.60, 0.64), glow = Vector3(0.10, 0.09, 0.06), top = Vector3(0.21, 0.33, 0.45), cloud = Vector3(0.88, 0.87, 0.84), under = Vector3(0.44, 0.47, 0.52), up = Vector3(0.630, 0.714, 0.812), down = Vector3(0.364, 0.406, 0.406), sun = Vector3(1.008, 0.882, 0.680), stars = 0.0, far = 3300.0, mist = 0.02},
		{at = 16.5, air = Vector3(0.56, 0.57, 0.58), glow = Vector3(0.20, 0.14, 0.07), top = Vector3(0.21, 0.31, 0.42), cloud = Vector3(0.90, 0.81, 0.69), under = Vector3(0.41, 0.43, 0.48), up = Vector3(0.571, 0.639, 0.734), down = Vector3(0.326, 0.367, 0.367), sun = Vector3(1.104, 0.840, 0.540), stars = 0.0, far = 3000.0, mist = 0.03},
		{at = 18.2, air = Vector3(0.52, 0.45, 0.44), glow = Vector3(0.38, 0.19, 0.07), top = Vector3(0.18, 0.25, 0.36), cloud = Vector3(0.95, 0.64, 0.45), under = Vector3(0.33, 0.32, 0.40), up = Vector3(0.448, 0.499, 0.614), down = Vector3(0.256, 0.282, 0.307), sun = Vector3(1.142, 0.627, 0.314), stars = 0.0, far = 2700.0, mist = 0.06},
		{at = 19.2, air = Vector3(0.36, 0.31, 0.36), glow = Vector3(0.38, 0.15, 0.05), top = Vector3(0.11, 0.16, 0.26), cloud = Vector3(0.72, 0.40, 0.33), under = Vector3(0.19, 0.21, 0.29), up = Vector3(0.384, 0.456, 0.598), down = Vector3(0.214, 0.242, 0.299), sun = Vector3(0.714, 0.304, 0.168), stars = 0.05, far = 2500.0, mist = 0.08},
		{at = 20.3, air = Vector3(0.16, 0.19, 0.25), glow = Vector3(0.08, 0.05, 0.05), top = Vector3(0.05, 0.08, 0.14), cloud = Vector3(0.22, 0.24, 0.30), under = Vector3(0.10, 0.12, 0.17), up = Vector3(0.269, 0.346, 0.461), down = Vector3(0.141, 0.179, 0.243), sun = Vector3(0.12, 0.16, 0.20), stars = 0.5, far = 2700.0, mist = 0.06},
		{at = 21.6, air = Vector3(0.088, 0.122, 0.170), glow = Vector3(0.03, 0.05, 0.06), top = Vector3(0.020, 0.038, 0.070), cloud = Vector3(0.14, 0.18, 0.23), under = Vector3(0.058, 0.085, 0.12), up = Vector3(0.18, 0.26, 0.35), down = Vector3(0.095, 0.135, 0.185), sun = Vector3(0.24, 0.32, 0.40), stars = 1.0, far = 3000.0, mist = 0.05},
	],
}
