extends "res://dolma/thing.gd"
## A bag of lentils, a jug of tahini, a flask of oil from the shop: one sees what is in it, as full as on the shelf. It can't be taken out here, only poured
## into its sack or jar at the cart, see stock/stock.gd. What lies in it belongs to its own shape and its own picture (tools/art/market_full.py), so it looks the same
## in the hand, in a basket (Gather.model) and on the trader's cart.

const PICTURE := "res://market/art/full.png"
const SPOKES := 20
## the height of what is in it and how far it reaches there, in metres of the model, and how much higher it stands in the middle
## Coal_Basket: lumps of its own. Flat_Basket: whole buns
const LEVEL := {Coal_Basket = [], Flat_Basket = [], Bowl = [0.044, 0.0605, 0.0], Sauce_Pot = [0.074, 0.0775, 0.0], Cup = [0.050, 0.0340, 0.0], Crock = [0.086, 0.1195, 0.0], Rub_Bowl = [0.036, 0.0455, 0.010], Rice_Sack = [0.222, 0.118, 0.020], Small_Jug = [0.0715, 0.0325, 0.0], Oil_Cruet = [0.108, 0.0205, 0.0]}

## What lies in a flat basket: what of it (see _one), where, how it leans, how large. In metres of the real thing, the basket is drawn smaller round it
const HEAPS := {
	bun_bottom = [["bun", Vector3(-0.056, 0.018, -0.037), Quaternion(0.07, 0.3, -0.10, 0.95), 0.94], ["bun", Vector3(0.059, 0.018, -0.033), Quaternion(0.06, -0.6, 0.09, 0.79), 0.94],
		["bun", Vector3(0.0015, 0.019, 0.064), Quaternion(-0.09, 0.8, 0.0, 0.59), 0.94], ["bun", Vector3(0.0015, 0.046, 0.0), Quaternion(0.05, 0.1, 0.05, 0.99), 0.94]],
	dolma_basket = [["leaf", Vector3(-0.070, 0.044, -0.052), Quaternion(-0.20, 0.38, 0.16, 0.89), 0.80], ["leaf", Vector3(-0.058, 0.050, -0.060), Quaternion(-0.24, 0.10, 0.10, 0.96), 0.78], ["leaf", Vector3(-0.078, 0.052, -0.030), Quaternion(-0.05, 0.62, 0.26, 0.74), 0.76],
		["bulb", Vector3(0.050, 0.040, -0.048), Quaternion(0.1, 0.2, 0.55, 0.8), 1.0], ["bulb", Vector3(0.000, 0.040, -0.062), Quaternion(0.3, 0.5, 0.45, 0.6), 0.95], ["tomato", Vector3(0.062, 0.041, 0.006), Quaternion(0.0, 0.1, 0.62, 0.78), 1.0],
		["tomato", Vector3(0.050, 0.040, 0.054), Quaternion(0.1, 0.6, 0.50, 0.6), 0.96], ["pepper", Vector3(-0.018, 0.038, 0.062), Quaternion(0.0, 0.55, 0.25, 0.79), 1.0], ["zucchini", Vector3(-0.056, 0.036, 0.016), Quaternion(0.0, 0.66, 0.05, 0.75), 0.95],
		["zucchini", Vector3(-0.022, 0.034, 0.000), Quaternion(0.0, 0.50, 0.0, 0.86), 1.0], ["aubergine", Vector3(0.004, 0.078, -0.004), Quaternion(0.0, 0.20, 0.06, 0.97), 1.0], ["rib", Vector3(0.020, 0.066, -0.038), Quaternion(0.1, -0.25, 0.0, 0.96), 1.0]],
	pizza_basket = [["melting_cheese", Vector3(-0.044, 0.022, 0.028), Quaternion.IDENTITY, 1.0], ["mozzarella", Vector3(0.040, 0.020, 0.044), Quaternion(0, 0.5, 0, 0.86), 0.98], ["black_olives", Vector3(0.062, 0.020, -0.022), Quaternion(0, 0.2, 0, 0.98), 0.80],
		["corn", Vector3(0.006, 0.020, -0.058), Quaternion(0, 0.7, 0, 0.7), 0.82], ["green_olives", Vector3(-0.058, 0.020, -0.046), Quaternion(0, 0.9, 0, 0.43), 0.78], ["basil", Vector3(0.006, 0.030, -0.006), Quaternion(0, 0.1, 0, 0.99), 0.80]],
	flatbread = [["bread", Vector3(-0.0040, 0.0220, 0.0200), Quaternion(0.2977, 0.4627, 0.1684, 0.8179), 1.0], ["bread", Vector3(0.0000, 0.0256, 0.0351), Quaternion(0.3660, 0.3224, 0.1368, 0.8622), 1.0], ["bread", Vector3(0.0040, 0.0285, 0.0531), Quaternion(0.4280, 0.1945, 0.0949, 0.8775), 1.0]],
}

