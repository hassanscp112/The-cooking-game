extends "res://dolma/thing.gd"
## A bag of lentils, a jug of tahini, a flask of oil from the shop: one sees what is in it, as full as on the shelf. It can't be taken out here, only poured
## into its sack or jar at the cart, see stock/stock.gd. What lies in it belongs to its own shape and its own picture (tools/art/market_full.py), so it looks the same
## in the hand, in a basket (Gather.model) and on the trader's cart.

const PICTURE := "res://market/art/full.png"
const SPOKES := 20
## the height of what is in it and how far it reaches there, in metres of the model, and how much higher it stands in the middle
## Coal_Basket: lumps of its own
const LEVEL := {Coal_Basket = [], Rice_Sack = [0.222, 0.118, 0.020], Small_Jug = [0.0715, 0.0325, 0.0], Oil_Cruet = [0.108, 0.0205, 0.0]}

static var _made := {}
static var _where := {}

var _bare: Mesh                          # as it was made, with nothing in it


## has this vessel something one could see from above?
static func suits(c: Dictionary, id: String) -> bool:
	return LEVEL.has(c.get("model", "")) and places().has(id)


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
