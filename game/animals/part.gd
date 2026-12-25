extends RefCounted
## Whole animals: raw on the bench beside the spit, roasted on it, taken apart before or after. See core/plugs.gd and animals/README.md.
## Everything here is worked out from one file for each animal, made by tools/art/animals.py. Another animal: one more line in SPECIES.

var title := "Animals"
var node := "res://animals/animals.gd"
var gift := {id = "sheep", price = 130, look = "Spit", parts = ["Spit", "Animals"], makes = ["roast"], stands = Vector3(-6.15, 0.0, 4.85), say = "A whole sheep. It is heavy, bring your other hand too."}

## the animal and what its meat is called in the kitchen. `holds`: which part carries which others; when it comes off, they do too
const SPECIES := {
	sheep = {meat = "lamb", sound = "soft", holds = {ribs = ["shoulder"], ribs_b = ["shoulder_b"], saddle = ["leg", "leg_b", "tail"]}},
}
const DIR := "res://animals/"

var cards := {}
var foods := {}
var shapes := {}


func _init() -> void:
	for s: String in SPECIES:
		_read(s, SPECIES[s])


func _read(s: String, about: Dictionary) -> void:
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + s + ".json"))
	var plan := []
	var all := 0.0
	var names: Array = file.parts.map(func(p: Dictionary) -> String: return p.name)
	for p: Dictionary in file.parts:
		var k: String = about.meat + "_" + p.name
		var paint: String = DIR + p.paint
		var grams: float = p.volume * 1050.0
		all += grams
		cards[k] = {model = p.model, file = DIR + s + ".glb", paint = paint, own = DIR + "limb.gd", mass = snappedf(grams, 0.01), sound = about.sound, food = true, goes_in = true, any_way = true,
			solid = _solid(p), grips = _grips(p)}
		foods[k] = {axis = int(p.axis), hard = 0.004, skins = 0, snap = 1.0, glide = 0.10, saw = true, opens = 0.16, falls = 0.45, out = Color(0.62, 0.38, 0.26), juice = 0.55, density = 1050.0, spray = 0.0,
			sound = "meat", browns = 1.0, dark = Color(0.27, 0.125, 0.06), light = Color(0.66, 0.47, 0.29), paint = paint, joint = {at = _v(p.joint), out = _v(p.out)}, net = p}
		if int(p.axis) == 1:                                     # it is laid down on its hollow side
			cards[k].lay = Vector3(0, 0, 90.0 if p.out[0] > 0.0 else -90.0)
			# a side of ribs hangs along the whole backbone: wherever one chops it, it comes off there
			foods[k].joint.near = 0.16
		if p.has("bone"):
			foods[k].bone = [_v(p.bone[0]), _v(p.bone[1])]
		var spine := []
		for q: Array in p.spine:
			spine.append(_v(q))
		shapes[k] = {from = p.ends[0], to = p.ends[1], volume = p.volume, spine = spine, wide = Vector2(p.wide[0], p.wide[1])}
		var b: Array = p.basis
		plan.append({kind = k, name = p.name, at = Transform3D(Basis(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]), Vector3(b[6], b[7], b[8])).orthonormalized(), _v(p.at)),
			holds = about.holds.get(p.name, []).map(func(n: String) -> int: return names.find(n))})
	cards[s] = {model = s.capitalize() + "_Cords", file = DIR + s + ".glb", paint = "res://assets/scans/rope.png", own = DIR + "animal.gd", mass = snappedf(all, 0.1), sound = about.sound, two = true, plan = plan, meat = about.meat,
		solid = [{box = Vector3(0, -0.03, -0.02), half = Vector3(0.10, 0.115, 0.40)}],
		grips = _by_the_legs(file.parts, plan), spot = Vector3(0.0, -0.45, -0.74)}


## a whole one is carried by its legs, one hand in front and one behind: where a shank is thin enough for a fist
static func _by_the_legs(parts: Array, plan: Array) -> Array:
	var out := []
	for i in parts.size():
		if parts[i].name.trim_suffix("_b") in ["shoulder", "leg"]:
			var s: Array = parts[i].spine
			var step: float = (parts[i].ends[1] - parts[i].ends[0]) / 15.0
			var spots := []
			for n: int in [11, 13]:
				spots.append(plan[i].at * Vector3(s[n][0], s[n][1], parts[i].ends[0] + step * n))
			out.append({bar = spots[1], to = spots[0], r = s[12][2]})
	return out


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## a few simple bodies for the eye and for the table: bars along its middle, a slab for what is flat
static func _solid(p: Dictionary) -> Array:
	var s: Array = p.spine
	var lo: float = p.ends[0]
	var hi: float = p.ends[1]
	var place := func(t: float) -> Array:                      # [middle, thick] at this part of its length
		var f := t * 15.0
		var i := mini(int(f), 14)
		var q := _v(s[i]).lerp(_v(s[i + 1]), f - i)
		var z := lerpf(lo, hi, t)
		return [Vector3(q.x, q.y, z) if int(p.axis) == 2 else Vector3(q.x, z, q.y), q.z]
	if int(p.axis) == 1:
		var c: Array = place.call(0.5)
		return [{box = c[0], half = Vector3(c[1] * p.wide[0] * 0.92, (hi - lo) * 0.47, c[1] * p.wide[1] * 0.94)}]
	var out := []
	for k in 3:
		var a: Array = place.call([0.16, 0.42, 0.70][k])
		var b: Array = place.call([0.42, 0.70, 0.94][k])
		var r := minf(a[1], b[1]) * 0.93
		a[0].z = clampf(a[0].z, lo + r * 0.9, hi - r * 0.9)
		b[0].z = clampf(b[0].z, lo + r * 0.9, hi - r * 0.9)
		if absf(b[0].z - a[0].z) > 0.004:
			out.append({bar = a[0], to = b[0], r = r})
		elif out.is_empty() or k == 2:
			out.append({ball = a[0], r = r})
	return out


## a long one by its shank, the others from above
static func _grips(p: Dictionary) -> Array:
	var s: Array = p.spine
	var end: float = p.ends[1]
	if end - float(p.ends[0]) > 0.35 and int(p.axis) == 2:
		return [{bar = Vector3(s[14][0], s[14][1], end - 0.035), to = Vector3(s[11][0], s[11][1], end - 0.135), r = maxf(s[13][2], 0.02), back = Vector3(0, 1, 0), diag = 10.0}]
	if int(p.axis) == 1:                                       # a side of ribs by its backbone
		return [{bar = Vector3(s[14][0], end - 0.030, -0.075), to = Vector3(s[14][0], end - 0.030, 0.075), r = 0.028}]
	var mid := Vector3(s[8][0], s[8][1], lerpf(p.ends[0], end, 0.5))
	return [{ball = mid, r = clampf(s[8][2] * minf(p.wide[0], p.wide[1]), 0.03, 0.075)}]
