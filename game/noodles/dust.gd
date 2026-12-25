class_name FlourPuff
extends MeshInstance3D
## One puff of flour, used again and again

static var _net: ArrayMesh
var _age := 9.0
var _mat := ShaderMaterial.new()


func _init() -> void:
	if _net == null:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var r := RandomNumberGenerator.new()
		r.seed = 3
		for n in 230:
			var d := Vector3(r.randfn(), r.randf_range(-1.0, 1.0), r.randfn())
			d = d.normalized() * r.randf_range(0.35, 1.0)
			s.set_uv2(Vector2(1.0 if n % 10 == 0 else 0.0, 0.0))      # a soft cloud among the crumbs
			s.set_color(Color(d.x * 0.5 + 0.5, d.y * 0.5 + 0.5, d.z * 0.5 + 0.5, r.randf()))
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				s.set_uv(c)
				s.add_vertex(Vector3.ZERO)
		_net = s.commit()
	mesh = _net
	_mat.shader = preload("res://noodles/dust.gdshader")
	_mat.render_priority = 112
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3(-0.4, -0.05, -0.4), Vector3(0.8, 0.5, 0.8))
	visible = false


func puff(at: Vector3, strong: float) -> void:
	global_position = at
	_age = 0.0
	visible = true
	_mat.set_shader_parameter("strong", clampf(strong, 0.2, 1.0))


func _process(dt: float) -> void:
	if not visible:
		return
	_age += dt
	_mat.set_shader_parameter("age", _age)
	visible = _age < 1.4
