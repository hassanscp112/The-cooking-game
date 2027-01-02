class_name Bubbles
extends MultiMeshInstance3D
## What rises in a hot pot: first a few small ones at the wall, then more and more, then it rolls. A bubble comes up, rides along
## with the soup, and bursts with a ring and a spatter.

const MANY := 40
var _mm := MultiMesh.new()
var _all := []                   # [place, age, life, size, how it drifts]
var _beat := 0
var _owed := 0.0
var _rng := RandomNumberGenerator.new()
var burst := func(_p: Vector2, _size: float) -> void: pass


func _init() -> void:
	var dome := SphereMesh.new()
	dome.radius = 1.0
	dome.height = 1.0
	dome.is_hemisphere = true
	dome.radial_segments = 10
	dome.rings = 4
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = dome
	_mm.instance_count = MANY
	_mm.visible_instance_count = 0
	multimesh = _mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://liquid/bubble.gdshader")
	m.render_priority = 109
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func froth(p: Vector2, n: int, spread: float) -> void:
	for i in n:
		if _all.size() < MANY:
			_all.append([p + Vector2(_rng.randf_range(-spread, spread), _rng.randf_range(-spread, spread)), 0.0, _rng.randf_range(0.25, 1.1), _rng.randf_range(0.014, 0.034), Vector2.ZERO])


func frame(top: Surface, flow: Flow, hot: float, c: Color, thick: float, dt: float) -> void:
	_owed += dt * hot * hot * 34.0 * (1.0 - 0.8 * smoothstep(0.3, 0.8, thick)) * (2.2 if top.slow > 0.0 else 1.0)         # thick soup: few, but fat and slow
	while _owed > 1.0:
		_owed -= 1.0
		if _all.size() >= MANY:
			continue
		var p: Vector2
		if hot > 0.35 and _rng.randf() < 0.75:
			var w: Vector4 = flow.wells[_rng.randi() % Flow.WELLS]
			p = Vector2(w.x, w.y) + Vector2(_rng.randfn(0, 0.11), _rng.randfn(0, 0.11))
		else:
			p = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.80, 0.95)
		var big := _rng.randf()
		p = top.beside(p, 0.02)
		_all.append([p.limit_length(0.95), 0.0, _rng.randf_range(0.18, 0.55) + thick * 1.1, lerpf(0.018, 0.030 + (0.030 + 0.075 * thick) * hot, big * big), flow.at(p)])
	var left := []
	_beat += 1
	for i in _all.size():
		var b: Array = _all[i]
		b[1] += dt
		if (i + _beat) % 4 == 0:
			b[4] = flow.at(b[0])
			b[0] = (b[0] as Vector2).lerp(top.beside(b[0], b[3]), 0.6)      # round a slice, not over it
		b[0] += b[4] * dt
		b[0] = (b[0] as Vector2).limit_length(0.975 - b[3])      # not through the wall
		if b[1] > b[2]:
			burst.call(b[0], b[3])
		else:
			left.append(b)
	_all = left
	_mm.visible_instance_count = _all.size()
	if top.slow > 0.0:                                       # a skin of starch
		c = c.lerp(Color(0.98, 0.95, 0.88), 0.75)
	var t := top.global_transform
	if _all:
		Around.box(self, t.origin - Vector3.ONE * top.wide, t.origin + Vector3.ONE * top.wide, 0.1)
	for i in _all.size():
		var b: Array = _all[i]
		var e: float = b[1] / b[2]
		var s: float = b[3] * smoothstep(0.0, 0.35, e) * (1.0 + 0.12 * e)
		var p: Vector2 = b[0]
		var at := t * Vector3(p.x, 0.004 + top.high_at(p, flow) + top.bed / top.wide, p.y)
		var w := s * top.wide * (1.0 + 0.7 * minf(top.slow * 2.0, 1.0))        # between grains they are fat
		_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w, w * (0.75 + 0.35 * e), w)), at))
		c.a = smoothstep(0.0022, 0.0050, w)
		_mm.set_instance_color(i, c)
