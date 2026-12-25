class_name KittenFace
extends MeshInstance3D
## What the kitten shows in the dark of its jug: thin white lines, never a living face. Drawn cell by cell in tools/cats/faces.py.

const FACES := ["looks", "blinks", "happy", "drowsy", "asleep", "hunts", "begs", "eats", "snubs"]
const BEAT := {looks = 1.7, begs = 0.55, eats = 0.17, drowsy = 1.4}              # how long one of its two moments lasts
const DIM := {asleep = 0.42, drowsy = 0.8}
const WIDE := 0.060

var shown := "looks"
var bright := 1.0
var _m := ShaderMaterial.new()
var _t := 0.0
var _blink := 2.0


func _init() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(WIDE, WIDE)
	mesh = q
	var t: Texture2D = load("res://assets/cat/faces.png")
	_m.shader = preload("res://travelers/face.gdshader")
	_m.set_shader_parameter("faces", t)
	_m.set_shader_parameter("sheet", Vector2(2, FACES.size()))
	_m.set_shader_parameter("cells", t.get_size() / Vector2(2, FACES.size()))
	_m.set_shader_parameter("lit", 1.0)
	material_override = _m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func say(what: String) -> void:
	if what != shown:
		shown = what
		_t = 0.0


func _process(dt: float) -> void:
	_t += dt
	_blink -= dt
	var now := shown
	if _blink < 0.0:
		if _blink < -0.13:
			_blink = randf_range(1.6, 5.5)
		elif shown in ["looks", "begs", "hunts"]:
			now = "blinks"
	var beat: float = BEAT.get(now, 1.0)
	_m.set_shader_parameter("which", Vector2(int(_t / beat) % 2 if now in BEAT else 0, FACES.find(now)))
	bright = move_toward(bright, DIM.get(shown, 1.0), dt * 1.5)
	_m.set_shader_parameter("power", bright)
