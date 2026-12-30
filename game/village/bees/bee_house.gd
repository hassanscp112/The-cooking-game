class_name BeeHouse
extends Node3D
## What is alive at the beekeeper's round house: its room, the door that gives way when somebody walks against it, honey that drips from the wild combs
## into the pot, candles that swing when one brushes past, and the bees. `BeeHouse.make(leaf)` stands in the frame of the house: zero on the floor in the
## middle, +z out of the door. The room is made by tools/shops/make_bees.py, the garden round it by tools/art/village/house_bees.py.
## Nobody has to do anything for any of this, and nothing is sent: every device looks where people stand (Night.people) and does the same.

const DIR := "res://village/bees/"
const NEAR := 2.0                                            # metres from the threshold: then the door begins to give way
const WIDE := 1.78                                           # radians: so far it opens, into the room
const SEEN := 30.0                                           # metres: so near the room is there to see
const DRIPS := 5.3                                           # seconds from drop to drop, more or less
const FALLS := 0.62                                          # seconds a drop needs down to the pot: honey takes its time to let go, not to fall

var about := {}
var paint := ShaderMaterial.new()
var wax := ShaderMaterial.new()
var door := Node3D.new()
var wheel := Node3D.new()
var bees: Bees
var _inside := Node3D.new()                                  # all that is only seen from nearby
var _far := Node3D.new()                                     # and what stands in the windows when it is not there
var _drop := MeshInstance3D.new()
var _ring := MeshInstance3D.new()
var _open := 0.0
var _speed := 0.0
var _swing := Vector2.ZERO
var _swings := Vector2.ZERO
var _was := {}                                               # where the people near the candles were a moment ago
var _t := 0.0
var _dripped := -1


static func make(leaf: Mesh = null, wears: Material = null) -> BeeHouse:
	var b := BeeHouse.new()
	b.name = "BeeHouse"
	b._build(leaf, wears)
	return b


## daylight, haze and hour for everything of it. Called once
func lit(night: Night) -> void:
	night.lit(paint)
	night.lit(wax)
	if bees:
		night.lit(bees.paint)


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func at(mark: String) -> Vector3:
	return _v(about.marks[mark][0])


func _build(leaf: Mesh, wears: Material) -> void:
	about = JSON.parse_string(FileAccess.get_file_as_string(DIR + "room.json"))
	_inside.name = "Inside"
	add_child(_inside)
	paint.shader = preload("res://shops/room.gdshader")
	paint.set_shader_parameter("tiles", load("res://shops/tiles.png"))
	wax.shader = paint.shader
	wax.set_shader_parameter("tiles", load(DIR + "comb.png"))
	var model: Node = (load(DIR + "room.glb") as PackedScene).instantiate()
	var parts := {}
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		parts[String(m.name)] = m.mesh
	model.free()
	_skin(_inside, parts.Room, paint, "Room")
	_skin(_inside, parts.Combs, wax, "Combs")
	wheel.name = "Wheel"
	wheel.position = at("wheel")
	_inside.add_child(wheel)
	_skin(wheel, parts.Wheel, paint, "Skin")
	door.name = "Door"
	door.position = at("hinge")
	add_child(door)
	if leaf:
		_skin(door, leaf, wears, "Leaf")
	_honey()
	_fires()
	for l: Dictionary in about.lamps:
		var o := OmniLight3D.new()                           # only for hands, hoods and what one carries: the room has its own light (see shops.gd)
		o.light_color = Color("ffd9ac") if l.kind == "lamp" else Color("ffad6b")
		o.light_energy = 0.52 * l.power
		o.omni_range = 4.0
		o.omni_attenuation = 1.3
		o.position = _v(l.at)
		o.light_cull_mask = 1
		_inside.add_child(o)
	_stop()


func _skin(to: Node3D, mesh: Mesh, wears: Material, called: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = called
	m.mesh = mesh
	m.material_override = wears
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = 2
	to.add_child(m)
	return m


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


# ------------------------------------------------------------ fire and honey

func _fires() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = q
	var all: Array[Transform3D] = []
	for k: String in about.marks:
		if k.begins_with("flame_"):
			all.append(Transform3D(Basis.from_scale(Vector3(0.034, 0.066, 0.034)), at(k)))
	var e := at("embers")
	for t: Array in [[0.02, 0.0, 0.46, 0.34], [-0.13, 0.09, 0.34, 0.26], [0.14, -0.08, 0.36, 0.28]]:
		all.append(Transform3D(Basis.from_scale(Vector3(t[2], t[3], t[2])), e + Vector3(t[0], -0.02, t[1])))
	m.instance_count = all.size()
	for i in all.size():
		m.set_instance_transform(i, all[i])
	var f := ShaderMaterial.new()
	f.shader = preload("res://look/flame.gdshader")
	f.set_shader_parameter("grit", load("res://assets/scans/stone.png"))
	var o := MultiMeshInstance3D.new()
	o.name = "Flames"
	o.multimesh = m
	o.material_override = f
	o.layers = 2
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_inside.add_child(o)


## a little thing of honey in the tiles of the combs: page 3 is honey, its light is the orange one
static func _of_honey(m: PrimitiveMesh, light: float) -> ArrayMesh:
	var a := m.get_mesh_arrays()
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var c := PackedColorArray()
	var w := PackedVector2Array()
	c.resize(n)
	w.resize(n)
	c.fill(Color(0.06, 0.0, 0.0, 0.0))
	w.fill(Vector2(3.0 * (1.0 + 64.0 + 4096.0), light))
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV2] = w
	a[Mesh.ARRAY_TANGENT] = null
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


