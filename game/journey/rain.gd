class_name JourneyRain
extends Node3D
## Rain on a journey. When it falls follows from the day and the hour alone, so everybody has the same without a word being sent.
## Never on the first day; on the second evening for the first time, so that one wishes for a roof. It pushes the fire down and never puts it out.

const FIRST := 2
const EVERY := 3                             # and then every third day
const FROM := 14.0
const TO := 21.8
const WET := 0.55                            # how low flames get with nothing over them
const MANY := 900

static var now := 0.0                        # 0..1

var journey: Journey
var _mat := ShaderMaterial.new()
var _t := 0.0
var _hiss := 0.0


static func due(day: int, hour: float) -> float:
	if day < FIRST or (day - FIRST) % EVERY != 0:
		return 0.0
	return smoothstep(FROM, FROM + 0.4, hour) * (1.0 - smoothstep(TO - 0.6, TO, hour))


## has anybody been rained on yet?
static func known(day: int, hour: float) -> bool:
	return day > FIRST or day == FIRST and hour > FROM + 0.4


func _ready() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = MANY
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for i in MANY:
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), (i + 0.5) / MANY))
	var n := MultiMeshInstance3D.new()
	n.name = "Drops"
	n.multimesh = mm
	_mat.shader = preload("res://journey/rain.gdshader")
	n.material_override = _mat
	n.custom_aabb = AABB(Vector3(-500, -10, -500), Vector3(1000, 40, 1000))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2                                             # like flames: no ink round it
	n.visible = false
	add_child(n)


func _exit_tree() -> void:
	now = 0.0


func _process(dt: float) -> void:
	now = move_toward(now, due(Day.number, Day.hour), dt * 0.5)
	_t = fposmod(_t + dt, 540.0)                             # all that goes round in the shader goes round in it too
	var n := get_node("Drops") as MultiMeshInstance3D
	n.visible = now > 0.01
	var hearth := journey.fire._hearth()
	hearth.wet = 0.0 if journey.fire_dry() else now
	if now < 0.01:
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		_mat.set_shader_parameter("eye", cam.global_position)
		Sfx.hold("rain", "rain", cam.global_position + Vector3(0, 2.0, 0), 0.9 * now)
	_mat.set_shader_parameter("clock", _t)
	_mat.set_shader_parameter("much", now)
	var dry := journey.dry()
	_mat.set_shader_parameter("dry_a", dry[0])
	_mat.set_shader_parameter("dry_b", dry[1])
	_hiss -= dt
	if _hiss < 0.0 and hearth.wet > 0.3 and not hearth.cold:
		_hiss = randf_range(1.4, 4.0)
		Sfx.play("hiss", hearth.global_position + Vector3.UP * 0.2, 0.30 * now, randf_range(1.1, 1.4))
