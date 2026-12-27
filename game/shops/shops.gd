class_name Shops
extends Node3D
## The insides of the village's three shops. `Shops.make("grocery")` gives everything of one shop from the inner wall face inwards, under one node
## called Inside_grocery, in the frame of the house: zero on the floor in the middle, +z out of the front door, +x right for somebody in the street.
## What it holds comes from tools/shops (shape and light in <name>.glb, places in <name>.json). Places others need are Marker3D, see README.md.

const NAMES := ["grocery", "butcher", "gear"]
const DIR := "res://shops/%s.%s"
const STATIONS := "res://stations/stations"
## The stations hang from the beams as they are in the game: [model file, paint, [[mesh, place, degrees round x, y, z] ...]], all from the middle of
## their lower edge. `ties`: where the ropes are tied, none for those that stand on a swinging board
const HANG := {
	tea = {of = [["res://tea/art/tea.glb", "res://tea/art/tea.png", [["Trough", Vector3(-0.17, 0, 0), Vector3.ZERO], ["Coals", Vector3(-0.17, 0, 0), Vector3.ZERO], ["Kettle", Vector3(-0.17, 0.066, 0), Vector3(0, 20, 0)],
		["Tray", Vector3(0.22, 0, 0.02), Vector3.ZERO], ["Quri", Vector3(0.20, 0.014, -0.05), Vector3(0, -35, 0)], ["Quri_Lid", Vector3(0.20, 0.014, -0.05), Vector3(0, -35, 0)],
		["Tea_Tin", Vector3(0.15, 0.014, 0.10), Vector3.ZERO], ["Sugar_Bowl", Vector3(0.28, 0.014, 0.09), Vector3.ZERO]]]]},
	pan = {of = [["res://pan/pan.glb", "res://pan/pan.png", [["Fire_Bowl", Vector3(-0.10, 0, 0), Vector3.ZERO], ["Pan", Vector3(-0.10, 0.062, 0), Vector3(0, 62, 0)], ["Turner", Vector3(0.24, 0.004, -0.13), Vector3(0, 74, 0)],
		["Butter_Pot", Vector3(0.30, 0, 0.13), Vector3.ZERO]]]]},
	manqal = {of = [["res://kebab/manqal.glb", "res://kebab/manqal.png", [["Manqal", Vector3(0.11, 0.727, 0), Vector3.ZERO], ["Manqal_Under", Vector3(0.11, 0.727, 0), Vector3.ZERO]]]],
		ties = [Vector3(-0.80, 0.80, 0.20), Vector3(-0.80, 0.80, -0.20), Vector3(0.80, 0.80, 0.20), Vector3(0.80, 0.80, -0.20)]},
	mortar = {of = [[STATIONS + ".glb", STATIONS + ".png", [["Stump", Vector3(0, 0.07, 0), Vector3.ZERO]]], ["res://mortar/art/mortar.glb", "res://mortar/art/mortar.png", [["Mortar", Vector3(-0.12, 0.92, 0.02), Vector3.ZERO], ["Pestle", Vector3(-0.12, 0.99, 0.0), Vector3(-62, 40, 0)],
		["Mixing_Bowl", Vector3(0.24, 0.92, 0.06), Vector3.ZERO]]]], ties = [Vector3(-0.50, 0.80, 0.28), Vector3(-0.42, 0.80, -0.30), Vector3(0.48, 0.80, 0.26), Vector3(0.44, 0.80, -0.28)]},
	flour_table = {of = [[STATIONS + ".glb", STATIONS + ".png", [["Trough", Vector3(-0.13, 0.07, 0), Vector3.ZERO]]]],
		ties = [Vector3(-0.80, 0.70, 0.24), Vector3(-0.80, 0.70, -0.24), Vector3(0.56, 0.70, 0.24), Vector3(0.56, 0.70, -0.24)]},
}
const BOATS := 3                                             # parcels that travel along the butcher's brook
const RUNS := 0.085                                          # how fast, metres in a second

static var _kept := {}
var kind := ""
var about := {}                                              # the json: marks, solid, heaps, lamps
var paint: ShaderMaterial                                    # `lamps`, `embers`, `open`, `plain`
var marks := {}                                              # name -> Marker3D
var plank: Node3D                                            # the turning part of the balance


