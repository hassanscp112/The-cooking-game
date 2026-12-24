class_name Drops
extends Node3D
## Everything small that flies: splashes, drips, and the wet spots they leave. A fixed number of each, the oldest makes room.

const MANY := 56
const SPOTS := 20

var into := func(_p: Vector3) -> Dictionary: return {y = Kitchen.TOP}      # what is under a place: {y, surface}
var hit := func(_p: Vector3, _d: Dictionary) -> void: pass
var _drops := []                 # [place, speed, size, colour, age]
var _spots := []                 # [place, size, colour, wet]
var _mm := MultiMesh.new()
var _sm := MultiMesh.new()
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 8
	ball.rings = 5
	var m := ShaderMaterial.new()
	m.shader = preload("res://liquid/drop.gdshader")
	m.render_priority = 111
	_make(_mm, ball, m, MANY)
	var quad := PlaneMesh.new()
	quad.size = Vector2(2, 2)
	var s := ShaderMaterial.new()
	s.shader = preload("res://liquid/spot.gdshader")
	s.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
	_make(_sm, quad, s, SPOTS)


func _make(mm: MultiMesh, mesh: Mesh, m: Material, n: int) -> void:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	i.custom_aabb = AABB(Vector3(-4, -0.1, -4), Vector3(8, 4, 8))
	add_child(i)


func drop(at: Vector3, v: Vector3, size: float, c: Color) -> void:
	if _drops.size() >= MANY:
		_drops.pop_front()
	_drops.append([at, v, size, c, 0.0])


## a crown of little drops where something goes in
func splash(at: Vector3, c: Color, strong: float, wide := 0.012) -> void:
	for i in int(clampf(strong * 9.0, 1.0, 12.0)):
		var a := _rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		drop(at + out * wide, out * _rng.randf_range(0.10, 0.38) * (0.6 + strong) + Vector3.UP * _rng.randf_range(0.35, 1.0) * (0.55 + 0.6 * strong), _rng.randf_range(0.0022, 0.0052), c)


## soup on the table runs together into one spot instead of a hundred
func spill(at: Vector3, c: Color, ml: float) -> void:
	for s in _spots:
		var d := (s[0] as Vector3).distance_to(at)
		if absf(s[0].y - at.y) < 0.01 and d < s[1] * 0.8 and s[1] < 0.16:
			var had: float = s[1] * s[1]
			var more := ml * 6e-5
			s[0] = (s[0] as Vector3).lerp(at, more / (had + more))
			s[1] = sqrt(had + more)
			s[2] = (s[2] as Color).lerp(c, more / (had + more))
			s[3] = 1.0
			return
	if _spots.size() >= SPOTS:
		_spots.pop_front()
	_spots.append([at + Vector3.UP * (0.0012 + 0.0001 * _spots.size()), maxf(0.007, sqrt(ml * 1.2e-4)), c, 1.0])


func dry() -> void:
	_spots.clear()
	_drops.clear()


func frame(dt: float) -> void:
	var left := []
	for d in _drops:
		d[1] += Vector3.DOWN * 9.8 * dt
		d[0] += d[1] * dt
		d[4] += dt
		if d[1].y > 0.0:                                       # on its way up
			left.append(d)
			continue
		var under: Dictionary = into.call(d[0] - d[1] * dt)
		if d[0].y < under.y:
			d[0].y = under.y
			hit.call(d[0], under)
			if not under.has("surface"):
				spill(d[0], d[3], pow(d[2] * 100.0, 3.0) * 4.2 * 2.0)
		elif d[4] < 3.0:
			left.append(d)
	_drops = left
	_mm.visible_instance_count = _drops.size()
	for i in _drops.size():
		var d: Array = _drops[i]
		var v: Vector3 = d[1]
		var s: float = d[2]
		var y := v.normalized() if v.length() > 0.05 else Vector3.UP
		var x := y.cross(Vector3(0.3, 0.1, 1)).normalized()
		var long := 1.0 + minf(v.length() * 0.35, 0.8)
		_mm.set_instance_transform(i, Transform3D(Basis(x * s / sqrt(long), y * s * long, x.cross(y) * s / sqrt(long)), d[0]))
		_mm.set_instance_color(i, d[3])
	for k in range(_spots.size() - 1, -1, -1):
		_spots[k][3] -= dt / (14.0 + _spots[k][1] * 260.0)
		if _spots[k][3] <= 0.0:
			_spots.remove_at(k)
	_sm.visible_instance_count = _spots.size()
	for i in _spots.size():
		var s: Array = _spots[i]
		_sm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s[1], 1, s[1])), s[0]))
		_sm.set_instance_color(i, Color(s[2].r, s[2].g, s[2].b, clampf(s[3], 0.0, 1.0)))
