class_name Dust
extends MultiMeshInstance3D
## Dust from under hooves and wheels. A fixed number of small clouds, the oldest one is used again. On cobbles there is little of it, on earth and grass more.

const MANY := 64
const LASTS := 0.95

var _age := PackedFloat32Array()
var _much := PackedFloat32Array()
var _next := 0
var _busy := false


func _init(night: Night) -> void:
	name = "Dust"
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = q
	multimesh.instance_count = MANY
	multimesh.visible_instance_count = 0
	_age.resize(MANY)
	_age.fill(1.0)
	_much.resize(MANY)
	var m := ShaderMaterial.new()
	m.shader = preload("res://travel/dust.gdshader")
	m.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
	m.render_priority = 110
	if night:
		night.lit(m)
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	layers = 2
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## one cloud on the ground there: how wide it gets, metres, and how thick it is, 0..1
func puff(at: Vector3, wide: float, much: float) -> void:
	_age[_next] = 0.0
	_much[_next] = much
	multimesh.set_instance_transform(_next, Transform3D(Basis.from_scale(Vector3.ONE * wide), at))
	multimesh.set_instance_custom_data(_next, Color(0, much, randf(), 0))
	_next = (_next + 1) % MANY
	multimesh.visible_instance_count = MANY
	_busy = true


func _process(dt: float) -> void:
	if not _busy:
		return
	_busy = false
	for i in MANY:
		if _age[i] >= 1.0:
			continue
		_age[i] = minf(1.0, _age[i] + dt / LASTS)
		var c := multimesh.get_instance_custom_data(i)
		multimesh.set_instance_custom_data(i, Color(_age[i], _much[i], c.b, 0))
		_busy = true
	if not _busy:
		multimesh.visible_instance_count = 0
