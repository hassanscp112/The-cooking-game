extends RefCounted
## Whole animals: raw on their cart, roasted on the spit, taken apart before or after. See core/plugs.gd and animals/README.md.
## Everything here is worked out from one file for each animal, made by tools/art/animals.py. Another animal: one more line in SPECIES.

var title := "Animals"
var node := "res://animals/animals.gd"
## it was a sheep alone once, so that is what saved games call it
var gift := {id = "sheep", station = "animal_cart", price = 320, look = "Spit", parts = ["Spit", "Animals"], makes = ["roast"], stands = Vector3(-7.30, 0.5, 3.45), say = "All of them at once. The cart was easier than the dog."}

## the animal, what its meat is called in the kitchen, and what it tastes like there (cooking/larder.gd; a part that is something else says so).
## `holds`: which part carries which others; when it comes off, they do too. `dark`, `light`: what its dark and light places turn into when it is done.
## `shade`: the light on it away from the lanterns. The usual warm shade would make pale fat orange or pink
const RED := {dark = Color(0.27, 0.125, 0.06), light = Color(0.66, 0.47, 0.29), out = Color(0.62, 0.38, 0.26), shade = Vector3(0.33, 0.29, 0.225)}
const BIRD := {dark = Color(0.44, 0.23, 0.09), light = Color(0.86, 0.68, 0.42), out = Color(0.86, 0.74, 0.46), shade = Vector3(0.36, 0.28, 0.18)}
const FISH := {dark = Color(0.40, 0.24, 0.11), light = Color(0.88, 0.76, 0.56), out = Color(0.86, 0.76, 0.58), shade = Vector3(0.34, 0.29, 0.21)}
const FOUR_LEGS := {ribs = ["shoulder"], ribs_b = ["shoulder_b"], saddle = ["leg", "leg_b", "tail"]}
const SPECIES := {
	sheep = {meat = "lamb", tastes = {all = "lamb", ribs = "lamb_ribs", tail = "tail_fat"}, holds = FOUR_LEGS, look = RED},
	goat = {meat = "goat", tastes = {all = "lamb", ribs = "lamb_ribs"}, holds = FOUR_LEGS, look = RED},
	calf = {meat = "veal", tastes = {all = "beef"}, holds = FOUR_LEGS, look = RED},
	hen = {meat = "chicken", tastes = {all = "chicken"}, holds = {}, look = BIRD},
	duck = {meat = "duck", tastes = {all = "chicken"}, holds = {}, look = BIRD},
	turkey = {meat = "turkey", tastes = {all = "turkey"}, holds = {}, look = BIRD},
	# the giant from the pond, when its kettle is off (fishing/giant.gd): it never lies on the cart. Held under its body with both arms, laid down on its side
	mangar = {meat = "mangar", tastes = {all = "carp"}, holds = {middle = ["front"], loin = ["tail"]}, look = FISH, fish = true},
}
const DIR := "res://animals/"
## What the butcher of the village has for one day, see CUTS in evening/worth.gd: the same parts under a name of their own, so that one still knows it
## in the soup (cooking/larder.gd). A bird is all of it in one piece: `grows` puts its parts together, and a knife goes through it anywhere
const CUTS := {cut_hen = "hen", cut_lamb_ribs = "lamb_ribs", cut_duck = "duck", cut_veal_shoulder = "veal_shoulder", cut_lamb_leg = "lamb_leg", cut_goat_shoulder = "goat_shoulder", cut_goat_leg = "goat_leg"}

var cards := {}
var foods := {}
var shapes := {}
var same := {}                                               # for the larder: this is only another word for that


func _init() -> void:
	for s: String in SPECIES:
		_read(s, SPECIES[s])
	for k: String in CUTS:
		_cut(k)


