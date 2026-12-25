class_name Puff
extends MultiMeshInstance3D
## One cough of smoke out of a hood, or a breath of steam. Gone by itself after a second.

const CARDS := 5
const LASTS := 1.3
static var _shader: Shader
var _age := 0.0


## `at` and `out` in the world; `dark`: smoke, else steam
func _init(at: Vector3, out: Vector3, dark: bool) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = q
	multimesh.instance_count = CARDS
	for i in CARDS:
		multimesh.set_instance_transform(i, Transform3D())
		multimesh.set_instance_custom_data(i, Color(randf(), randf(), randf(), float(i) / CARDS))
	var m := ShaderMaterial.new()
	m.shader = preload("res://travelers/puff.gdshader")
	m.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
	m.set_shader_parameter("out_", out)
	m.set_shader_parameter("dark", 1.0 if dark else 0.0)
	m.render_priority = 119
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3(-0.6, -0.3, -0.6), Vector3(1.2, 1.4, 1.2))
	position = at


func _process(dt: float) -> void:
	_age += dt / LASTS
	(material_override as ShaderMaterial).set_shader_parameter("age", _age)
	if _age >= 1.0:
		queue_free()
