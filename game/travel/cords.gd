class_name Cords
extends MeshInstance3D
## Ropes that are drawn anew in every picture from the points they run through, in the world. As many as one likes in one mesh. See travel/traces.gd
## and travel/train.gd. (A rope that swings and falls by itself is horse/rope.gd.)

const SIDES := 6

var _m := ImmediateMesh.new()


func _init() -> void:
	name = "Cords"
	mesh = _m
	top_level = true
	layers = 2
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3(-9, -3, -9), Vector3(18, 8, 18))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## `near`: a place near by, what is far away from its own zero isn't drawn
func show_ropes(near: Vector3, ropes: Array, thick := 0.011) -> void:
	_m.clear_surfaces()
	global_transform = Transform3D(Basis(), near)
	if ropes.is_empty():
		return
	_m.surface_begin(Mesh.PRIMITIVE_TRIANGLES, Rope.look())
	for p: PackedVector3Array in ropes:
		_tube(p, near, thick)
	_m.surface_end()


func _tube(p: PackedVector3Array, near: Vector3, thick: float) -> void:
	var rings: Array[PackedVector3Array] = []
	var x := Vector3.UP
	var far := PackedFloat32Array([0.0])
	for i in p.size():
		var way := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		x = x - way * x.dot(way)
		x = x.normalized() if x.length() > 0.001 else way.cross(Vector3.RIGHT).normalized()
		var y := way.cross(x)
		var r := PackedVector3Array()
		for s in SIDES:
			r.append(x * cos(TAU * s / SIDES) + y * sin(TAU * s / SIDES))
		rings.append(r)
		if i:
			far.append(far[i - 1] + p[i].distance_to(p[i - 1]))
	for i in p.size() - 1:
		for s in SIDES:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var n := rings[i + q.x][(s + q.y) % SIDES]
				_m.surface_set_normal(n)
				_m.surface_set_uv(Vector2((s + q.y) / float(SIDES), far[i + q.x] * 24.0))
				_m.surface_add_vertex(p[i + q.x] + n * thick - near)


## A rope between two places that is `long`: it hangs down as far as it is longer than the way. `least`: a function that says how high it is under a place
static func bow(a: Vector3, b: Vector3, long: float, pieces := 12, least := Callable()) -> PackedVector3Array:
	var far := a.distance_to(b)
	var low := sqrt(maxf(0.0, 0.375 * far * (long - far))) if long < far * 1.6 else sqrt(maxf(0.0, long * long - far * far)) * 0.47
	var out := PackedVector3Array()
	for i in pieces + 1:
		var u := i / float(pieces)
		var p := a.lerp(b, u) + Vector3.DOWN * low * 4.0 * u * (1.0 - u)
		if least.is_valid():
			p.y = maxf(p.y, least.call(p) + 0.012)
		out.append(p)
	return out