static func make(what: String, plain := false) -> Shops:
	var s := Shops.new()
	s.kind = what
	s.name = "Inside_" + what
	s._build(plain)
	return s


static func _model(what: String, part: String) -> Mesh:
	var k := what + "/" + part
	if not _kept.has(k):
		var n: Node = (load(DIR % [what, "glb"]) as PackedScene).instantiate()
		for c in n.find_children("*", "MeshInstance3D", true, false):
			_kept[what + "/" + c.name] = c.mesh
		n.free()
	return _kept[k]


func _build(plain: bool) -> void:
	about = JSON.parse_string(FileAccess.get_file_as_string(DIR % [kind, "json"]))
	paint = ShaderMaterial.new()
	paint.shader = preload("res://shops/room.gdshader")
	paint.set_shader_parameter("tiles", preload("res://shops/tiles.png"))
	paint.set_shader_parameter("plain", 1.0 if plain else 0.0)
	_skin(self, _model(kind, kind), "Room")
	for k: String in about.marks:
		var m := Marker3D.new()
		m.name = k
		m.position = _v(about.marks[k][0])
		m.rotation.y = deg_to_rad(about.marks[k][1])
		marks[k] = m
	plank = marks.plank
	if kind == "butcher":
		_brook(plain)
	if kind == "gear":
		_hang(plain)
		for id: String in HANG:
			_skin(self, _model("parts", "Mini_" + id), "Mini_" + id)
			get_child(-1).transform = marks["mini_" + id].transform
			get_child(-1).hide()
	for k: String in marks:
		if k in ["tray", "bowl"]:
			marks[k].transform = plank.transform.affine_inverse() * marks[k].transform
			plank.add_child(marks[k])
		else:
			add_child(marks[k])
	_skin(plank, _model("parts", "Plank"), "Skin")
	for l: Dictionary in about.lamps:
		var o := OmniLight3D.new()
		o.light_color = Color("ff9f52") if l.kind == "lamp" else Color("ff5a1c")
		o.light_energy = 1.9 * l.power
		o.omni_range = 4.5
		o.omni_attenuation = 1.3
		o.position = _v(l.at)
		o.light_cull_mask = 1
		add_child(o)
	_stop()


func _skin(to: Node3D, mesh: Mesh, called: String) -> void:
	var m := MeshInstance3D.new()
	m.name = called
	m.mesh = mesh
	m.material_override = paint
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = 2
	to.add_child(m)


## The topmost piece of every heap is not in the picture of the room: it is a real one, put there by whoever sells it. This shows it, for pictures
func show_tops() -> void:
	for k: String in about.tops:
		var a: Array = about.tops[k]
		var m := MeshInstance3D.new()
		m.name = "Top_" + k
		m.mesh = Foods.skin(k)
		m.material_override = Foods.look(k)
		m.transform = Transform3D(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8]), Vector3(a[9], a[10], a[11]))
		add_child(m)
	for id: String in ["bowls", "bowls_2"]:
		for i in (3 if id == "bowls" else 4) if marks.has("ware_" + id) else 0:
			var m := Paint.part("res://assets/cart/kit.glb", "Soup_Bowl")
			m.material_override = Paint.mat("res://assets/cart/kit.png")
			m.position = marks["ware_" + id].position + Vector3(0.004 * (i % 2), 0.026 * i, 0.003 * i)
			m.rotation.y = i * 1.3
			add_child(m)


var _water: ShaderMaterial
var _boats: Array[MeshInstance3D] = []


func _brook(plain: bool) -> void:
	_water = ShaderMaterial.new()
	_water.shader = preload("res://shops/water.gdshader")
	_water.set_shader_parameter("grit", load("res://assets/scans/moss.png"))
	_water.set_shader_parameter("plain", 1.0 if plain else 0.0)
	var all := PackedVector3Array()
	for l: Dictionary in about.lamps:
		all.append(_v(l.at))
	_water.set_shader_parameter("lanterns", all)
	_skin(self, _model(kind, "Water"), "Water")
	get_node("Water").material_override = _water
	for i in BOATS:
		_skin(self, _model("parts", "Boat_%d" % (i % 2)), "Boat%d" % i)
		_boats.append(get_child(-1))
	_float(0.0)