func _honey() -> void:
	var s := SphereMesh.new()
	s.radius = 0.016
	s.height = 0.052
	s.radial_segments = 6
	s.rings = 4
	_drop = _skin(_inside, _of_honey(s, 0.34), wax, "Drop")
	var t := TorusMesh.new()
	t.inner_radius = 0.86
	t.outer_radius = 1.0
	t.rings = 14
	t.ring_segments = 4
	_ring = _skin(_inside, _of_honey(t, 0.36), wax, "Ring")
	_ring.hide()


func _drip() -> void:
	var n := int(_t / DRIPS)
	var k := _t - n * DRIPS
	var from := at("drip")
	var to := at("pot")
	var hang := DRIPS - FALLS - 0.9 - 0.8 * fposmod(n * 0.618, 1.0)      # so long it gathers, and gets longer
	if k < hang:
		var g := clampf(k / hang, 0.0, 1.0)
		_drop.visible = g > 0.15
		_drop.position = from - Vector3.UP * 0.02 * g
		_drop.scale = Vector3(0.4 + 0.6 * g, 0.4 + 0.8 * g * g, 0.4 + 0.6 * g)
	elif k < hang + FALLS:
		var g := (k - hang) / FALLS
		_drop.visible = true
		_drop.position = from.lerp(to, g * g)
		_drop.scale = Vector3(0.8, 1.35, 0.8)
	else:
		_drop.visible = false
		if _dripped != n:
			_dripped = n
			Sfx.play("drip", to_global(to), 0.30)
	var r := k - hang - FALLS
	_ring.visible = r > 0.0 and r < 0.8
	if _ring.visible:
		var w := 0.03 + 0.20 * sqrt(r / 0.8)
		_ring.position = to
		_ring.scale = Vector3(w, 0.10 * (1.0 - r / 0.8) * 0.4 + 0.001, w)


# ------------------------------------------------------------ people

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var way := eye.global_position.distance_to(global_position)
	var there := way < SEEN + (2.0 if _inside.visible else 0.0)
	_inside.visible = there
	_far.visible = not there
	if bees:
		bees.visible = way < bees.SEEN
	if not there and absf(_open) < 0.001:
		return
	_t = Time.get_ticks_msec() * 0.001
	_doors(dt)
	if there:
		_drip()
		_sway(dt)
		paint.set_shader_parameter("embers", 0.86 + 0.10 * sin(_t * 7.1) * sin(_t * 3.3) + 0.06 * sin(_t * 17.0))
		if way < 7.0:
			Sfx.hold("bees_hearth", "fire", to_global(at("embers")), 0.22, 1.0)


func _doors(dt: float) -> void:
	var mid := at("door")
	var want := 0.0
	for p: Vector4 in Night.people:
		var q := to_local(Vector3(p.x, p.y, p.z))
		if absf(q.y) < 1.5 and Vector2(q.x - mid.x, q.z - mid.z).length() < NEAR + (0.35 if _open > 0.1 else 0.0):
			want = WIDE
	var was := _open
	_speed += ((want - _open) * (30.0 if want > 0.0 else 11.0) - _speed * (8.5 if want > 0.0 else 5.2)) * dt
	_open += _speed * dt
	if _open < 0.0:                                          # it falls into its frame, and once more
		if _speed < -0.5:
			Sfx.play("wood", to_global(mid + Vector3.UP), 0.34)
		_open = 0.0
		_speed *= -0.18
	if want > 0.0 and was < 0.02 and _open >= 0.02:
		Sfx.play("creak", to_global(mid + Vector3.UP * 1.4), 0.42)
	door.rotation.y = -_open
	paint.set_shader_parameter("open", 0.62 + 0.38 * clampf(_open / 1.2, 0.0, 1.0))      # the windows always let some day in


## who brushes past the candles sets them swinging
func _sway(dt: float) -> void:
	var c := wheel.position
	for i in Night.people.size():
		var p := Night.people[i]
		var q := to_local(Vector3(p.x, p.y, p.z))
		var d := Vector2(q.x - c.x, q.z - c.z).length()
		if d < 1.1 and _was.has(i):
			var v: Vector3 = (q - _was[i]) / maxf(dt, 0.001)
			if v.length() < 12.0:
				_swings += Vector2(v.x, v.z) * dt * 0.9 * (1.1 - d)
		_was[i] = q
	_swings += (-_swing * 14.0 - _swings * 0.55) * dt
	_swing = (_swing + _swings * dt).limit_length(0.30)
	wheel.rotation = Vector3(-_swing.y + 0.012 * sin(_t * 0.9), 0.05 * sin(_t * 0.31), _swing.x + 0.010 * sin(_t * 1.13))


## for pictures: open N, people X Z ...
func stand_in(w: PackedStringArray) -> void:
	if w.size() > 1 and w[0] == "open":
		_open = float(w[1])
		door.rotation.y = -_open
		paint.set_shader_parameter("open", 0.62 + 0.38 * clampf(_open / 1.2, 0.0, 1.0))
	set_process(false)
	_inside.show()
