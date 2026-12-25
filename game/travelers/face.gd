class_name Face
extends MeshInstance3D
## What a traveler thinks: thin white lines of light in the dark of the hood. Dark when there is nothing to say.

const FACES := ["waiting", "delighted", "unsure", "disgusted", "hot", "salty", "pleased", "hard", "burnt", "asleep", "sour", "spicy", "bitter", "bland", "muddled"]
const GLOW := Color(0.95, 0.93, 0.88)
## how long one of its two moments lasts, seconds
const BEAT := {waiting = 0.7, delighted = 0.24, unsure = 0.8, disgusted = 0.32, hot = 0.16, salty = 0.45, pleased = 0.55, hard = 0.30, burnt = 0.42, asleep = 1.4,
	sour = 0.36, spicy = 0.24, bitter = 0.60, bland = 1.3, muddled = 0.40}
## a sheet that has only the first six shows these instead
const NEAREST := {pleased = "delighted", hard = "disgusted", burnt = "disgusted", asleep = "waiting", sour = "salty", spicy = "hot", bitter = "disgusted", bland = "unsure", muddled = "unsure"}
const CELLS := 22                                     # one picture with its dark rim

signal lights(colour: Color, strength: float)        # for the rim of the hood and whatever else it shines on

var shown := ""
var _m := ShaderMaterial.new()
var _rows := FACES.size()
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


## One face as a flat picture, white on nothing, for a card or a book: `moment` 0 or 1, change it every BEAT[what] seconds.
## In the world it is easier to use a Face: add_child(Face.new()), wide(metres), say("sour")
static func picture(what: String, moment := 0) -> ImageTexture:
	var k := "%s%d" % [what, moment]
	if not _flat.has(k):
		var all: Image = (load("res://assets/travelers/faces.png") as Texture2D).get_image()
		if all.is_compressed():
			all.decompress()
		var one := Image.create(CELLS, CELLS, false, Image.FORMAT_RGBA8)
		for y in CELLS:
			for x in CELLS:
				one.set_pixel(x, y, Color(1, 1, 1, float(all.get_pixel(moment * CELLS + x, FACES.find(what) * CELLS + y).r > 0.5)))
		_flat[k] = ImageTexture.create_from_image(one)
	return _flat[k]


static var _flat := {}


## another sheet of the same kind: two moments side by side, the FACES below each other
func draw(sheet: String) -> void:
	var t: Texture2D = load("res://assets/travelers/%s.png" % sheet)
	_m.set_shader_parameter("faces", t)
	_rows = roundi(t.get_height() / (t.get_width() * 0.5))
	_m.set_shader_parameter("cells", t.get_size() / Vector2(2, _rows))
	_m.set_shader_parameter("sheet", Vector2(2, _rows))


func _row(what: String) -> int:
	var i := FACES.find(what)
	return i if i < _rows else FACES.find(NEAREST.get(what, "unsure"))


func wide(metres: float) -> void:
	(mesh as QuadMesh).size = Vector2(metres, metres)


func say(what: String) -> void:
	if what == shown:
		return
	if what:
		_m.set_shader_parameter("which", Vector2(0, _row(what)))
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
		_m.set_shader_parameter("which", Vector2(int(_t / BEAT[shown]) % 2, _row(shown)))
	_m.set_shader_parameter("lit", _lit)
	if shown:
		lights.emit(GLOW, _lit * (0.9 + 0.1 * sin(_t * 9.0)))
	else:
		lights.emit(Color.BLACK, 0.0)
