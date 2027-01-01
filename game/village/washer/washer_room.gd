class_name WasherRoom
extends Node3D
## The washer's house from the inner wall face inwards, with everything that moves in it: the drum the water wheel turns, boiling water, steam, drops, hoods on
## their lines. `WasherRoom.make()` gives it in the frame of the house: zero on the floor in the middle, +z out of the front door. Shape and light come from
## tools/shops/room_washer.py. Everybody sees the same, because all of it goes by the clock and nothing has to be sent.

const DIR := "res://village/washer/"
const TURNS := 0.62                                          # how fast wheel and drum go round, in radians a second
const LIFTED := 1.95                                         # how far round a wet hood is carried before it falls back
const FALLS := 0.62                                          # seconds
static var _kept := {}
static var _about := {}
var about := {}
var paint := ShaderMaterial.new()
var cloth := ShaderMaterial.new()
var wet := ShaderMaterial.new()
var steam := ShaderMaterial.new()
var drops := ShaderMaterial.new()
var flames := ShaderMaterial.new()
var _drum: Node3D
var _lumps: Array[Node3D] = []
var fell: Array[Vector3] = []                                # where a hood has just dropped into the water; whoever makes the sound empties it
var _was := PackedFloat32Array()
var t := -1.0                                                # seconds; washer.gd sets it, so that wheel and drum are on one axle


static func info() -> Dictionary:
	if _about.is_empty():
		_about = JSON.parse_string(FileAccess.get_file_as_string(DIR + "inside.json"))
	return _about


static func make() -> WasherRoom:
	var r := WasherRoom.new()
	r.name = "Inside_washer"
	r._build()
	return r


static func forget() -> void:
	_kept.clear()


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## daylight, haze and hour, once, by whoever hangs it into the world
func lit(night: Night, spot := {}) -> void:
	for m: ShaderMaterial in [paint, cloth, wet, steam, drops]:
		night.lit(m, spot)


## how strongly lamps burn, and how much of the day comes in through doors and window
func hour(lamps: float, open := 1.0) -> void:
	for m: ShaderMaterial in [paint, cloth, wet, steam]:
		m.set_shader_parameter("lamps", lamps)
		m.set_shader_parameter("open", open)


func _build() -> void:
	about = info()
	if _kept.is_empty():
		var n: Node = (load(DIR + "inside.glb") as PackedScene).instantiate()
		for c in n.find_children("*", "MeshInstance3D", true, false):
			_kept[String(c.name)] = c.mesh
		n.free()
	var grit: Texture2D = load("res://assets/scans/moss.png")
	var tiles: Texture = load(DIR + "tiles.png")
	paint.shader = preload("res://shops/room.gdshader")
	paint.set_shader_parameter("gleam", 1.0)
	cloth.shader = preload("res://village/washer/cloth.gdshader")
	wet.shader = preload("res://village/washer/wet.gdshader")
	for m: ShaderMaterial in [paint, cloth, wet]:
		m.set_shader_parameter("tiles", tiles)
	cloth.set_shader_parameter("wind", 0.10)
	wet.set_shader_parameter("grit", grit)
	var at := PackedVector3Array()
	for l: Dictionary in about.lamps:
		if l.kind == "lamp":
			at.append(_v(l.at))
	wet.set_shader_parameter("lanterns", at)
	_skin(self, "Room", paint)
	_skin(self, "Cloth", cloth).extra_cull_margin = 0.5
	_skin(self, "Water", wet)
	_drum = _skin(self, "Drum", paint)
	_drum.position = _v(about.drum)
	for i in about.lumps.size():
		_lumps.append(_skin(self, "Lump_%d" % i, paint))
	_was.resize(_lumps.size())
	_steam()
	_drip()
	_fire()
	for l: Dictionary in about.lamps:                          # only for hands, figures and what they carry: the room has its own light
		var o := OmniLight3D.new()
		o.light_color = Color("ffd9ac") if l.kind == "lamp" else Color("ffad6b")
		o.light_energy = 0.52 * l.power
		o.omni_range = 4.5
		o.omni_attenuation = 1.3
		o.position = _v(l.at)
		o.light_cull_mask = 1
		add_child(o)
	_turn(0.0)


func _skin(to: Node3D, part: String, look: ShaderMaterial) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = part
	m.mesh = _kept.get(part + "_Weak", _kept[part]) if Village.weak else _kept[part]      # as Village.shape does it
	m.material_override = look
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = 2
	to.add_child(m)
	return m


