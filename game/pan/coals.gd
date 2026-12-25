class_name PanCoals
extends Node3D
## The little iron bowl of coals the pan stands on, right of the soup pot. How hot it is somewhere over it: at().
## It can be moved: everything here goes by its own place. Another fire of this kind says in _body() and _coals() what is different, see burger/griddle.gd

const AT := Vector3(0.42, Kitchen.TOP, -0.30)
const TALL := 0.062                          # the pan stands on three lugs, this high
const WIDE := 0.200
var tall := TALL                             # so high over its zero stands what it heats
var glow := 1.0
var body: StaticBody3D
var _light := OmniLight3D.new()
var _t := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_light.position = Vector3(0, 0.040, 0)
	_body()
	var m := ShaderMaterial.new()
	m.shader = preload("res://liquid/coals.gdshader")
	m.set_shader_parameter("ash", preload("res://liquid/art/coals.png"))
	m.set_shader_parameter("glow", glow)
	var bed := MeshInstance3D.new()
	bed.mesh = _coals()
	bed.material_override = m
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)
	_light.light_color = Color("ff6a24")
	_light.omni_range = 0.42
	_light.light_specular = 0.0
	_light.light_cull_mask = 1
	_light.omni_attenuation = 1.2
	add_child(_light)


## the iron, and what one bumps into
func _body() -> void:
	position = AT
	var bowl := Paint.part("res://pan/pan.glb", "Fire_Bowl")
	bowl.material_override = Frying.iron()
	add_child(bowl)
	_solid([[Vector3(0, TALL * 0.5, 0), WIDE - 0.004, TALL]])


## round ones: [middle, radius, height], and boxes: [middle, half]
func _solid(what: Array) -> void:
	body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	for w: Array in what:
		var c := CollisionShape3D.new()
		if w[1] is Vector3:
			var b := BoxShape3D.new()
			b.size = w[1] * 2.0
			c.shape = b
		else:
			var s := CylinderShape3D.new()
			s.radius = w[1]
			s.height = w[2]
			c.shape = s
		c.position = w[0]
		body.add_child(c)
	add_child(body)


func _coals() -> Mesh:
	return _bed()


## the same coals as under the pot, lying in the hollow of the bowl
static func _bed(turned := 1.9) -> ArrayMesh:
	var a := Embers._heap().surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		var x := v[i].x * 0.86
		var z := v[i].z * 0.86
		var r := sqrt(x * x + z * z)
		var low := 0.021 + 0.002 * minf(1.0, r / 0.14) + 0.40 * maxf(0.0, r - 0.138)
		v[i] = Vector3(x, minf(TALL - 0.004, low + (v[i].y - 0.012) * 0.9), z).rotated(Vector3.UP, turned)
	a[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func frame(dt: float) -> void:
	_t += dt
	_light.light_energy = 0.22 + 0.03 * sin(_t * 2.1 + 2.0) + 0.02 * sin(_t * 5.3)


## 0 to 1, see cooking/heat.gd
func at(p: Vector3, facing := Vector3.ZERO) -> float:
	var d := to_local(p)
	var far := Vector2(d.x, d.z).length()
	if d.y < 0.0 or d.y > 0.7 or far > 0.4:
		return 0.0
	return (1.0 - smoothstep(0.12, 0.34, far)) * (1.0 - smoothstep(0.07, 0.42, d.y - tall + TALL)) * Heat.seen(facing, global_basis * Vector3(-d.x, 0.03 - d.y, -d.z)) * 0.95