## everybody sees them at the same place, because they go by the clock of the game's day and nothing has to be sent
func _float(t: float) -> void:
	var from: Vector3 = _v(about.marks.boats[0])
	var half: float = about.inside[0] * 0.5 + 0.25
	for i in _boats.size():
		var x := fposmod(t * RUNS + i * half * 2.0 / BOATS + i * i * 0.23, half * 2.0) - half
		_boats[i].position = from + Vector3(x, 0.006 + 0.004 * sin(t * 1.7 + i * 2.0), 0.035 * sin(x * 2.3 + i * 1.9))
		_boats[i].rotation = Vector3(0.05 * sin(t * 1.3 + i), 0.16 * cos(x * 2.3 + i * 1.9), 0.04 * sin(t * 1.9 + i * 3.0))


func _process(_dt: float) -> void:
	if _boats and is_visible_in_tree():
		_float(Time.get_ticks_msec() * 0.001)


var hung := {}                                               # id -> the node of the station that hangs there
var _ropes := MultiMesh.new()
var _tied := {}                                              # id -> which ropes are its own


func _hang(plain: bool) -> void:
	var rope := CylinderMesh.new()
	rope.top_radius = 0.013
	rope.bottom_radius = 0.013
	rope.height = 1.0
	rope.radial_segments = 5
	rope.rings = 0
	_ropes.transform_format = MultiMesh.TRANSFORM_3D
	_ropes.mesh = rope
	var all: Array[Transform3D] = []
	for id: String in HANG:
		var h: Dictionary = HANG[id]
		var n := Node3D.new()
		n.name = "Hung_" + id
		n.transform = marks["rope_" + id].transform
		for f: Array in h.of:
			var m := MeshInstance3D.new()
			m.mesh = _joined(id + f[0], f)
			m.material_override = Paint.mat(f[1]) if not plain else Paint.mat("res://shops/grey.png")
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(m)
		add_child(n)
		hung[id] = n
		_tied[id] = []
		for t: Vector3 in h.get("ties", []):
			var a: Vector3 = n.transform * t
			var b: Vector3 = _v(about.marks["beam_" + id][0])
			b.x += (a.x - b.x) * 0.72
			b.z += (a.z - b.z) * 0.35
			var y := (b - a).normalized()
			var x := y.cross(Vector3.FORWARD).normalized()
			_tied[id].append(all.size())
			all.append(Transform3D(Basis(x, y * a.distance_to(b), x.cross(y)), (a + b) * 0.5))
	_ropes.instance_count = all.size()
	for i in all.size():
		_ropes.set_instance_transform(i, all[i])
	var o := MultiMeshInstance3D.new()
	o.name = "Ropes"
	o.multimesh = _ropes
	o.material_override = Paint.mat("res://assets/scans/rope.png")
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)


## A station has been bought: it is gone from its ropes, and on the table with the carved camp a small one stands where it goes. Call it on every
## device, also for those the cooks have already when they come in
func sold(id: String) -> void:
	if not hung.has(id):
		return
	hung[id].hide()
	get_node("Mini_" + id).show()
	for i: int in _tied[id]:
		_ropes.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO))


## several meshes of one file in one piece, so they are one thing to draw
static func _joined(called: String, f: Array) -> Mesh:
	if not _kept.has(called):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p: Array in f[2]:
			var m := Paint.part(f[0], p[0])
			st.append_from(m.mesh, 0, Transform3D(Basis.from_euler(p[2] * PI / 180.0), p[1]))
			m.free()
		var with := ImporterMesh.new()                         # simpler ones for further away, as every model from a file has
		with.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
		with.generate_lods(60.0, 25.0, [])
		_kept[called] = with.get_mesh()
	return _kept[called]


func _stop() -> void:
	var b := StaticBody3D.new()
	b.name = "Solid"
	for s: Array in about.solid:
		var c := CollisionShape3D.new()
		if s[0] == "box":
			c.shape = BoxShape3D.new()
			c.shape.size = _v(s[2]) * 2.0
			c.rotation.y = s[3]
		else:
			c.shape = CylinderShape3D.new()
			c.shape.radius = s[2]
			c.shape.height = s[3] * 2.0
		c.position = _v(s[1])
		b.add_child(c)
	add_child(b)


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func forget() -> void:
	_kept.clear()
