extends RefCounted
## The popular meats, each a piece as it comes from the butcher. What a cut shows is built, not painted: see README.md.
## Everything measured comes from art/meats.json, made by tools/art/meats.py together with shapes and pictures. Here stands only what the kitchen has to know.
## A whole turkey is an animal like the hen: animals/part.gd.

var title := "Meats"
var node := "res://meats/meats.gd"

const DIR := "res://meats/art/"

## how they lie in the crate, where a heap that makes itself looked wrong. places: x, y, z and how it is turned, as in pantry/pantry.gd
const LIE := {
	beef_shank = {heap = {many = [], high = 0.06}, places = [[-0.042, 0.070, 0.064, 0.0, 52.0, -58.0], [-0.010, 0.070, 0.017, 0.0, 58.0, -57.0], [0.022, 0.070, -0.031, 0.0, 54.0, -59.0]]},      # leaning on one another like slices of a loaf: two flat ones side by side looked at you
	camel = {heap = {many = [[2, 1, 0.014, 0.150, 0.20]], turn = 7.0, tip = 2.0, yaw = -84.0, high = 0.09}, places = [[0.004, 0.096, -0.006, 0.0, -66.0, 0.0]]},      # its fat to the back
	hen_wing = {heap = {many = [[2, 2, 0.014, 0.150, 0.112], [2, 2, 0.038, 0.142, 0.108]], turn = 11.0, tip = 5.0, yaw = 180.0, high = 0.064}, places = [[-0.060, 0.064, 0.022, 0.0, 170.0, 0.0], [0.082, 0.064, 0.004, 0.0, 186.0, 0.0]]},      # the cut end to the cook: seen from behind it was a pale knob
}

## grip: where a hand takes it. "top": from above, `r` how wide the hand is. Or the thin end of a bone: [from, to, thick]
## stall: its crate on the butcher's stall, column 0 to 4 from the left as one stands before it, step 0 to 2. same: what it is for the larder, if that has no line for it.
## bone: a line through its bone; the cleaver goes through that one, and one hears it
const ALL := {
	# ---- what everybody eats
	chicken_fillet = {stall = Vector2i(0, 0), r = 0.032, same = "chicken", more = {out = Color(0.86, 0.74, 0.52), nature = {skin = ""}}},
	liver = {stall = Vector2i(1, 0), r = 0.046, more = {out = Color(0.42, 0.25, 0.17), fibres = 0.0, juice = 0.75, glide = 0.5}},
	beef_shank = {stall = Vector2i(2, 0), r = 0.046, bone = [Vector3(0.0, -0.001, 0.003), Vector3(0.0, 0.050, 0.003)]},
	lamb_shank = {stall = Vector2i(3, 0), grip = [Vector3(0.0, 0.0185, 0.090), Vector3(0.0, 0.0185, 0.139), 0.0125]},
	sausage = {stall = Vector2i(4, 0), edge = Vector2(0.083, 0.013), more = {out = Color(0.60, 0.33, 0.20), hollow = true, glide = 0.5, fibres = 0.0, falls = 0.8}},
	# ---- birds, and what keeps
	hen_wing = {stall = Vector2i(0, 1), r = 0.024, same = "chicken", more = {out = Color(0.86, 0.70, 0.42), hollow = true}},
	quail = {stall = Vector2i(1, 1), r = 0.040, more = {out = Color(0.80, 0.62, 0.38), hollow = true}},
	turkey_drum = {stall = Vector2i(2, 1), same = "turkey", grip = [Vector3(0.0, 0.0195, 0.105), Vector3(0.0, 0.0195, 0.146), 0.0135], bone = [Vector3(0.013, 0.026, -0.070), Vector3(0.0, 0.019, 0.160)], more = {out = Color(0.72, 0.50, 0.32)}},
	lamb_rack = {stall = Vector2i(3, 1), r = 0.046, at = Vector3(-0.026, 0, 0), same = "lamb_ribs", more = {hollow = true}},
	pastirma = {stall = Vector2i(4, 1), r = 0.036, more = {out = Color(0.34, 0.13, 0.08), juice = 0.15, glide = 0.3, saw = false}},
	# ---- large ones, and from far away
	tomahawk = {stall = Vector2i(0, 2), same = "beef", grip = [Vector3(0.008, 0.019, 0.085), Vector3(0.027, 0.019, 0.126), 0.0125], more = {hollow = true}},
	short_ribs = {stall = Vector2i(1, 2), r = 0.050, more = {hollow = true}},
	brisket = {stall = Vector2i(2, 2), r = 0.050},
	venison = {stall = Vector2i(3, 2), r = 0.040, more = {out = Color(0.50, 0.27, 0.19)}},
	camel = {stall = Vector2i(4, 2), r = 0.052},
}
## the stall: see TABLES in core/places.gd and BODY in stations/stations.gd. Its steps are the same numbers as in tools/stations/meat_stall.py
const STALL := "meats"
const APART := 0.352
const STEP := Vector2(0.2867, 0.130)
const LOW := 0.88
const FRONT := -0.430

