class_name Face
extends MeshInstance3D
## What a traveler thinks, as an emoji in its normal colours that floats in the dark of the hood. Dark when there is nothing to say.

const FACES := ["waiting", "delighted", "unsure", "disgusted", "hot", "salty"]
const GLOW := {waiting = Color("d9a63c"), delighted = Color("e8b23c"), unsure = Color("d9a63c"), disgusted = Color("83a838"), hot = Color("e8602c"), salty = Color("d9a63c")}
const BEAT := {waiting = 0.7, delighted = 0.24, unsure = 0.8, disgusted = 0.32, hot = 0.16, salty = 0.45}

signal lights(colour: Color, strength: float)        # for the rim of the hood and whatever else it shines on

var shown := ""
var _m := ShaderMaterial.new()
var _lit := 0.0
var _want := 0.0
var _t := 0.0


func _init(wide := 0.27) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(wide, wide)
	mesh = q
	_m.shader = preload("res://travelers/face.gdshader")
	_m.set_shader_parameter("faces", preload("res://assets/travelers/faces.png"))
	material_override = _m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func say(what: String) -> void:
	if what == shown:
		return
	if what:
		_m.set_shader_parameter("which", Vector2(0, FACES.find(what)))
		_t = 0.0
		if shown:
			_lit = 0.35                                     # from one to the next it only dips
	shown = what
	_want = 1.0 if what else 0.0


func _process(dt: float) -> void:
	if _lit == 0.0 and _want == 0.0:
		return
	_lit = move_toward(_lit, _want, dt * (9.0 if _want > _lit else 3.0))
	_t += dt
	visible = _lit > 0.0
	if shown:
		_m.set_shader_parameter("which", Vector2(int(_t / BEAT[shown]) % 2, FACES.find(shown)))
	_m.set_shader_parameter("lit", _lit)
	if shown:
		lights.emit(GLOW[shown], _lit * (0.9 + 0.1 * sin(_t * 9.0)))
	else:
		lights.emit(Color.BLACK, 0.0)
