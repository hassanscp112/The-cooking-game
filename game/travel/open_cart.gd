class_name OpenCart
extends Node3D
## A plain stand-in for the first cart, until the real one from the wagon train thread is there. Its pieces have the names we agreed on:
## the zero is on the ground in the middle between the wheels, +x goes to the horse; Wheel_*: zero on the axle; Shafts: zero at the hinge;
## Seat_1 to Seat_4, Reins, Pull, Wedge: empty places.

const LONG := 3.2
const AXLES := 0.95              # the wheels stand so far before and behind the middle
const TYRE := 0.42
const HALF := 0.62               # its body is half so wide, the wheels stand outside
const FLOOR := 0.74
const BENCH := 1.04
const SPOTS := {Seat_1 = [Vector3(1.12, BENCH, -0.31), -90.0], Seat_2 = [Vector3(1.12, BENCH, 0.31), -90.0],
	Seat_3 = [Vector3(-1.36, FLOOR, -0.30), 90.0], Seat_4 = [Vector3(-1.36, FLOOR, 0.30), 90.0],
	Reins = [Vector3(1.40, 1.05, -0.31), 0.0], Pull = [Vector3(1.62, 0.62, 0), 0.0], Wedge = [Vector3(-AXLES - TYRE * 0.94, 0.0, 0.74), 0.0]}

var wheels: Array[Node3D] = []
var shafts := Node3D.new()
var solid := AnimatableBody3D.new()
var _night: Night
var _paints := {}


func _init(night: Night) -> void:
	_night = night
	name = "OpenCart"
	solid.sync_to_physics = false
	solid.collision_layer = 1
	solid.collision_mask = 0
	add_child(solid)
	box(self, Vector3(2.74, 0.07, HALF * 2), Vector3(-0.13, FLOOR - 0.035, 0), 0.95, true)
	for z: float in [-1, 1]:                                  # low sides of two boards each
		box(self, Vector3(2.30, 0.13, 0.035), Vector3(-0.10, FLOOR + 0.075, z * (HALF - 0.02)), 0.80, true)
		box(self, Vector3(2.30, 0.12, 0.035), Vector3(-0.10, FLOOR + 0.215, z * (HALF - 0.02)), 0.95, true)
		box(self, Vector3(2.9, 0.10, 0.08), Vector3(-0.05, FLOOR - 0.12, z * 0.36), 0.60)
		for x: float in [-1.22, 0.96]:
			box(self, Vector3(0.06, 0.36, 0.05), Vector3(x, FLOOR + 0.13, z * (HALF + 0.015)), 0.62)
		for x: float in [-AXLES, AXLES]:
			var w := Node3D.new()
			w.name = "Wheel_%d" % wheels.size()
			w.position = Vector3(x, TYRE, z * 0.74)
			add_child(w)
			wheels.append(w)
			_disc(w, TYRE, 0.07, 0.52)
			_disc(w, TYRE - 0.045, 0.084, 0.85)
			_disc(w, 0.09, 0.15, 0.50)
			for h: float in [0.13, -0.13]:                       # two boards, side by side: one sees it turn
				box(w, Vector3(0.56, 0.05, 0.10), Vector3(0, h, 0), 0.62)
	for x: float in [-AXLES, AXLES]:
		box(self, Vector3(0.09, 0.09, 1.44), Vector3(x, TYRE, 0), 0.50)
	box(self, Vector3(0.36, 0.05, 1.30), Vector3(1.10, BENCH - 0.025, 0), 0.95, true)      # the bench, and the board for the feet
	box(self, Vector3(0.05, 0.28, 1.20), Vector3(1.00, FLOOR + 0.13, 0), 0.70)
	box(self, Vector3(0.40, 0.04, 1.10), Vector3(1.46, BENCH - 0.58, 0), 0.85)
	shafts.name = "Shafts"
	shafts.position = Vector3(1.60, 0.60, 0)
	add_child(shafts)
	for z: float in [-0.43, 0.43]:
		box(shafts, Vector3(2.0, 0.06, 0.06), Vector3(0.92, 0.0, z), 0.70).rotation.z = 0.17
	box(shafts, Vector3(0.08, 0.08, 1.0), Vector3(0, -0.12, 0), 0.60)
	for s: String in SPOTS:
		var m := Marker3D.new()
		m.name = s
		m.position = SPOTS[s][0]
		m.rotation_degrees.y = SPOTS[s][1]
		add_child(m)


## where it is told that it leans: on one side its springs give, 0 to 1
func sag(_much: float) -> void:
	pass


func spot(what: String) -> Transform3D:
	return global_transform * (get_node(what) as Node3D).transform


func paint(bright: float) -> ShaderMaterial:
	if not _paints.has(bright):
		var m := ShaderMaterial.new()
		m.shader = preload("res://look/scan.gdshader")
		for t in ["tile_a", "tile_b", "tile_c"]:
			m.set_shader_parameter(t, preload("res://assets/scans/wood.png"))
		m.set_shader_parameter("tint", Color(bright, bright * 0.80, bright * 0.62))
		if _night:
			_night.lit(m)
		_paints[bright] = m
	return _paints[bright]


func box(to: Node3D, size: Vector3, at: Vector3, bright: float, hard := false) -> MeshInstance3D:
	var c := BoxMesh.new()
	c.size = size
	if hard:
		var s := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = size
		s.shape = b
		s.position = at
		solid.add_child(s)
	return put(to, c, at, bright)


func put(to: Node3D, mesh: Mesh, at: Vector3, bright: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = paint(bright)
	m.position = at
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(m)
	return m


func _disc(to: Node3D, r: float, thick: float, bright: float) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = thick
	c.radial_segments = 14
	c.rings = 1
	put(to, c, Vector3.ZERO, bright).rotation.x = PI / 2
