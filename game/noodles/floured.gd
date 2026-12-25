class_name Floured
extends MeshInstance3D
## The floured place on the table where noodles are pulled. It comes with the work and goes when nobody has worked there for a while

const LASTS := 90.0
var _much := 0.0
var _want := 0.0
var _idle := 999.0
var _mat := ShaderMaterial.new()


func _init() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(1.10, 0.46)
	mesh = q
	_mat.shader = preload("res://noodles/floured.gdshader")
	_mat.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
	_mat.render_priority = -1
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


func here(p: Vector3) -> bool:
	return visible and Vector2(p.x - global_position.x, p.z - global_position.z).length() < 0.25


## more flour on it; the first time it is laid down here
func strew(p: Vector3, across: Vector3, by: float) -> void:
	if not here(p):
		_much = 0.0
		_want = 0.0
		across = (across * Vector3(1, 0, 1)).normalized()
		global_transform = Transform3D(Basis(across, Vector3.UP, across.cross(Vector3.UP)), p + Vector3.UP * 0.0007)
	visible = true
	_idle = 0.0
	_want = minf(_want + by, 1.0)


func idle() -> float:
	return _idle


func _process(dt: float) -> void:
	if not visible:
		return
	_idle += dt
	if _idle > LASTS:
		_want = maxf(0.0, _want - dt * 0.05)
		visible = _want > 0.0
	_much = lerpf(_much, _want, 1.0 - exp(-5.0 * dt))
	_mat.set_shader_parameter("much", _much)