static var _made := {}
static var _where := {}

var _bare: Mesh                          # as it was made, with nothing in it


## has this vessel something one could see from above?
static func suits(c: Dictionary, id: String) -> bool:
	return HEAPS.has(id) or LEVEL.has(c.get("model", "")) and places().has(id)


static func places() -> Dictionary:
	if _where.is_empty():
		_where = (load("res://market/art/full.json") as JSON).data
	return _where


func _dress() -> void:
	super()
	_bare = skin.mesh
	skin.mesh = _shape(true)
	skin.material_override = Paint.mat(PICTURE, 0.0, card.get("tint", Color.WHITE))


## it was poured out, see Stock._do_opens
func runs_empty() -> void:
	await get_tree().create_timer(Stock.POURS * 0.6).timeout
	skin.mesh = _shape(false)


func _shape(full: bool) -> ArrayMesh:
	var k := "%s %s" % [card.sells, full]
	if _made.has(k):
		return _made[k]
	var a: Array = _bare.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var t: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var moved: Array = places().get(card.model, [0.0, 0.0, 1.0, 1.0])      # where its old picture lies in the new one
	if card.model == "Rub_Bowl":                             # turned wood: its own picture is made of large pictures of wood, see grill.gd
		for i in uv.size():
			uv[i] = Vector2(0.5 + atan2(v[i].x, v[i].z) / TAU, clampf(Vector2(v[i].x, v[i].z).length() * 7.0 + v[i].y * 6.0, 0.0, 1.0))
	for i in uv.size():
		uv[i] = Vector2(moved[0], moved[1]) + uv[i] * Vector2(moved[2], moved[3])
	if full and card.model == "Coal_Basket":
		var at: Array = places()[card.sells]
		var h: Array = (load("res://kebab/plain.gd")._heap(17) as ArrayMesh).surface_get_arrays(0)
		var first := v.size()
		for i in (h[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			v.append(h[Mesh.ARRAY_VERTEX][i])
			n.append(h[Mesh.ARRAY_NORMAL][i])
			uv.append(Vector2(at[0], at[1]) + (h[Mesh.ARRAY_TEX_UV][i] * 0.8 + Vector2(0.18, 0.18)).clamp(Vector2.ZERO, Vector2.ONE) * Vector2(at[2], at[3]))
			t.append(first + i)
	elif full and card.model == "Flat_Basket":
		for h: Array in HEAPS[card.sells]:
			var one := _one(h[0])
			var first := v.size()
			var on := Transform3D(Basis((h[2] as Quaternion).normalized()) * Basis.from_scale(Vector3.ONE * float(h[3])), h[1]).scaled(Vector3.ONE / float(card.get("scale", 1.0)))
			v.append_array(on * (one[0] as PackedVector3Array))
			for q: Vector3 in one[1]:
				n.append((on.basis * q).normalized())
			uv.append_array(one[2])
			for i: int in one[3]:
				t.append(first + i)
	elif full:
		var l: Array = LEVEL[card.model]
		var at: Array = places()[card.sells]
		var first := v.size()
		var rounds := 4 if l[2] > 0.0 else 1
		for r in rounds + 1:
			for s in SPOKES if r else 1:
				var d := Vector2.from_angle(TAU * s / SPOKES) * r / rounds
				var q := 1.0 - d.length_squared()
				var bumps := 0.16 * sin(d.x * 7.0 + 1.0) * cos(d.y * 6.0) if rounds > 1 else 0.0
				v.append(Vector3(d.x * l[1], l[0] + l[2] * (q + bumps), d.y * l[1]))
				n.append(Vector3(d.x * l[2] * 2.0 / l[1], 1.0, d.y * l[2] * 2.0 / l[1]).normalized())
				uv.append(Vector2(at[0], at[1]) + (d * 0.5 + Vector2(0.5, 0.5)) * Vector2(at[2], at[3]))
		for s in SPOKES:
			var s2 := (s + 1) % SPOKES
			t.append_array([first, first + 1 + s, first + 1 + s2])
			for r in range(1, rounds):
				var p := first + 1 + (r - 1) * SPOKES
				t.append_array([p + s, p + SPOKES + s, p + s2, p + s2, p + SPOKES + s, p + SPOKES + s2])
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = v
	b[Mesh.ARRAY_NORMAL] = n
	b[Mesh.ARRAY_TEX_UV] = uv
	b[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	_made[k] = m
	return m


# ---------------------------------------------------------------- one of what lies in a flat basket

const VEG := ["zucchini", "aubergine", "pepper", "tomato", "rib", "bulb"]
const AROUND := 12
static var _ones := {}


## [points, normals, where in the picture, triangles] of a vegetable, a vine leaf, a bun, a folded bread, or a small heap of anything that is strewn
static func _one(what: String) -> Array:
	if not _ones.has(what):
		if what in VEG:
			_ones[what] = _turned(what)
		elif what == "leaf":
			_ones[what] = _leaf()
		elif what == "bread":
			_ones[what] = _folded()
		else:
			var at: Array = places()["bun_bottom" if what == "bun" else "strewn" if what == "melting_cheese" else "toppings"]
			var k: Dictionary = Strewn.KINDS.get(what, {})
			var m: ArrayMesh = Foods.skin("bun_top") if what == "bun" else Shreds.heap(0.050, 0.022, 14, 5) if k.part == "" else Shreds.heap(0.046, 0.017, ceili(int(k.heap) * (0.75 if what == "mozzarella" else 0.42)), 5, Strewn.shape(what), Strewn.shade(what))
			var a := m.surface_get_arrays(0)
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var wide := Vector2(at[2], at[3]) * (Vector2(2.0, 1.0) if k and k.part else Vector2.ONE)      # only the left half of that picture is in here
			for i in uv.size():
				uv[i] = Vector2(at[0], at[1]) + uv[i] * wide
			_ones[what] = [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], uv, a[Mesh.ARRAY_INDEX]]
	return _ones[what]


## the same alone, on its way from the basket to where it belongs, see Toss. Gives the name under which Gather.model() has it
static func alone(what: String) -> String:
	var kind := "alone_" + what
	if not Gather._models.has(kind):
		var o := _one(what)
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = o[0]
		b[Mesh.ARRAY_NORMAL] = o[1]
		b[Mesh.ARRAY_TEX_UV] = o[2]
		b[Mesh.ARRAY_INDEX] = o[3]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		Gather._models[kind] = {mesh = m, mat = Paint.mat(PICTURE)}
	return kind


## one piece of what is strewn, the same way
static func bit(what: String) -> String:
	var kind := "bit_" + what
	if not Gather._models.has(kind):
		Gather._models[kind] = {mesh = Strewn.shape(what), mat = Strewn.paint(what)}
	return kind


## a vegetable of the dolma table, with the same measures (VegView), but by itself: its long way is x
static func _turned(what: String) -> Array:
	var shape: Array = VegView.SHAPES[what]
	var ways: Array = VegView.WAYS[what]
	var at: Array = places()["veg_" + what]
	var stalk: Array = places().stalk
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var t := PackedInt32Array()
	for g: Array in [[0, 8], [14, 19], [20, 22]]:
		for row: int in range(g[0], g[1] + 1):
			for s in AROUND + 1:
				var a := TAU * s / AROUND
				var r: float = shape[row][1] * (1.0 + (ways[0][1] * cos(a * ways[0][0]) if g[0] < 20 else 0.0))
				var p := Vector3(shape[row][0], cos(a) * r * float(ways[0][2]), sin(a) * r / float(ways[0][2]))
				p.z += float(ways[1][3]) * 0.9 * (p.x * p.x - 0.0008)
				v.append(p)
				var far: float = float(row - g[0]) / (g[1] - g[0])
				if g[0] == 0:
					uv.append(Vector2(at[0] + at[2] * 0.667 * s / AROUND, at[1] + at[3] * (0.985 - 0.97 * far)))
				elif g[0] == 14:
					var d := Vector2(cos(a), sin(a)) * minf(float(shape[row][1]) / maxf(float(shape[14][1]), 0.001), 1.0) * 0.45 + Vector2(0.5, 0.5)
					uv.append(Vector2(at[0] + at[2] * (0.667 + 0.333 * d.x), at[1] + at[3] * d.y))
				else:
					uv.append(Vector2(stalk[0] + stalk[2] * s / AROUND, stalk[1] + stalk[3] * (0.9 - 0.8 * far)))
				if row < g[1] and s < AROUND:
					var i := v.size() - 1
					t.append_array([i, i + 1, i + AROUND + 1, i + 1, i + AROUND + 2, i + AROUND + 1])
	return [v, _smooth(v, t), uv, t]


## lies flat, its stalk at +z, a little wavy. From both sides
static func _leaf() -> Array:
	var at: Array = places().leaf
	var edge: Array = places().leaf_edge
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var t := PackedInt32Array()
	for under in 2:
		var first := v.size()
		for r in 3:
			for i in edge.size() if r else 1:
				var q := Vector2(0.5, 0.586).lerp(Vector2(edge[i][0], edge[i][1]), r * 0.5)
				v.append(Vector3((q.x - 0.5) * 0.156, 0.004 * sin(i * 0.9) * r - 0.0006 * under - 0.006 * (r - 1) * int(r == 2), (q.y - 0.5) * 0.165))
				uv.append(Vector2(at[0], at[1]) + q * Vector2(at[2], at[3]))
		for i in edge.size():
			var j := (i + 1) % edge.size()
			for f: Array in [[0, 1 + i, 1 + j], [1 + i, 1 + edge.size() + i, 1 + j], [1 + j, 1 + edge.size() + i, 1 + edge.size() + j]]:
				t.append_array([first + f[0], first + f[1], first + f[2]] if under == 0 else [first + f[0], first + f[2], first + f[1]])
	return [v, _smooth(v, t), uv, t]


## a flat bread folded twice: a quarter of it, four thick, round at its edge. Its corner is at zero, it reaches to +x and -z
static func _folded() -> Array:
	const TURNS := 16
	const DEEP := [[0.0, 0.0], [0.42, 0.0105], [0.90, 0.0120], [1.0, 0.0075], [1.0, -0.0035], [0.92, -0.0090], [0.42, -0.0100], [0.0, 0.0]]
	var at: Array = places().bread
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var t := PackedInt32Array()
	for i in TURNS + 1:
		var a := PI * 0.5 * i / TURNS
		for r in DEEP.size():
			var side: float = 1.0 if i in [0, TURNS] else 0.0      # the folds are round too
			var q := Vector2(cos(a) * 0.113, sin(a) * 0.155) * float(DEEP[r][0]) * (1.0 + 0.02 * sin(i * 2.1))
			v.append(Vector3(q.x, float(DEEP[r][1]) * (1.0 - 0.72 * side) + 0.0022 * sin(q.x * 90.0 + r) * cos(q.y * 70.0), -q.y))
			uv.append(Vector2(at[0], at[1]) + Vector2(0.02 + q.x * 5.6, 0.02 + q.y * 5.6 + (0.06 if r > 3 else 0.0)).clamp(Vector2.ZERO, Vector2.ONE) * Vector2(at[2], at[3]))
			if i < TURNS and r < DEEP.size() - 1:
				var k := v.size() - 1
				t.append_array([k, k + 1, k + DEEP.size(), k + 1, k + DEEP.size() + 1, k + DEEP.size()])
	for i: int in [0, TURNS]:                                # its two folds
		var first := i * DEEP.size()
		for r in range(1, DEEP.size() - 2):
			t.append_array([first, first + r + 1, first + r] if i == 0 else [first, first + r, first + r + 1])
	return [v, _smooth(v, t), uv, t]


## normals of a round thing: where two points are the same place they get the same
static func _smooth(v: PackedVector3Array, t: PackedInt32Array) -> PackedVector3Array:
	var sum := {}
	for i in range(0, t.size(), 3):
		var f := (v[t[i + 2]] - v[t[i]]).cross(v[t[i + 1]] - v[t[i]])
		for j in 3:
			var k := (v[t[i + j]] * 20000.0).round()
			sum[k] = sum.get(k, Vector3.ZERO) + f
	var out := PackedVector3Array()
	for q in v:
		var s: Vector3 = sum.get((q * 20000.0).round(), Vector3.UP)
		out.append(s.normalized() if s.length_squared() > 0.0 else Vector3.UP)
	return out