var cards := {}
var foods := {}
var shapes := {}
var same := {}
var crates := {}

## seven dots by seven for the slate, nothing like a cross
var chalk := {
	chicken_fillet = {picture = ["...##..", "..####.", ".#####.", ".#####.", "#####..", "####...", "##....."], colour = Color(0.88, 0.72, 0.52), order = 0.21},
	liver = {picture = [".......", ".####..", "######.", "#######", "##.####", ".#..###", "......."], colour = Color(0.58, 0.20, 0.14), order = 0.12},
	beef_shank = {picture = ["..###..", ".#####.", "###.###", "##...##", "###.###", ".#####.", "..###.."], colour = Color(0.72, 0.26, 0.18), order = 0.11},
	lamb_shank = {picture = ["####...", "#####..", "#####..", ".####..", "...##..", "....##.", ".....#."], colour = Color(0.78, 0.36, 0.26), order = 0.13},
	sausage = {picture = [".#####.", "#.....#", "#.###.#", "#.#.#.#", "#...#.#", "#####.#", "......#"], colour = Color(0.74, 0.30, 0.18), order = 0.14},
	hen_wing = {picture = [".##....", "####...", ".####..", "..###..", "...##..", "..####.", ".....##"], colour = Color(0.86, 0.66, 0.44), order = 0.22},
	quail = {picture = ["...##..", "..####.", ".#####.", "######.", "#####..", ".###.#.", "..#...#"], colour = Color(0.82, 0.62, 0.42), order = 0.23},
	turkey_drum = {picture = [".####..", "######.", "######.", ".#####.", "...###.", ".....##", "....##."], colour = Color(0.80, 0.56, 0.36), order = 0.24},
	lamb_rack = {picture = ["#.#.#.#", "#.#.#.#", "#.#.#.#", "#######", "#######", "#######", ".#####."], colour = Color(0.84, 0.44, 0.34), order = 0.15},
	pastirma = {picture = [".......", "######.", "#.#.##.", "##.#.##", "#.#.###", ".######", "......."], colour = Color(0.66, 0.26, 0.14), order = 0.16},
	tomahawk = {picture = ["...###.", "..#####", "..#####", "..#####", "..####.", ".##....", "##....."], colour = Color(0.76, 0.28, 0.20), order = 0.101},
	short_ribs = {picture = [".#####.", "#######", ".......", "#######", "#######", ".......", "##.#.##"], colour = Color(0.74, 0.30, 0.22), order = 0.102},
	brisket = {picture = [".......", ".#####.", "#######", ".......", "#######", "######.", "......."], colour = Color(0.70, 0.28, 0.20), order = 0.103},
	venison = {picture = [".....##", "...####", "..####.", ".####..", "####...", "###....", "#......"], colour = Color(0.60, 0.18, 0.15), order = 0.17},
	camel = {picture = ["..##...", ".####..", ".#####.", "#######", "#######", "#######", "......."], colour = Color(0.70, 0.32, 0.22), order = 0.18},
}

## Until there are bigger places that sell them, travelers bring them. The first five are also in the small village's shop, see WARES in evening/worth.gd. `after`: cozy things come in between.
## No `parts`: the stall is no way of cooking one has to get first, it comes by itself with its first crate, see meats.gd
var gifts := [
	{id = "meats_1", shop = true, parts = [], after = ["cushions", "sack_8"], price = 26, look = "Crate", foods = ["chicken_fillet", "liver", "beef_shank", "lamb_shank", "sausage"], stands = _before(), say = "What everybody eats. The sausage went round and round."},
	{id = "meats_2", parts = [], after = "lanterns", price = 32, look = "Crate", foods = ["hen_wing", "quail", "turkey_drum"], stands = _before(), say = "Small birds, and one big leg. Not from the same bird."},
	{id = "meats_3", parts = [], after = "cloths", price = 48, look = "Crate", foods = ["venison", "camel", "pastirma"], stands = _before(), say = "From far away. I walked behind it the whole time."},
	{id = "meats_4", parts = [], after = "mittens", price = 60, look = "Crate", foods = ["tomahawk", "short_ribs", "brisket", "lamb_rack"], stands = _before(), say = "Meat with handles. Somebody was thinking."},
]


