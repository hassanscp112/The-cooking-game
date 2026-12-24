class_name Face
extends MeshInstance3D
## What a traveler thinks: thin white lines of light in the dark of the hood. Dark when there is nothing to say.

const FACES := ["waiting", "delighted", "unsure", "disgusted", "hot", "salty"]
const GLOW := Color(0.95, 0.93, 0.88)
const BEAT := {waiting = 0.7, delighted = 0.24, unsure = 0.8, disgusted = 0.32, hot = 0.16, salty = 0.45}

signal lights(colour: Color, strength: float)        # for the rim of the hood and whatever else it shines on

var shown := ""
var names := FACES                                   # what is on the sheet, from top to bottom,
var beat := BEAT                                     # and how long one moment of each lasts
var _m := ShaderMaterial.new()
var _lit := 0.0
var _want := 0.0
var _t := 0.0


func _init() -> void:
	mesh = QuadMesh.new()
	_m.shader = preload("res://travelers/face.gdshader")
	draw("faces")
	material_override = _m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## another sheet of the same kind: two moments side by side, the faces (`names`) below each other
func draw(sheet: String) -> void:
	var t: Texture2D = load("res://assets/travelers/%s.png" % sheet if not sheet.begins_with("res://") else sheet)
	_m.set_shader_parameter("faces", t)
	_m.set_shader_parameter("sheet", Vector2(2, names.size()))
	_m.set_shader_parameter("cells", t.get_size() / Vector2(2, names.size()))


func wide(metres: float) -> void:
	(mesh as QuadMesh).size = Vector2(metres, metres)


func say(what: String) -> void:
	if what == shown:
		return
	if what:
		_m.set_shader_parameter("which", Vector2(0, names.find(what)))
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
		_m.set_shader_parameter("which", Vector2(int(_t / beat[shown]) % 2, names.find(shown)))
	_m.set_shader_parameter("lit", _lit)
	if shown:
		lights.emit(GLOW, _lit * (0.9 + 0.1 * sin(_t * 9.0)))
	else:
		lights.emit(Color.BLACK, 0.0)
