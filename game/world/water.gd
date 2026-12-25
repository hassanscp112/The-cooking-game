class_name Water
extends MeshInstance3D
## The stream behind the cart and its pool, where cooks fetch water. In the group "water".
## It never changes its height, so every device knows it without a message.

const RINGS := 8
const LASTS := 2.6
var _rings: Array[Vector4] = []                              # x, z, age, strength
var _next := 0
var _m := ShaderMaterial.new()
var pond := ShaderMaterial.new()                             # what the pond wears, see look/pond.gdshader
var mirror := Mirror.new()
var _mist: Array[MeshInstance3D] = []


func dress(night: Night, plain: bool) -> void:
	name = "Water"
	add_to_group("water")
	for i in RINGS:
		_rings.append(Vector4(0, 0, LASTS, 0))
	_m.shader = preload("res://look/stream.gdshader")
	_m.set_shader_parameter("bed", load("res://assets/scans/stone.png"))
	_m.set_shader_parameter("grit", load("res://assets/scans/moss.png"))
	_m.set_shader_parameter("lamps", PackedVector3Array(Clearing.LANTERNS))
	_m.set_shader_parameter("rings", PackedVector4Array(_rings))
	_m.set_shader_parameter("plain", 1.0 if plain else 0.0)
	material_override = _m
	night.lit(_m)
	_pond(night, plain)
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


func _pond(night: Night, plain: bool) -> void:
	var d: Dictionary = Clearing.camp().pond
	pond.shader = preload("res://look/pond.gdshader")
	for part: Array in [["map", "place/pond"], ["earth", "scans/path"], ["mud", "scans/mud"], ["weed", "scans/moss"], ["stone", "scans/stone"], ["grit", "scans/moss"]]:
		pond.set_shader_parameter(part[0], load("res://assets/%s.png" % part[1]))
	pond.set_shader_parameter("map_at", Vector4(d.map[0], d.map[1], d.map[2], d.map[3]))
	pond.set_shader_parameter("rings", PackedVector4Array(_rings))
	pond.set_shader_parameter("plain", 1.0 if plain else 0.0)
	night.lit(pond)
	mirror.hang(d, pond)
	add_child(mirror)


## the mist on the pond, two sheets a little above it
func mist(night: Night, skin: Mesh) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for i in 2:
		var m := ShaderMaterial.new()
		m.shader = preload("res://look/mist.gdshader")
		m.render_priority = 3 + i                              # over the shadows of the fish
		for k: String in ["map", "map_at", "grit"]:
			m.set_shader_parameter(k, pond.get_shader_parameter(k))
		m.set_shader_parameter("way", [1.0, -0.7][i])
		night.lit(m)
		var n := MeshInstance3D.new()
		n.name = "Pond_Mist_%d" % i
		n.mesh = skin
		n.material_override = m
		n.position.y = [0.16, 0.42][i]
		_mist.append(n)
		out.append(n)
	return out


## on a clear hour there is none, and nothing is drawn
func clear_up(much: float) -> void:
	for n in _mist:
		n.visible = much > 0.085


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
	pond.set_shader_parameter("rings", PackedVector4Array(_rings))
	set_process(going)