func _read(s: String, about: Dictionary) -> void:
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + s + ".json"))
	var plan := []
	var all := 0.0
	var paint: String = DIR + s + ".png"
	var look: Dictionary = about.look
	var names: Array = file.parts.map(func(p: Dictionary) -> String: return p.name)
	for p: Dictionary in file.parts:
		var k: String = about.meat + "_" + p.name
		var grams: float = p.volume * 1050.0
		all += grams
		cards[k] = {model = p.model, file = DIR + s + ".glb", paint = paint, own = DIR + "limb.gd", mass = snappedf(grams, 0.01), sound = "soft", food = true, goes_in = true, any_way = true,
			solid = _solid(p, about.has("fish")), grips = _grips(p, about.look == BIRD)}
		if p.name in ["breast", "saddle"]:
			cards[k].felt = _felt(p)
		if p.name.begins_with("shoulder"):                       # its shank slants. Level in the fist, or the meat hangs down from it and no wrist likes that
			var on: Vector3 = cards[k].grips[0].to - cards[k].grips[0].bar
			cards[k].carry = Vector3(12.0 - rad_to_deg(atan2(on.y, -on.z)), 0, 0)
		foods[k] = {axis = int(p.axis), hard = 0.004, skins = 0, snap = 1.0, glide = 0.10, saw = true, opens = 0.16, falls = 0.45, out = look.out, juice = 0.55, density = 1050.0, spray = 0.0,
			sound = "meat", browns = 1.0, dark = look.dark, light = look.light, paint = paint, net = p, shade = look.shade,
			sheet = Vector4(p.sheet[0], p.sheet[1], p.sheet[2], p.sheet[3])}
		same[k] = about.tastes.get(p.name.trim_suffix("_b"), about.tastes.all)
		if p.has("joint"):
			foods[k].joint = {at = _v(p.joint), out = _v(p.out)}
			if about.has("fish"):                                   # there is a joint in every hand of its back
				foods[k].joint.near = 0.09
		if int(p.axis) == 1:                                     # it is laid down on its hollow side
			cards[k].lay = Vector3(0, 0, 90.0 if p.out[0] > 0.0 else -90.0)
			# a side of ribs hangs along the whole backbone: wherever one chops it, it comes off there
			foods[k].joint.near = 0.16
		elif names.has("saddle") and p.name != "tail" and not about.has("fish"):      # on its flat side: on the end it was cut off at it falls over
			cards[k].lay = Vector3(0, 0, -90.0 if p.name in ["leg", "shoulder"] else 60.0 if p.name == "neck" else 90.0)
		if p.has("bone"):
			foods[k].bone = [_v(p.bone[0]), _v(p.bone[1])]
		var spine := []
		for q: Array in p.spine:
			spine.append(_v(q))
		shapes[k] = {from = p.ends[0], to = p.ends[1], volume = p.volume, spine = spine, wide = Vector2(p.wide[0], p.wide[1])}
		var b: Array = p.basis
		plan.append({kind = k, name = p.name, at = Transform3D(Basis(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]), Vector3(b[6], b[7], b[8])).orthonormalized(), _v(p.at)),
			holds = about.holds.get(p.name, []).map(func(n: String) -> int: return names.find(n))})
	var lo := _v(file.lo)
	var hi := _v(file.hi)
	var four := names.has("saddle")
	cards[s] = {model = s.capitalize() + "_Cords", file = DIR + s + ".glb", paint = "res://assets/scans/rope.png", own = DIR + "animal.gd", mass = snappedf(all, 0.1), sound = "soft", plan = plan, meat = about.meat,
		solid = [{box = (lo + hi) * 0.5, half = (hi - lo) * 0.5 * Vector3(0.74, 0.93, 0.90)}],
		low = -lo.y, wide = maxf(-lo.y, hi.y) + 0.045, long = maxf(-lo.z, hi.z), coat = paint}      # so far down and so far to its sides it reaches from the bar, and so far along it
	if about.has("fish"):
		cards[s].two = true
		cards[s].mass = 20.0                                     # the hands would lag too far behind with all of it
		cards[s].whole = s.capitalize() + "_whole"
		cards[s].coat = DIR + s + "_whole.png"
		cards[s].flat = hi.x                                     # half as thick as that it is when it lies on its side
		cards[s].lay = Vector3(0, 0, 90)                         # and so it is laid on the ground
		cards[s].spot = Vector3(0.0, -0.46, -0.66)
		cards[s].grips = [{bar = Vector3(0, 0, 0.30), to = Vector3(0, 0, 0.18), r = 0.075, back = Vector3(0, 0.3, 1), diag = 70.0}, {bar = Vector3(0, 0, -0.26), to = Vector3(0, 0, -0.38), r = 0.105, back = Vector3(0, 0.3, 1), diag = 70.0}]
	elif four:
		cards[s].two = true
		cards[s].grips = _by_the_legs(file.parts, plan)
		cards[s].spot = Vector3(0.0, -0.45 - lo.y * -0.3, -0.74)
	else:                                                        # a bird by its two shanks, they are tied together
		var end: Vector3 = plan[1].at * Vector3(0, 0, 0)
		var s15: Array = file.parts[1].spine[14]
		end = plan[1].at * Vector3(s15[0], s15[1], file.parts[1].ends[1])
		cards[s].grips = [{bar = Vector3(0, end.y, hi.z - 0.002), to = Vector3(0, end.y, hi.z - 0.046), r = 0.018, back = Vector3(0, 1, 0), diag = 10.0}]


