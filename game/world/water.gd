class_name Water
extends MeshInstance3D
## The stream behind the cart and its pool, where cooks fetch water. In the group "water".
## It never changes its height, so every device knows it without a message.

const RINGS := 8
const LASTS := 2.6
var _rings: Array[Vector4] = []                              # x, z, age, strength
var _next := 0
var _m := ShaderMaterial.new()


func dress(night: Night, plain: bool) -> void:
	name = "Water"
	add_to_group("water")
	for i in RINGS:
		_rings.append(Vector4(0, 0, LASTS, 0))
	_m.shader = preload("res://look/stream.gdshader")
	_m.set_shader_parameter("bed", load("res://assets/scans/stone.png"))
	_m.set_shader_parameter("grit", load("res://assets/scans/moss.png"))
	_m.set_shader_parameter("mist", Night.dial(Night.AIR))
	_m.set_shader_parameter("evening", Night.dial(Clearing.EVENING_LIGHT))
	_m.set_shader_parameter("lamps", PackedVector3Array(Clearing.LANTERNS))
	_m.set_shader_parameter("rings", PackedVector4Array(_rings))
	_m.set_shader_parameter("plain", 1.0 if plain else 0.0)
	var pond: Dictionary = Clearing.camp().pond
	var box := Rect2(pond.outline[0][0], pond.outline[0][1], 0, 0)
	for p: Array in pond.outline:
		box = box.expand(Vector2(p[0], p[1]))
	_m.set_shader_parameter("pond_level", pond.level)
	_m.set_shader_parameter("pond", Vector4(box.get_center().x, box.get_center().y, box.size.x / 2 + 2.0, box.size.y / 2 + 2.0))
	_m.set_shader_parameter("shore", _shore(box.grow(2.0)))
	material_override = _m
	night.lit(_m)
	var run := AudioStreamPlayer3D.new()                     # one real recording that goes round, loudest at the little fall
	var s: AudioStreamOggVorbis = load("res://assets/place/stream.ogg").duplicate()
	s.loop = true
	run.stream = s
	run.volume_db = -4.0
	run.unit_size = 2.5
	run.max_distance = 18.0
	run.position = Clearing._v(Clearing.camp().water.fall)
	run.autoplay = Sfx.on
	add_child(run)
	set_process(false)


## the trees that stand round the pond, by direction: near ones dark, far ones as pale as the mist has them
static func _shore(box: Rect2) -> ImageTexture:
	var i := Image.create(1024, 1, false, Image.FORMAT_R8)
	for t: Array in Clearing.camp().trees:
		var d := (Vector2(t[1], t[3]) - box.get_center()) / (box.size / 2)
		if d.length() > 1.5 or d.length() < 0.8:                 # and not the one on the island
			continue
		var dark := clampf(1.1 - (d.length() - 1.0) * 1.6, 0.0, 1.0)
		var half := int(1024 * 0.42 * float(t[5]) / (TAU * (Vector2(t[1], t[3]) - box.get_center()).length()))
		for k in range(-half, half + 1):
			var x := posmod(int(d.angle() / TAU * 1024) + k, 1024)
			i.set_pixel(x, 0, Color(maxf(i.get_pixel(x, 0).r, dark), 0, 0))
	return ImageTexture.create_from_image(i)


## how high the surface stands at this place in the world, -INF where it is dry
func water_at(p: Vector3) -> float:
	return Clearing.water_at(Vector2(p.x, p.z))


## something went in, moved or came out: rings run from there. strength 0 to 1
func touched(p: Vector3, strength: float) -> void:
	if water_at(p) == -INF:
		return
	_rings[_next] = Vector4(p.x, p.z, 0.0, clampf(strength, 0.0, 1.0))
	_next = (_next + 1) % RINGS
	set_process(true)


func _process(delta: float) -> void:
	var going := false
	for i in RINGS:
		_rings[i].z = minf(_rings[i].z + delta, LASTS)
		going = going or _rings[i].z < LASTS
	_m.set_shader_parameter("rings", PackedVector4Array(_rings))
	set_process(going)
