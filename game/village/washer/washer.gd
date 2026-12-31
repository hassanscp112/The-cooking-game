extends Node3D
## What moves in and round the washer's house (village.gd hangs it up, its zero is the middle of the floor): the wash room itself, only while somebody is near a
## door, the water wheel, hoods and sheets on the lines, steam out of the roof, drops. Nothing of it has to be sent. Shapes: tools/shops/washer_yard.py, room_washer.py

const DIR := "res://village/washer/"
const NEAR := 12.0                                           # metres from a door: so near one sees the room
const ACROSS := 22.0                                         # and from the wide wash window, which looks over the street
const NEAR_YARD := 17.0                                      # from the middle of the washing outside: its folds and hems
const DOORS: Array[Vector3] = [Vector3(2.2, 1.4, 3.6), Vector3(-2.15, 1.5, 3.6), Vector3(1.7, 1.4, -3.6)]
const HALF := Vector3(4.4, 6.0, 3.4)
const OUT_OF := Vector3(0.0, 6.35, -1.05)                    # the hole in the ridge
var about := {}
var room: WasherRoom
var _wheel: MeshInstance3D
var _yard := ShaderMaterial.new()
var _wood := ShaderMaterial.new()
var _puffs := ShaderMaterial.new()
var _drops := ShaderMaterial.new()
var _plug: Node3D
var _drop := 0.0
var _look := 0.0


func _ready() -> void:
	name = "Washer"
	Sfx.learn(DIR + "sound/")
	room = WasherRoom.make()
	room.visible = false
	room.t = 0.0
	add_child(room)
	var n: Node = (load(DIR + "yard.glb") as PackedScene).instantiate()
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "yard.json"))
	var tiles: Texture = load(DIR + "tiles.png")
	for m: ShaderMaterial in [_yard, _wood]:
		m.shader = preload("res://village/washer/outdoor.gdshader")
		m.set_shader_parameter("tiles", tiles)
	_yard.set_shader_parameter("thin", 1.0)
	_wood.set_shader_parameter("wind", 0.0)
	for c: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if c.name == "Yard_Near" and Village.weak:
			continue
		var one := MeshInstance3D.new()
		one.name = c.name
		one.mesh = c.mesh
		one.material_override = _wood if c.name == "Wheel" else _yard
		one.extra_cull_margin = 0.6
		one.visibility_range_end = 50.0 if Village.weak else 110.0                      # said here, so that the village doesn't hide it sooner
		if c.name == "Yard_Near":                               # folds and hems, for whoever stands before them; measured from the middle of the washing
			one.visibility_range_end = NEAR_YARD
		elif c.name == "Yard" and not Village.weak:
			one.visibility_range_begin = NEAR_YARD
		add_child(one)
		if c.name == "Wheel":
			_wheel = one
			one.position = Vector3(info.wheel.x, info.wheel.y, info.wheel.z)
	n.free()
	_steam()
	_drip()


func lit(night: Night) -> void:
	room.lit(night, Village.SPOT)
	for m: ShaderMaterial in [_yard, _wood, _puffs, _drops]:
		night.lit(m, Village.SPOT)
	if get_parent() is Village:
		_plug = get_parent()._plugs.get("washer")
	room.steam.set_shader_parameter("way_out", global_transform * OUT_OF)


func _steam() -> void:
	var all := []
	var r := RandomNumberGenerator.new()
	r.seed = 8
	for k in 11:
		all.append([OUT_OF + Vector3(r.randf_range(-0.35, 0.35), 0.45, r.randf_range(-0.8, 0.8)), Color(k / 11.0 + r.randf() * 0.05, 0.44, r.randf_range(0.75, 1.15), 1.0)])
	_puffs.shader = preload("res://village/washer/steam.gdshader")
	_puffs.set_shader_parameter("grit", load("res://assets/scans/ash.png"))
	var n := WasherRoom.cards("Puffs", _puffs, all, AABB(OUT_OF - Vector3(4, 1, 4), Vector3(8, 7, 8)))
	n.visibility_range_end = 90.0
	add_child(n)


func _drip() -> void:
	var all := [[Vector3(-1.45, 1.88, -5.98), Color(0.0, 2.9, 2.03)], [Vector3(-1.39, 1.90, -5.95), Color(0.4, 4.7, 2.05)]]      # the wrung end of the roof, over its bucket
	for k in 5:                                              # what the jars lose on their way up
		all.append([Vector3(-5.42 - 0.08 * (k % 2), 0.55 + 0.42 * k, 1.75 - sqrt(maxf(1.44 - pow(0.42 * k - 0.55, 2.0), 0.02))), Color(0.21 * k, 1.1 + 0.13 * k, 0.80 + 0.42 * k)])
	all.append([Vector3(-4.24, 1.46, 5.02), Color(0.3, 1.3, 1.2)])
	_drops.shader = preload("res://village/washer/drip.gdshader")
	var n := WasherRoom.cards("Drips", _drops, all, AABB(Vector3(-6, -1, -7), Vector3(8, 5, 13)))
	n.visibility_range_end = 16.0
	add_child(n)


func _process(dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var at := global_transform.affine_inverse() * eye.global_position
	var far := at.distance_to(Vector3(0, 1.5, 0))
	room.t = fposmod(room.t + dt, 3600.0)
	if far < 120.0:
		_wheel.rotation.x = room.t * WasherRoom.TURNS
	_look -= dt
	if _look <= 0.0:
		_look = 0.2
		var near := absf(at.x) < HALF.x and absf(at.z) < HALF.z and at.y < HALF.y
		for d in DOORS:
			near = near or at.distance_to(d) < (ACROSS if d == DOORS[1] and at.z > d.z else NEAR) * (0.45 if Village.weak else 1.0) + (1.5 if room.visible else 0.0)
		room.visible = near
		if _plug:                                               # a grey sheet behind the window while nobody is near enough to see the room
			_plug.visible = not near
		var h := Day.hour
		var dark := 1.0 - smoothstep(5.5, 7.5, h) * (1.0 - smoothstep(16.5, 19.0, h))
		room.hour(lerpf(0.45, 1.0, dark), 1.0)
	if far < 20.0:
		_heard(at, far, dt)


func _heard(at: Vector3, far: float, dt: float) -> void:
	var inside := absf(at.x) < HALF.x and absf(at.z) < HALF.z
	Sfx.hold("washer_wheel", "washer_wheel", global_transform * Vector3(-5.2, 1.1, 1.75), 0.26 if inside else 0.40, 1.5)
	Sfx.hold("washer_spring", "village_trickle", global_transform * (Vector3(-3.8, 0.9, 1.2) if inside else Vector3(-4.3, 0.6, 4.9)), 0.38, 1.4)
	if far > 12.0:
		return
	Sfx.hold("washer_boil", "washer_boil", global_transform * WasherRoom._v(room.about.marks.boil[0]), 0.50 if inside else 0.16, 1.2)
	Sfx.hold("washer_fire", "oven_fire", global_transform * WasherRoom._v(room.about.marks.embers[0]), 0.34 if inside else 0.08, 1.0)
	for fell: Vector3 in room.fell:                            # the same hood the eye sees falling
		Sfx.play("washer_slap", global_transform * fell, 0.42 if inside else 0.20, 0.9)
	room.fell.clear()
	_drop -= dt
	if _drop < 0.0 and inside:
		_drop = randf_range(1.2, 4.0)
		Sfx.play("washer_drop", global_transform * WasherRoom._v(room.about.marks.drip[0]), 0.22)
