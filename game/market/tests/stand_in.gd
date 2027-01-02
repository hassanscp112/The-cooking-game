class_name StandInShop
extends Node3D
## Boards and a counter with all the empty nodes a real shop has, to try the buying before and without the village. Everything a shop sells lies on the boards to
## the left and to the right of whoever stands at the counter. For tests and films only.

const DEEP := 0.45               # half of the counter
const HIGH := 0.92
const ROWS := ["tomato", "garlic", "oil", "honey", "lentils", "parsley", "lemon"]      # of these every piece lies there, as in a real shop. Of the others only the top one

var about := {}                  # as in the json of a real shop


## a shop at this place, whoever buys looks along `yaw`
static func build(k: Kitchen, shop: String, at: Vector3, yaw: float) -> StandInShop:
	var r := StandInShop.new()
	r.name = "Shop_" + shop
	r.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	k.add_child(r)
	r._board(Vector3(0, HIGH / 2, -0.90), Vector3(0.85, HIGH / 2, DEEP))
	var n := func(what: String, p: Vector3, b := Basis(), under: Node3D = r) -> Node3D:
		var m := Marker3D.new()
		m.name = what
		m.transform = Transform3D(b, p)
		under.add_child(m)
		return m
	n.call("keeper", Vector3(0, 0, -1.80), Basis(Vector3.UP, PI))
	n.call("door", Vector3(0, 0, 1.8))
	n.call("slate", Vector3(-0.45, HIGH + 0.055, -0.85), Basis(Vector3.RIGHT, -0.35))
	var plank: Node3D = n.call("plank", Vector3(0.1, HIGH + 0.075, -0.92), Basis(Vector3.UP, -PI / 2))
	var wood := MeshInstance3D.new()
	wood.mesh = BoxMesh.new()
	wood.mesh.size = Vector3(1.0, 0.025, 0.22)
	wood.material_override = Paint.mat("res://assets/scans/wood.png")
	plank.add_child(wood)
	var pan := MeshInstance3D.new()
	pan.mesh = BoxMesh.new()
	pan.mesh.size = Vector3(0.5, 0.012, 0.5)
	pan.position = Vector3(0.28, 0.017, 0)
	pan.material_override = Paint.mat("res://assets/scans/wood.png")
	plank.add_child(pan)
	var cup := Paint.part(Cards.KIT, "Soup_Bowl")
	cup.material_override = Paint.mat(Cards.KIT_PAINT)
	cup.position = Vector3(-0.36, 0.013, 0)
	plank.add_child(cup)
	n.call("tray", Vector3(0.28, 0.024, 0), Basis(), plank)
	n.call("bowl", Vector3(-0.36, 0.013, 0), Basis(), plank)
	var ids := Worth.for_sale(shop)
	r.about.stock = {}
	for i in ids.size():
		var side := -1.0 if i % 2 else 1.0
		var z := -0.9 + 0.42 * (i / 2 % 5)
		var y := 0.80 + 0.45 * (i / 2 / 5)
		var x := side * (1.45 + 0.3 * (i / 2 / 5))
		if i < 10:
			r._board(Vector3(x, y - 0.02, z), Vector3(0.17, 0.02, 0.21))
		else:
			r._board(Vector3(x, y - 0.02, z), Vector3(0.13, 0.02, 0.21))
		var tag: bool = Worth.WARES[ids[i]].has("gift")
		if ids[i] in ROWS:
			r.about.stock[ids[i]] = rows(ids[i], Vector3(x, y, z), Basis(Vector3.UP, -side * PI / 2))
		else:
			n.call(("tag_" if tag else "ware_") + ids[i], Vector3(x, y + (0.06 if tag else 0.0), z), Basis(Vector3.UP, -side * PI / 2))
		if tag and not ids[i].begins_with("bowls"):
			n.call("rope_" + ids[i], Vector3(x, 2.3, z))
		n.call("price_" + ids[i], Vector3(x - side * 0.15, y - 0.05, z), Basis(Vector3.UP, -side * PI / 2))
	if shop == "grocery":                                    # honey stands in a second place too, behind whoever is at the counter, and a painted row beside it
		r._board(Vector3(1.1, 1.18, 2.4), Vector3(0.6, 0.02, 0.15))
		r.about.stock["honey_2"] = rows("honey", Vector3(0.9, 1.20, 2.4), Basis())
		n.call("price_honey_2", Vector3(0.9, 1.14, 2.24), Basis(Vector3.UP, PI))
		n.call("also_honey_1", Vector3(1.4, 1.25, 2.4))
	if shop == "butcher":
		r._board(Vector3(-1.45, 0.78, 0.45), Vector3(0.20, 0.02, 0.32))
		n.call("ware_cut", Vector3(-1.45, 0.80, 0.45), Basis(Vector3.UP, PI / 2))
		n.call("price_cut", Vector3(-1.26, 0.75, 0.45), Basis(Vector3.UP, PI / 2))
		r._board(Vector3(-1.45, 0.78, 1.15), Vector3(0.20, 0.02, 0.20))      # and an empty box, for what comes from far away
		n.call("free_1", Vector3(-1.45, 0.80, 1.15), Basis(Vector3.UP, PI / 2))
	return r


## four lots of it in three rows, and what doesn't fit lies on top: twelve numbers for each, as tools/shops writes them
static func rows(id: String, mid: Vector3, b: Basis) -> Array:
	var box: AABB = Gather.model("ware_" + id).mesh.get_aabb()
	var out := []
	var wide := maxi(1, int(0.40 / (box.size.x + 0.004)))
	var deep := maxi(1, int(0.32 / (box.size.z + 0.004)))
	for i in Worth.pieces(id) * 4:
		var p := Vector3((i % wide - (wide - 1) * 0.5) * (box.size.x + 0.004), (i / (wide * deep)) * box.size.y * 0.9 - box.position.y, (i / wide % deep - (deep - 1) * 0.5) * (box.size.z + 0.004))
		p.x -= box.get_center().x
		p.z -= box.get_center().z
		var o := mid + b * p
		out.append([b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, o.x, o.y, o.z])
	return out


func _board(mid: Vector3, half: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.position = mid
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = half * 2.0
	b.add_child(c)
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = half * 2.0
	m.material_override = Paint.mat("res://assets/scans/wood.png")
	b.add_child(m)
	add_child(b)


## what a keeper is told, one after the other
class Listens:
	extends RefCounted
	var heard: Array[String] = []

	func came_in(_c: Cook) -> void: heard.append("came_in")
	func weighs() -> void: heard.append("weighs")
	func coin() -> void: heard.append("coin")
	func paid() -> void: heard.append("paid")
	func short() -> void: heard.append("short")
	func back() -> void: heard.append("back")
	func lets_down(id: String) -> void: heard.append("lets_down " + id)
	func shut() -> void: heard.append("shut")
	func open() -> void: heard.append("open")
