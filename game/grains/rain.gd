class_name GrainRain
extends MultiMeshInstance3D
## Everything loose that is in the air, and what fell beside: a stream out of a scoop, spilled rice on the table. One node for the whole kitchen.

const MOST := 420
const A_BUNCH := 0.55            # millilitres one bunch stands for
const A_FEW := 10                # grains in it
const WET := -0.05               # as `stays`, less than 0: it falls into something wet, bobs and sinks so many metres

var bunch := A_BUNCH
var _next := 0
var _now := 0.0
var _fresh := true
var _left := 0.0                 # seconds until the last one is gone
var _size := 1.0
var _mat := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()


func _init(mesh: ArrayMesh = null, most := MOST, look: Shader = preload("res://grains/rain.gdshader"), order := 112) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh if mesh else HeapView.bunch(HeapView.pip(0.0050, 0.0014, 0.0014, 4, 1), A_FEW)
	mm.instance_count = most
	for i in most:
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(-99, 0.1, 0), Vector3(0, 0, 0)), Vector3.ZERO))
	multimesh = mm
	_mat.shader = look
	_mat.render_priority = order
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## big ones that fly by themselves: so many metres is half of one. `beak`: a chickpea
func shape(r: float, beak: bool) -> void:
	_size = r / 0.0055
	_mat.set_shader_parameter("beak", float(beak))


func _process(dt: float) -> void:
	_now += dt
	if _left > 0.0:
		_left -= dt
		if _left <= 0.0:
			_fresh = true
		_mat.set_shader_parameter("now", _now)
		visible = _left > 0.0


## one bunch flies from here and lands `down` metres lower. `stays`: seconds it lies there afterwards
func fling(from: Vector3, v: Vector3, down: float, c: Color, stays := 0.0, size := 1.0, soft := 0.0) -> float:
	var t := (v.y + sqrt(maxf(0.0, v.y * v.y + 19.6 * maxf(down, 0.0)))) / 9.8
	var box := AABB(from, Vector3.ZERO).expand(from + Vector3(v.x, 0, v.z) * t + Vector3.DOWN * down).grow(0.08 if stays <= 0.0 else 0.25)      # no bigger than it has to be: only a few lamps shine on one thing
	custom_aabb = box if _fresh else custom_aabb.merge(box)
	_fresh = false
	multimesh.set_instance_transform(_next, Transform3D(Basis(v, Vector3(_now, t, _rng.randf()), Vector3(stays, size * _size, soft)), from))
	multimesh.set_instance_color(_next, c)
	_next = (_next + 1) % multimesh.instance_count
	_left = maxf(_left, t + (2.6 if stays < 0.0 else stays) + 0.6)
	if not visible:
		visible = true
		_mat.set_shader_parameter("now", _now)
	return t


## so many millilitres of it, as a cloud `wide` metres wide
func pour(ml: float, from: Vector3, v: Vector3, wide: Vector3, down: float, colours: Array, stays := 0.0, powder := false, sticky := 0.0) -> void:
	var n := ml / bunch
	var many := int(n) + int(_rng.randf() < n - int(n))
	many = mini(many, 26) if not powder else mini(ceili(many * 0.5), 12)
	for i in many:
		var p := from + Vector3(_rng.randfn(0, wide.x), _rng.randfn(0, wide.y), _rng.randfn(0, wide.z))
		var q := v + Vector3(_rng.randfn(0, 0.03), _rng.randfn(0, 0.03), _rng.randfn(0, 0.03))
		fling(p, q, down + p.y - from.y, colours[_rng.randi() % colours.size()], stays * _rng.randf_range(0.6, 1.2) if stays > 0.0 else stays, _rng.randf_range(0.9, 1.15) * (2.6 if powder else 1.0), 1.0 if powder else -sticky)