static func cards(called: String, look: ShaderMaterial, all: Array, box: AABB) -> MultiMeshInstance3D:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = QuadMesh.new()
	m.instance_count = all.size()
	for i in all.size():
		m.set_instance_transform(i, all[i][0] if all[i][0] is Transform3D else Transform3D(Basis(), all[i][0]))
		m.set_instance_custom_data(i, all[i][1])
	var n := MultiMeshInstance3D.new()
	n.name = called
	n.multimesh = m
	n.material_override = look
	n.custom_aabb = box
	n.layers = 2
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _steam() -> void:
	var all := []
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for one: Array in [["boil", 13, 0.62, 0.95, 0.55], ["tub", 5, 0.45, 0.42, 0.35], ["vat_0", 2, 0.22, 0.30, 0.20], ["vat_1", 2, 0.22, 0.30, 0.20], ["vat_2", 2, 0.22, 0.30, 0.20]]:
		var at := _v(about.marks[one[0]][0])
		for k: int in one[1]:
			var off: Vector2 = Vector2.from_angle(r.randf() * TAU) * one[2] * sqrt(r.randf())
			all.append([at + Vector3(off.x, 0.05, off.y), Color(fposmod(float(k) / one[1] + r.randf() * 0.06, 1.0), one[4], one[3], r.randf_range(0.4, 1.0))])
	steam.shader = preload("res://village/washer/steam.gdshader")
	steam.set_shader_parameter("grit", load("res://assets/scans/ash.png"))
	steam.render_priority = 118
	add_child(cards("Steam", steam, all, AABB(Vector3(-4.4, 0, -3.4), Vector3(8.8, 6.5, 6.8))))


func _drip() -> void:
	var all := [[_v(about.marks.tip[0]), Color(0.0, 3.4, about.marks.tip[0][1] - about.marks.drip[0][1])]]
	for k in 3:
		var at := _v(about.marks["vat_%d" % k][0])
		for i in 2:
			all.append([Vector3(at.x + [-0.22, 0.26][i], 1.32, -2.62), Color(0.37 * k + 0.51 * i, 2.7 + 0.9 * k + 1.3 * i, 1.32 - at.y)])
	drops.shader = preload("res://village/washer/drip.gdshader")
	add_child(cards("Drops", drops, all, AABB(Vector3(-4.4, 0, -3.4), Vector3(8.8, 5, 6.8))))


func _fire() -> void:
	var at := _v(about.marks.embers[0])
	var all := []
	for k in 4:
		var b := Basis.from_scale(Vector3([0.42, 0.30, 0.36, 0.26][k], [0.42, 0.34, 0.30, 0.38][k], 1.0))
		all.append([Transform3D(b, at + Vector3([0.0, 0.14, -0.10, -0.12][k], -0.05, [0.0, -0.10, 0.12, -0.06][k])), Color(0.9 - 0.08 * k, 0.13 + 0.27 * k, 0.0)])
	flames.shader = preload("res://fire/flame.gdshader")
	flames.set_shader_parameter("grit", load("res://assets/scans/stone.png"))
	add_child(cards("Flames", flames, all, AABB(at - Vector3.ONE * 0.5, Vector3.ONE)))


func _process(_dt: float) -> void:
	if is_visible_in_tree():
		var s := t if t >= 0.0 else Time.get_ticks_msec() * 0.001
		_turn(s)
		paint.set_shader_parameter("embers", 0.88 + 0.10 * sin(s * 7.3) * sin(s * 3.1) + 0.06 * sin(s * 13.7))


## the drum turns, and each hood in it is carried up its side until it slips and falls back into the water
func _turn(now: float) -> void:
	_drum.rotation.x = now * TURNS
	var one := LIFTED / TURNS + FALLS
	for i in _lumps.size():
		var home := _v(about.lumps[i])
		var s := fposmod(now + i * one * 0.37 + i, one)
		var lift := LIFTED / TURNS
		var from := -0.35
		var a := from + minf(s, lift) * TURNS
		var r := 0.41
		var up := Vector3(home.x, about.drum[1] - cos(a) * r, about.drum[2] - sin(a) * r)
		var turn := a
		if s > lift:
			var k := (s - lift) / FALLS
			var b := from
			var low := Vector3(home.x, about.drum[1] - cos(b) * r, about.drum[2] - sin(b) * r)
			up = Vector3(home.x, lerpf(up.y, low.y, k * k), lerpf(up.z, low.z, k))
			turn = lerpf(a, b + 0.4, k)
		if s < _was[i] and fell.size() < 4:
			fell.append(up)
		_was[i] = s
		_lumps[i].position = up
		_lumps[i].rotation = Vector3(turn, 0.4 * i, 0.0)
