class_name Joinery
extends Grey
## The same plain shapes out of real wood: the grain runs along every board and pole, no two of them are cut from the same place, and what is iron
## goes into `metal`. The place's own shader draws it (look/scan.gdshader), so sun, fire and fog fall on it like on everything else.
##   var g := Joinery.new(); g.box(middle, half, 0.4); g.metal.rod(a, b, radius, 1.0); g.show_on(node)

const TILE := 0.85                           # metres that one picture of wood is wide and high

var metal: Joinery                            # null in the iron itself
var _along := Vector3.UP                     # the grain of this piece
var _from := Vector2.ZERO                    # where in the picture it is cut from
var _n := 0
static var _wood: ShaderMaterial
static var _iron: ShaderMaterial


func _init(is_iron := false) -> void:
	super()
	if not is_iron:
		metal = Joinery.new(true)


## `night`: whose light falls on it. Once for each evening that begins
static func light(night: Night) -> void:
	_wood = ShaderMaterial.new()
	_wood.shader = preload("res://look/scan.gdshader")
	for t in ["tile_a", "tile_b", "tile_c"]:
		_wood.set_shader_parameter(t, preload("res://assets/scans/wood.png"))
	_wood.set_shader_parameter("tint", Color(1.02, 0.80, 0.60))
	_iron = Tripod.iron()
	if night:
		night.lit(_wood)
		night.lit(_iron)


func _face(p: Array, how: float) -> void:
	var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized()
	var end := absf(n.dot(_along)) > 0.9
	var v := _along if not end else n.cross(Vector3.RIGHT if absf(n.x) < 0.8 else Vector3.UP).normalized()
	var u := v.cross(n).normalized()
	for i in range(1, p.size() - 1):
		for q: Vector3 in [p[0], p[i], p[i + 1]]:
			_st.set_normal(on.basis.orthonormalized() * n)
			if metal:                                            # dark where it was sawn off
				_st.set_color(Color(clampf(0.28 + how * 1.35, 0.35, 1.0) * (0.62 if end else 1.0), 0, 0, 1))
				_st.set_uv(Vector2(q.dot(u), q.dot(v)) / TILE + _from)
			else:
				_st.set_color(Color(clampf(how, 0.2, 1.0), 0.25, 0, 0))
				_st.set_uv(Vector2(q.dot(u), q.dot(v)) * 5.0)
			_st.add_vertex(on * q)


func _cut(along: Vector3) -> void:
	_along = along.normalized()
	_n += 1
	_from = Vector2(fposmod(_n * 0.618, 1.0), fposmod(_n * 0.377, 1.0))


func box(at: Vector3, half: Vector3, how: float, turn := Basis()) -> void:
	_cut(turn * [Vector3.RIGHT, Vector3.UP, Vector3.BACK][half.max_axis_index()])
	super(at, half, how, turn)


func rod(a: Vector3, b: Vector3, r: float, how: float, sides := 8, r2 := -1.0) -> void:
	_cut(b - a)
	super(a, b, r, how, sides, r2)


## rim out of eight bent pieces, seven spokes, a hub, and an iron band round it all
func wheel(r: float, half: float, how: float) -> void:
	var n := 24
	var i0 := r - 0.060
	var out := r - 0.007
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var ring := func(k: float, rr: float, z: float) -> Vector3: return Vector3(cos(k) * rr, sin(k) * rr, z)
		if i % 3 == 0:
			_n += 1
			_from = Vector2(fposmod(_n * 0.618, 1.0), fposmod(_n * 0.377, 1.0))
		_along = (ring.call(b, 1.0, 0.0) - ring.call(a, 1.0, 0.0)).normalized()
		var k := how * (0.86 if i % 3 == 0 else 1.0)           # where two pieces meet
		_face([ring.call(a, i0, half), ring.call(b, i0, half), ring.call(b, i0, -half), ring.call(a, i0, -half)], k * 0.8)
		_face([ring.call(a, out, half), ring.call(b, out, half), ring.call(b, i0, half), ring.call(a, i0, half)], k)
		_face([ring.call(a, i0, -half), ring.call(b, i0, -half), ring.call(b, out, -half), ring.call(a, out, -half)], k)
		var w := half * 0.92
		metal._along = Vector3.BACK
		metal._face([ring.call(a, r, -w), ring.call(b, r, -w), ring.call(b, r, w), ring.call(a, r, w)], 0.95)
		for s: float in [-1.0, 1.0]:
			var q := [ring.call(a, r, w * s), ring.call(b, r, w * s), ring.call(b, out - 0.002, w * s), ring.call(a, out - 0.002, w * s)]
			if s < 0.0:
				q.reverse()
			metal._face(q, 0.8)
	for i in 7:                                              # an odd number: no two of them make one straight line
		var a := TAU * i / 7.0 + 0.3
		box(Vector3(cos(a), sin(a), 0) * (r - 0.03) * 0.5, Vector3((r - 0.05) * 0.5, 0.020, 0.015), how * (1.0 + 0.1 * (i % 3)), Basis(Vector3.BACK, a))
	rod(Vector3(0, 0, -half * 1.9), Vector3(0, 0, half * 1.9), 0.066, how * 0.95, 12)
	for s: float in [-1.0, 1.0]:
		metal.rod(Vector3(0, 0, s * half * 1.25), Vector3(0, 0, s * half * 1.65), 0.071, 0.9, 12)
		metal.rod(Vector3(0, 0, s * half * 1.9), Vector3(0, 0, s * half * 2.15), 0.026, 1.0, 8)


## the head of a nail that looks out this way
func nail(at: Vector3, out: Vector3) -> void:
	metal.rod(at, at + out.normalized() * 0.006, 0.011, 1.0, 6, 0.007)


static func wood() -> ShaderMaterial:
	if _wood == null:
		light(null)
	return _wood


func show_on(node: Node3D, title := "Wood") -> MeshInstance3D:
	wood()
	var m := MeshInstance3D.new()
	m.name = title
	m.mesh = mesh()
	m.material_override = _wood
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(m)
	var i := metal.mesh()
	if i.get_surface_count():
		var q := MeshInstance3D.new()
		q.name = title + "_Iron"
		q.mesh = i
		q.material_override = _iron
		q.layers = 2
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(q)
	return m
