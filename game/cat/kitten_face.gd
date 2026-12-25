class_name KittenFace
extends MeshInstance3D
## What the kitten shows in the dark inside its fur: thin white lines, never a living face. Drawn cell by cell in tools/cats/faces.py.

const FACES := ["looks", "blinks", "happy", "drowsy", "asleep", "hunts", "begs", "eats", "snubs"]
const BEAT := {looks = 1.7, begs = 0.55, eats = 0.17, drowsy = 1.4}              # how long one of its two moments lasts
const DIM := {asleep = 0.42, drowsy = 0.8}

var shown := "looks"
var bright := 1.0
var _m := ShaderMaterial.new()
var _t := 0.0
var _blink := 2.0


## `wide`: metres across. `round`: how fast it falls back beside the middle, for a face that lies on something round (metres = round x distance^2)
func _init(wide: float, round_ := 0.0) -> void:
	var st := SurfaceTool.new()
	var n := 6 if round_ > 0.0 else 1
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in n + 1:
		for x in n + 1:
			var p := (Vector2(x, y) / n - Vector2(0.5, 0.5)) * wide
			st.set_uv(Vector2(float(x) / n, 1.0 - float(y) / n))
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(p.x, p.y, -round_ * p.length_squared()))
	for y in n:
		for x in n:
			var a := y * (n + 1) + x
			for i: int in [a, a + n + 1, a + 1, a + 1, a + n + 1, a + n + 2]:
				st.add_index(i)
	mesh = st.commit()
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