func _cut(k: String) -> void:
	var of: String = CUTS[k]
	if not SPECIES.has(of):
		cards[k] = cards[of].duplicate()
		if not cards[k].has("lay"):                              # a leg lies on its flat side, on the butcher's board and on yours
			cards[k].lay = Vector3(0, 0, 90)
		foods[k] = foods[of].duplicate()
		shapes[k] = shapes[of]
		same[k] = same[of]
		return
	var bird: Dictionary = cards[of]
	var body: String = SPECIES[of].meat + "_breast"
	cards[k] = cards[body].duplicate()
	cards[k].erase("own")
	cards[k].erase("felt")
	cards[k].merge({mass = bird.mass, solid = bird.solid, grips = bird.grips, trug = true}, true)
	foods[k] = foods[body].duplicate()
	foods[k].in_width = foods[body].sheet.z                        # its skin is on the whole picture, its inside is that of the breast
	for w: String in ["net", "sheet", "bone", "joint"]:
		foods[k].erase(w)
	foods[k].grows = DIR + "whole_%s.gd" % of
	shapes[k] = _around(bird.plan)
	same[k] = same[body]


## how thick a whole bird is from its neck to its tied feet, with its legs and wings on: by that a cut face knows how far in it is meat
func _around(plan: Array) -> Dictionary:
	var all := []                                                # [place, half as wide, half as high] of all its slices
	var lo := INF
	var hi := -INF
	for p: Dictionary in plan:
		var s: Dictionary = shapes[p.kind]
		for n in 16:
			var q: Vector3 = p.at * Vector3(s.spine[n].x, s.spine[n].y, lerpf(s.from, s.to, n / 15.0))
			all.append([q, s.spine[n].z * s.wide.x, s.spine[n].z * s.wide.y])
			lo = minf(lo, q.z)
			hi = maxf(hi, q.z)
	var spine := []
	var wider := 0.0
	for n in 16:
		var z := lerpf(lo, hi, n / 15.0)
		var from := Vector2(INF, INF)
		var to := -from
		for a: Array in all:
			if absf(a[0].z - z) < (hi - lo) / 20.0:
				var c := Vector2(a[0].x, a[0].y)
				var r := Vector2(a[1], a[2])
				from = from.min(c - r)
				to = to.max(c + r)
		var half := (to - from) * 0.5
		spine.append(Vector3(0.0, (from.y + to.y) * 0.5, sqrt(half.x * half.y)))
		wider += sqrt(half.x / half.y) / 16.0
	return {from = lo, to = hi, volume = shapes[plan[0].kind].volume, spine = spine, wide = Vector2(wider, 1.0 / wider)}


