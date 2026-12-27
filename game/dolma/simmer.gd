class_name Simmer
extends MultiMeshInstance3D
## The sauce boils up between what is packed in a pot: fat bubbles in the gaps and along the wall, each with its small blop.
## The liquid's own bubbles are down there too, but the rolls hide them.

const MANY := 34
const TRIES := 9

var _mm := MultiMesh.new()
var _all := []                   # [place, age, life, radius]
var _owed := 0.0


func _init(room: AABB) -> void:
	var dome := SphereMesh.new()
	dome.radius = 1.0
	dome.height = 1.0
	dome.is_hemisphere = true
	dome.radial_segments = 8
	dome.rings = 3
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = dome
	_mm.instance_count = MANY
	_mm.visible_instance_count = 0
	multimesh = _mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://liquid/bubble.gdshader")
	m.render_priority = 110
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = room


## boil 0..1, the sauce's surface over the pot's zero, and its colour
func frame(p: Pack, dt: float) -> void:
	_owed += dt * p.boil * (10.0 + 50.0 * p.boil)
	while _owed > 1.0:
		_owed -= 1.0
		if _all.size() >= MANY:
			continue
		var best := Vector3.ZERO
		var least := INF
		for k in TRIES:                                      # where the sauce comes out easiest: the lowest of a few places
			var q := Vector2.from_angle(randf() * TAU) * p.r * (sqrt(randf()) * 0.96 if k < TRIES - 3 and not p.plate else randf_range(0.90, 0.95))
			var h := p.high_at(q.x, q.y)
			if h < least:
				least = h
				best = Vector3(q.x, h, q.y)
		var over := least - p.sauce
		if over > 0.016:                                     # nothing gets up here
			continue
		best.y = maxf(p.sauce, least) + 0.0005
		_all.append([best, 0.0, randf_range(0.22, 0.62), lerpf(0.0045, 0.0125, pow(randf(), 1.6)) * (0.7 + 0.4 * p.boil)])
	var c := p.dye.lerp(Color(1.0, 0.62, 0.30), 0.30)
	var n := 0
	var left := []
	for b: Array in _all:
		b[1] += dt
		if b[1] > b[2]:
			continue
		left.append(b)
		var e: float = b[1] / b[2]
		var w: float = b[3] * smoothstep(0.0, 0.4, e) * (1.0 + 0.15 * e)
		_mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(w, w * (0.7 + 0.5 * e), w)), b[0]))
		_mm.set_instance_color(n, Color(c, 1.0))
		n += 1
	_all = left
	_mm.visible_instance_count = n


func quiet() -> bool:
	return _all.is_empty()
