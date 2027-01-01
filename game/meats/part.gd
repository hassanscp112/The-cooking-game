extends RefCounted
## The popular meats, each a piece as it comes from the butcher. What a cut shows is built, not painted: see README.md.
## Everything measured comes from art/meats.json, made by tools/art/meats.py together with shapes and pictures. Here stands only what the kitchen has to know.

var title := "Meats"

const DIR := "res://meats/art/"

## tastes: what it is in the kitchen, see cooking/larder.gd. grip: where a hand takes it, "ball" the middle, or the end of its bone [from, to, thick]
const ALL := {
	tomahawk = {grip = [Vector3(-0.006, 0.019, 0.060), Vector3(-0.001, 0.019, 0.125), 0.0115]},
	short_ribs = {}, brisket = {}, beef_shank = {}, liver = {}, lamb_rack = {}, lamb_shank = {}, turkey_leg = {}, quail = {}, chicken_fillet = {}, chicken_wing = {}, venison = {}, camel = {}, sausage = {}, pastirma = {},
}

var cards := {}
var foods := {}
var shapes := {}


func _init() -> void:
	for m: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(DIR + "meats.json")):
		if ALL.has(m.name):
			_add(m.name, m, ALL[m.name])


func _add(k: String, m: Dictionary, more: Dictionary) -> void:
	var lo := _v(m.lo)
	var hi := _v(m.hi)
	var mid := (lo + hi) * 0.5
	var grips := [{ball = mid, r = clampf((hi.y - lo.y) * 0.5, 0.016, 0.045)}]
	if more.get("grip") is Array:
		grips = [{bar = more.grip[0], to = more.grip[1], r = more.grip[2], back = Vector3(0, 1, 0), diag = 74.0, any = true}]
	cards[k] = {model = String(m.name).capitalize().replace(" ", ""), file = DIR + "meats.glb", paint = DIR + k + ".png", own = "res://meats/meat.gd", mass = snappedf(m.volume * 1060.0, 0.01), sound = "soft",
		solid = more.get("solid", [{box = mid, half = (hi - lo) * 0.5 * 0.94}]), grips = grips, food = true, goes_in = true, palm = 14.0}
	foods[k] = {axis = 2, hard = 0.004, skins = 0, snap = 1.0, glide = 0.10, saw = true, opens = 0.14, falls = 0.45, out = Color(0.62, 0.38, 0.26), juice = 0.60, density = 1060.0, spray = 0.0, sound = "meat",
		browns = 1.0, fibres = 1.0, dark = Color(m.done[0]), light = Color(m.done[1]), paint = DIR + k + ".png", gloss = m.gloss, deep = m}
	foods[k].merge(more.get("food", {}), true)
	shapes[k] = {from = m.ends[0], to = m.ends[1], volume = m.volume, spine = m.spine.map(_v), wide = Vector2(m.wide[0], m.wide[1])}


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
