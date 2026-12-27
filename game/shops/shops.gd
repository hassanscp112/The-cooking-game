class_name Shops
extends Node3D
## The insides of the village's three shops. `Shops.make("grocery")` gives everything of one shop from the inner wall face inwards, under one node
## called Inside_grocery, in the frame of the house: zero on the floor in the middle, +z out of the front door, +x right for somebody in the street.
## What it holds comes from tools/shops (shape and light in <name>.glb, places in <name>.json). Places others need are Marker3D, see README.md.

const NAMES := ["grocery", "butcher", "gear"]
const DIR := "res://shops/%s.%s"
const HANG := {tea = ["res://tea/art/tea.glb", ""]}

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
		o.light_energy = 0.55 * l.power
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
