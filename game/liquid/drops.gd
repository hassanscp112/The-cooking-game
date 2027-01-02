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
var _fly: GeometryInstance3D      # draws the drops
var _lie: GeometryInstance3D      # and the spots they leave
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
	_fly = _make(_mm, ball, m, MANY)
	_fly.layers = Item.IN_A_POT         # the coals under a pot shone through it on to them: they looked like popcorn
	var quad := PlaneMesh.new()
	quad.size = Vector2(2, 2)
	var s := ShaderMaterial.new()
	s.shader = preload("res://liquid/spot.gdshader")
	s.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
	_lie = _make(_sm, quad, s, SPOTS)


func _make(mm: MultiMesh, mesh: Mesh, m: Material, n: int) -> MultiMeshInstance3D:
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
	add_child(i)
	return i


func drop(at: Vector3, v: Vector3, size: float, c: Color) -> void:
	if _drops.size() >= MANY:
		_drops.pop_front()
	_drops.append([at, v, size, c, 0.0])


## a crown of little drops where something goes in
## small: under 1 for something as little as a glass
func splash(at: Vector3, c: Color, strong: float, wide := 0.012, small := 1.0) -> void:
	for i in int(clampf(strong * 9.0, 1.0, 12.0)):
		var a := _rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		drop(at + out * wide, out * _rng.randf_range(0.10, 0.38) * (0.6 + strong) * small + Vector3.UP * _rng.randf_range(0.35, 1.0) * (0.55 + 0.6 * strong), _rng.randf_range(0.0022, 0.0052) * small, c)


## soup on the table runs together into one spot instead of a hundred, on the ground into a puddle
func spill(at: Vector3, c: Color, ml: float) -> void:
	if Item.near_ground(at, 0.5) and _puddle(at, c, ml):
		return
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


const WIDE := 0.46               # the biggest puddle, metres from its middle
var _puddles := []               # [node, middle, size, colour, wet]


## A lot of it on the ground: a puddle that follows the ground and grows, a whole pot fits into it. Only a few drops: false
func _puddle(at: Vector3, c: Color, ml: float) -> bool:
	var best := []
	for p: Array in _puddles:
		var d := Vector2(at.x - p[1].x, at.z - p[1].z).length()
		if p[4] > 0.0 and d < maxf(p[2] * 0.85, 0.16) and (best.is_empty() or p[2] > best[2]):
			best = p
	if best.is_empty():
		if ml < 4.0:
			return false
		for p: Array in _puddles:                              # the driest one makes room
			if best.is_empty() or p[4] < best[4]:
				best = p
		if _puddles.size() < 3 and (best.is_empty() or best[4] > 0.0):
			var n := MeshInstance3D.new()
			var m := ShaderMaterial.new()
			m.shader = preload("res://liquid/spot.gdshader")
			m.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
			n.material_override = m
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(n)
			best = [n, at, 0.0, c, 0.0]
			_puddles.append(best)
		best[1] = at
		best[2] = 0.05
		best[3] = c
		best[0].mesh = _lie_on_ground(at)
		best[0].global_transform = Transform3D(Basis(), Vector3(at.x, 0, at.z))
	var had: float = best[2] * best[2]
	var more := ml * 3.4e-5
	best[2] = minf(sqrt(had + more), WIDE)
	best[3] = (best[3] as Color).lerp(c, more / (had + more))
	best[4] = 1.0
	return true


static func _lie_on_ground(at: Vector3) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 10
	for j in n + 1:
		for i in n + 1:
			var u := Vector2(i, j) / n
			var p := (u * 2.0 - Vector2.ONE) * WIDE
			s.set_uv(u)
			s.set_color(Color.WHITE)
			s.add_vertex(Vector3(p.x, Clearing.high(Vector2(at.x, at.z) + p) + 0.007, p.y))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			for k: int in [a, a + 1, a + n + 2, a, a + n + 2, a + n + 1]:
				s.add_index(k)
	return s.commit()


## the splashes for which `where` is true are gone
func wiped(where: Callable) -> void:
	_spots = _spots.filter(func(s: Array) -> bool: return not where.call(s[0]))


func dry() -> void:
	_spots.clear()
	_drops.clear()
	for p in _puddles:
		p[4] = 0.0


## where all of them are right now
static func _round(n: GeometryInstance3D, them: Array, spare: float) -> void:
	var low := Vector3.INF
	var high := -Vector3.INF
	for d: Array in them:
		low = low.min(d[0])
		high = high.max(d[0])
	Around.box(n, low, high, spare)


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
			if not under.has("surface") and not under.has("hot") and not under.has("clean"):
				spill(d[0], d[3], pow(d[2] * 100.0, 3.0) * 4.2 * 2.0)
		elif d[4] < 3.0:
			left.append(d)
	_drops = left
	_mm.visible_instance_count = _drops.size()
	_round(_fly, _drops, 0.2)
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
	for p in _puddles:
		p[4] = maxf(0.0, p[4] - dt / 40.0)                     # the ground drinks it
		p[0].visible = p[4] > 0.0
		if p[4] > 0.0:
			var c: Color = p[3]
			p[0].material_override.set_shader_parameter("size", p[2] / WIDE)
			p[0].material_override.set_shader_parameter("own", Vector4(c.r, c.g, c.b, p[4]))
	_sm.visible_instance_count = _spots.size()
	_round(_lie, _spots, 0.3)
	for i in _spots.size():
		var s: Array = _spots[i]
		_sm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s[1], 1, s[1])), s[0]))
		_sm.set_instance_color(i, Color(s[2].r, s[2].g, s[2].b, clampf(s[3], 0.0, 1.0)))