func _init() -> void:
	for m: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(DIR + "meats.json")):
		if ALL.has(m.name):
			_add(m.name, m, ALL[m.name])


func _add(k: String, m: Dictionary, more: Dictionary) -> void:
	var lo := _v(m.lo)
	var hi := _v(m.hi)
	var mid := (lo + hi) * 0.5
	var grips := []
	if more.has("grip"):
		grips = [{bar = more.grip[0], to = more.grip[1], r = more.grip[2], back = Vector3(0, 1, 0), diag = 74.0, any = true}]
	elif more.has("edge"):
		grips = [{edge = Vector2(more.edge.x, more.edge.x), y = more.edge.y}]
	else:
		var at: Vector3 = more.get("at", Vector3(mid.x, 0, mid.z))
		grips = [{ball = Vector3(at.x, maxf(hi.y - more.r, more.r * 0.5), at.z), r = more.r, lean = 0.10}]
	cards[k] = {model = k.capitalize().replace(" ", ""), file = DIR + "meats.glb", paint = DIR + k + ".png", own = "res://meats/meat.gd", mass = snappedf(m.volume * 1060.0, 0.01), sound = "soft",
		solid = _solid(m, lo, hi), felt = _solid(m, lo, hi, true), grips = grips, food = true, goes_in = true, palm = 14.0, long = true}
	foods[k] = {axis = 2, hard = 0.004, skins = 0, snap = 1.0, glide = 0.10, saw = true, opens = 0.14, falls = 0.45, out = Color(0.62, 0.38, 0.26), juice = 0.60, density = 1060.0, spray = 0.0, sound = "meat",
		browns = 1.0, fibres = 1.0, dark = Color(m.done[0]), light = Color(m.done[1]), paint = DIR + k + ".png", gloss = m.gloss, deep = m}
	foods[k].merge(more.get("more", {}), true)
	if more.has("bone"):
		foods[k].bone = more.bone
	if more.has("same"):
		same[k] = more.same
	shapes[k] = {from = m.ends[0], to = m.ends[1], volume = m.volume, spine = m.spine.map(_v), wide = Vector2(m.wide[0], m.wide[1])}
	var on: Vector2i = more.stall
	crates[k] = {by = STALL, at = Vector3((2 - on.x) * APART, FRONT + STEP.x * (on.y + 0.5), 0), floor = LOW + STEP.y * on.y, late = true}
	crates[k].merge(LIE.get(k, {}))


## a long one is a few bars along its middle, everything else a slab. `felt`: as the fingers feel it, out to its skin
static func _solid(m: Dictionary, lo: Vector3, hi: Vector3, felt := false) -> Array:
	var size := hi - lo
	if size.z < size.x * 2.1:
		return [{box = (lo + hi) * 0.5, half = size * 0.5 * (Vector3.ONE if felt else Vector3(0.90, 0.95, 0.90))}]
	var out := []
	var at := func(t: float) -> Array:
		var i := mini(int(t * 15.0), 14)
		var q := _v(m.spine[i]).lerp(_v(m.spine[i + 1]), t * 15.0 - i)
		return [Vector3(q.x, q.y, lerpf(m.ends[0], m.ends[1], t)), q.z * (1.0 if felt else minf(m.wide[0], m.wide[1]) * 0.96)]
	for k in 3:
		var a: Array = at.call([0.14, 0.42, 0.70][k])
		var b: Array = at.call([0.42, 0.70, 0.94][k])
		out.append({bar = a[0], to = b[0], r = (a[1] + b[1]) * 0.5 if felt else minf(a[1], b[1])})
	return out


## where somebody sets such a crate down: before the stall
static func _before() -> Vector3:
	var p := Places.on_table(STALL, 0.0, -0.95, 0.0)
	return Vector3(p.x, 0.0, p.z)


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
