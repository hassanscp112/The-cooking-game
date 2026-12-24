class_name PanCoals
extends Node3D
## The little iron bowl of coals the pan stands on, right of the soup pot. How hot it is somewhere over it: at().

const AT := Vector3(0.42, Kitchen.TOP, -0.30)
const TALL := 0.062                          # the pan stands on three lugs, this high
const WIDE := 0.200
var _light := OmniLight3D.new()
var _t := 0.0


func _ready() -> void:
	position = AT
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var bowl := Paint.part("res://pan/pan.glb", "Fire_Bowl")
	bowl.material_override = Frying.iron()
	add_child(bowl)
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://liquid/coals.gdshader")
	glow.set_shader_parameter("ash", preload("res://liquid/art/coals.png"))
	var bed := MeshInstance3D.new()
	bed.mesh = Embers._heap()
	bed.scale = Vector3(0.90, 0.96, 0.90)
	bed.position.y = 0.008
	bed.rotation.y = 1.9
	bed.material_override = glow
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)
	_light.light_color = Color("ff6a24")
	_light.omni_range = 0.42
	_light.light_cull_mask = 1
	_light.omni_attenuation = 1.2
	_light.position = Vector3(0, 0.040, 0)
	add_child(_light)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = WIDE - 0.004
	s.height = TALL
	c.shape = s
	c.position.y = TALL * 0.5
	body.add_child(c)
	add_child(body)


func frame(dt: float) -> void:
	_t += dt
	_light.light_energy = 0.32 + 0.04 * sin(_t * 2.1 + 2.0) + 0.03 * sin(_t * 5.3)


## 0 to 1, see cooking/heat.gd
func at(p: Vector3, facing := Vector3.ZERO) -> float:
	var d := p - AT
	var far := Vector2(d.x, d.z).length()
	if d.y < 0.0 or d.y > 0.7 or far > 0.4:
		return 0.0
	return (1.0 - smoothstep(0.12, 0.34, far)) * (1.0 - smoothstep(0.07, 0.42, d.y)) * Heat.seen(facing, Vector3(-d.x, 0.03 - d.y, -d.z)) * 0.95
