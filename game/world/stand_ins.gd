class_name StandIns
extends Node3D
## Only in the grey version: plain grey figures and a plain tripod, for size and room. The real ones come from their own threads.
## Two cooks at the cart (the player is a third), one at the pot, a traveler on every seat and one coming down the road.

const COOKS := [[1.25, -1.30, 0.0], [-1.25, -1.35, 0.0], [-1.30, 3.30, 0.9]]      # x, z, turn; three, so the player is the fourth
const OUT := [[-20.7, -2.9, -1.7], [-17.7, 1.0, -1.6], [23.0, -4.7, 1.0], [-9.2, -17.0, 0.6], [16.6, 27.4, 0.6]]      # one fishing from the jetty, one from the bank, one at the fallen trees, one in the hollow, one at the east gate
var _grey := ShaderMaterial.new()


static func add(place: Node3D, night: Night) -> void:
	var s := StandIns.new()
	s._grey.shader = preload("res://look/scan.gdshader")
	var i := Image.create(4, 4, false, Image.FORMAT_RGB8)
	i.fill(Color(0.27, 0.27, 0.27))
	for t in 3:
		s._grey.set_shader_parameter("tile_" + "abc"[t], ImageTexture.create_from_image(i))
	night.lit(s._grey)
	place.add_child(s)
	for c: Array in COOKS:
		s._body(Vector3(c[0], Clearing.high(Vector2(c[0], c[1])), c[1]), c[2], 0.0)
	for c: Dictionary in Clearing.camp().seats:
		s._body(Vector3(c.at[0], 0.0, c.at[2]), c.face, c.high)
	var far: Array = Clearing.camp().road.filter(func(p: Array) -> bool: return p[0] > 8.0)
	far.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	s._body(Vector3(far[0][0], Clearing.high(Vector2(far[0][0], far[0][1])), far[0][1]), -2.0, 0.0)
	s._tripod(Clearing.FIRE)
	for o: Array in OUT:
		s._body(Vector3(o[0], Clearing.bed(Vector2(o[0], o[1])), o[1]), o[2], 0.0)


## seat 0: standing, 1.75 m with the hood
func _body(at: Vector3, turn: float, seat: float) -> void:
	var b := Node3D.new()
	b.position = at
	b.rotation.y = turn
	add_child(b)
	var hip := seat if seat > 0.0 else 0.92
	_put(b, _cone(0.15, 0.25, 0.56), Vector3(0, hip + 0.28, 0))
	_put(b, _cone(0.03, 0.17, 0.32), Vector3(0, hip + 0.68, 0.01))
	if seat > 0.0:
		for x: float in [-0.11, 0.11]:
			_put(b, _box(Vector3(0.15, 0.15, 0.46)), Vector3(x, seat + 0.05, 0.22))
			_put(b, _box(Vector3(0.12, seat, 0.14)), Vector3(x, seat / 2, 0.42))
	else:
		_put(b, _cone(0.24, 0.30, 0.92), Vector3(0, 0.46, 0))


func _tripod(at: Vector3) -> void:
	var top := at + Vector3(0, 2.0, 0)
	for k in 3:
		var foot := at + Vector3(cos(k * TAU / 3), 0, sin(k * TAU / 3)) * 1.05
		_pole(foot, foot + (top - foot) * 1.12, 0.045)
	_pole(at + Vector3(0, 0.98, 0), top, 0.014)
	_put(self, _cone(0.27, 0.30, 0.21), at + Vector3(0, 0.855, 0))
	_put(self, _cone(0.30, 0.14, 0.19), at + Vector3(0, 0.655, 0))


func _pole(a: Vector3, b: Vector3, r: float) -> void:
	var m := _put(self, _cone(r, r, a.distance_to(b)), (a + b) / 2)
	var y := (b - a).normalized()
	var x := y.cross(Vector3(0.3, 0.1, 1)).normalized()
	m.basis = Basis(x, y, x.cross(y))


func _put(to: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _grey
	m.position = at
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(m)
	return m


static func _cone(top: float, foot: float, high: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = foot
	c.height = high
	c.radial_segments = 9
	c.rings = 1
	return c


static func _box(size: Vector3) -> BoxMesh:
	var c := BoxMesh.new()
	c.size = size
	return c
