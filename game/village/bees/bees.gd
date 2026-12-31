extends Node3D
## What is alive at the beekeeper's round house: its room, honey that drips from the wild combs into the pot, candles that swing when one brushes past,
## and the bees in the garden. Village hangs it into the house: zero on the floor in the middle, +z out of the door. The room is made by
## tools/shops/make_bees.py, the garden round it by tools/art/village/house_bees.py; the door is the village's (doors.gd).
## Nobody has to do anything for any of this, and nothing is sent: every device looks where people stand (Night.people) and does the same.

const DIR := "res://village/bees/"
const DRIPS := 5.3                                           # seconds from drop to drop, more or less
const FALLS := 0.62                                          # seconds a drop needs down to the pot: honey takes its time to let go, not to fall

var about := {}                                              # the house's entry in village.json
var room := {}                                               # room.json: places and lamps
var paint := ShaderMaterial.new()
var wax := ShaderMaterial.new()
var wheel := Node3D.new()
var swarm: BeeSwarm
var _inside := Node3D.new()                                  # all that is only seen from nearby
var _drop: MeshInstance3D
var _ring: MeshInstance3D
var _open := 0.0
var _swing := Vector2.ZERO
var _swings := Vector2.ZERO
var _was := {}                                               # where the people near the candles were a moment ago
var _t := 0.0
var _dripped := -1


func _init() -> void:
	name = "BeeHouse"
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF      # what moves here is set anew for every picture: else the ring of a drop comes flying from the floor, a metre wide
	_build()


## daylight, haze and hour for everything of it. Called once
func lit(night: Night) -> void:
	night.lit(paint)
	night.lit(wax)
	night.lit(swarm.paint)
	swarm.paint.set_shader_parameter("house", global_position)


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func at(mark: String) -> Vector3:
	return _v(room.marks[mark][0])


func _build() -> void:
	room = JSON.parse_string(FileAccess.get_file_as_string(DIR + "room.json"))
	_inside.name = "Inside"
	add_child(_inside)
	paint.shader = preload("res://shops/room.gdshader")
	paint.set_shader_parameter("tiles", load("res://shops/tiles.png"))
	wax.shader = paint.shader
	wax.set_shader_parameter("tiles", load(DIR + "comb.png"))
	var model: Node = (load(DIR + "room.glb") as PackedScene).instantiate()
	_skin(_inside, Village.shape(model, "Room"), paint, "Room")
	_skin(_inside, Village.shape(model, "Combs"), wax, "Combs")
	LooseStraw.of(_inside, Village.shape(model, "Loose"), paint)
	wheel.name = "Wheel"
	wheel.position = at("wheel")
	_inside.add_child(wheel)
	_skin(wheel, Village.shape(model, "Wheel"), paint, "Skin")
	model.free()
	_honey()
	_fires()
	for l: Dictionary in room.lamps:
		var o := OmniLight3D.new()                           # only for hands, hoods and what one carries: the room has its own light (see shops.gd)
		o.light_color = Color("ffd9ac") if l.kind == "lamp" else Color("ffad6b")
		o.light_energy = 0.52 * l.power
		o.omni_range = 4.0
		o.omni_attenuation = 1.3
		o.position = _v(l.at)
		o.light_cull_mask = 1
		_inside.add_child(o)
	_stop()
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "garden.json"))
	swarm = BeeSwarm.make(g.homes.map(_v), g.blooms.map(_v))
	add_child(swarm)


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
	for s: Array in room.solid:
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
	var candles: Array[Transform3D] = []
	for k: String in room.marks:
		if k.begins_with("flame_"):
			candles.append(Transform3D(Basis.from_scale(Vector3(0.026, 0.062, 0.026)), at(k)))
	_cards("Candles", candles, preload("res://look/candle.gdshader"))
	var e := at("embers")
	var fire: Array[Transform3D] = []
	for t: Array in [[0.02, 0.0, 0.46, 0.34], [-0.13, 0.09, 0.34, 0.26], [0.14, -0.08, 0.36, 0.28]]:
		fire.append(Transform3D(Basis.from_scale(Vector3(t[2], t[3], t[2])), e + Vector3(t[0], -0.02, t[1])))
	_cards("Flames", fire, preload("res://look/flame.gdshader")).set_shader_parameter("grit", load("res://assets/scans/stone.png"))


## cards that turn to the eye, one draw for all
func _cards(called: String, all: Array[Transform3D], shader: Shader) -> ShaderMaterial:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = q
	m.instance_count = all.size()
	for i in all.size():
		m.set_instance_transform(i, all[i])
	var f := ShaderMaterial.new()
	f.shader = shader
	var o := MultiMeshInstance3D.new()
	o.name = called
	o.multimesh = m
	o.material_override = f
	o.layers = 2
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_inside.add_child(o)
	return f


## a little thing of honey in the tiles of the combs: page 3 is honey, its light is the orange one
static func _of_honey(m: PrimitiveMesh, light: float) -> ArrayMesh:
	var a := m.get_mesh_arrays()
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var c := PackedColorArray()
	var w := PackedVector2Array()
	c.resize(n)
	w.resize(n)
	c.fill(Color(0.17, 0.05, 0.0, 0.0))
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
	var there := Village.sees_home(about, eye.global_position, _inside.visible)
	_inside.visible = there
	swarm.visible = way < BeeSwarm.SEEN
	_plug(not there)
	if not there:
		return
	_t = Time.get_ticks_msec() * 0.001
	var near := 0.0                                          # somebody is in the door, so it stands open (doors.gd) and lets more of the day in
	for p: Vector4 in Night.people:
		if Vector2(to_local(Vector3(p.x, p.y, p.z)).x, to_local(Vector3(p.x, p.y, p.z)).z - 4.0).length() < 1.9:
			near = 1.0
	_open = move_toward(_open, near, dt * 1.6)
	paint.set_shader_parameter("open", lerpf(0.66, 1.0, _open))
	wax.set_shader_parameter("open", lerpf(0.66, 1.0, _open))
	_drip()
	_sway(dt)
	paint.set_shader_parameter("embers", 0.90 + 0.07 * sin(_t * 7.1) * sin(_t * 3.3) + 0.04 * sin(_t * 17.0))
	if way < 7.0:
		Sfx.hold("bees_hearth", "fire", to_global(at("embers")), 0.22, 1.0)


## what the village shows in the door while the room is not drawn
func _plug(on: bool) -> void:
	var v := get_parent() as Village
	if v and v._plugs.has("bees") and v._plugs.bees.visible != on:
		v._plugs.bees.visible = on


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


## for pictures: everything is there, whoever looks
func stand_in() -> void:
	set_process(false)
	_inside.show()
	swarm.show()
	_plug(false)
	_t = 3.0
	_drip()