## a whole one is carried by its legs, one hand in front and one behind: where a shank is thin enough for a fist
static func _by_the_legs(parts: Array, plan: Array) -> Array:
	var out := []
	for i in parts.size():
		if parts[i].name.trim_suffix("_b") in ["shoulder", "leg"]:
			var s: Array = parts[i].spine
			var step: float = (parts[i].ends[1] - parts[i].ends[0]) / 15.0
			var spots := []
			var near := 11 if parts[i].name.begins_with("shoulder") else 7      # the hind legs are folded forward: further up, or both hands meet under the belly
			for n: int in [near, near + 2]:
				spots.append(plan[i].at * Vector3(s[n][0], s[n][1], parts[i].ends[0] + step * n))
			out.append({bar = spots[1], to = spots[0], r = s[near + 1][2]})
	return out


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## a few simple bodies for the eye and for the table: bars along its middle, a slab for what is flat
static func _solid(p: Dictionary, fish := false) -> Array:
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
	if fish:                                                     # short and thick: bars would leave gaps where one part meets the next
		for k in 3:
			var c: Array = place.call((k + 0.5) / 3.0)
			out.append({box = c[0], half = Vector3(c[1] * p.wide[0] * 0.90, c[1] * p.wide[1] * 0.90, (hi - lo) / 6.0)})
		return out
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


## the same for the fingers that lie on it, closer to its skin: the bodies above are slimmer than a breast is, and a finger went in up to its first joint
static func _felt(p: Dictionary) -> Array:
	var s: Array = p.spine
	var lo: float = p.ends[0]
	var hi: float = p.ends[1]
	var out := []
	for k in 5:
		var a: int = [1, 4, 7, 9, 11][k]
		var b: int = [4, 7, 9, 11, 14][k]
		var r: float = (s[a][2] + s[b][2]) * 0.5
		out.append({bar = Vector3(s[a][0], s[a][1], clampf(lerpf(lo, hi, a / 15.0), lo + r * 0.9, hi - r * 0.9)), to = Vector3(s[b][0], s[b][1], clampf(lerpf(lo, hi, b / 15.0), lo + r * 0.9, hi - r * 0.9) + 0.001), r = r})
	return out


## a long one by its shank, a drumstick and a wing by their thin end, the others from above
static func _grips(p: Dictionary, bird := false) -> Array:
	var s: Array = p.spine
	var end: float = p.ends[1]
	var long := end - float(p.ends[0])
	if p.name.begins_with("shoulder"):                         # folded, it is short: exactly where it is thin
		var step := long / 15.0
		return [{bar = Vector3(s[14][0], s[14][1], end - step), to = Vector3(s[11][0], s[11][1], end - step * 4.0), r = maxf(s[12][2], 0.02), back = Vector3(0, 1, 0), diag = 10.0}]
	if long > 0.33 and int(p.axis) == 2 and not bird:          # the breast of a big bird is as long as a leg of lamb, but no shank
		return [{bar = Vector3(s[14][0], s[14][1], end - 0.035), to = Vector3(s[11][0], s[11][1], end - 0.135), r = maxf(s[13][2], 0.02), back = Vector3(0, 1, 0), diag = 10.0}]
	if bird and p.name.trim_suffix("_b") == "leg":
		var big := maxf(1.0, long / 0.20)
		return [{bar = Vector3(s[15][0], s[15][1], end - 0.002), to = Vector3(s[12][0], s[12][1], end - 0.045 * big), r = 0.013 * big, back = Vector3(0, 1, 0), diag = 10.0}]
	if int(p.axis) == 1:                                       # a side of ribs by its backbone
		return [{bar = Vector3(s[14][0], end - 0.030, -0.075), to = Vector3(s[14][0], end - 0.030, 0.075), r = 0.028}]
	var at := 8
	var trunk: bool = p.name in ["breast", "saddle"]
	if bird:                                                   # where it is thickest: from there it falls away under the palm, whichever way the hand comes
		for n in range(3, 11):
			at = n if s[n][2] > s[at][2] else at
	var mid := Vector3(s[at][0], s[at][1], lerpf(p.ends[0], end, at / 15.0))
	var ball := {ball = mid, r = clampf(s[at][2] * (maxf(1.0, p.wide[1]) if bird or trunk else minf(p.wide[0], p.wide[1])), 0.013, 0.112 if not trunk else 0.160)}
	if trunk:
		ball.long = Vector3.BACK
	return [ball]
