extends Node3D
## The open sea: water to all sides, the wind over it and what comes with the wind.
##   land.own.wind = 18.0           metres a second: 3 calm, 8 fresh, 14 rough, 20 a gale, 27 a storm. The sky goes with it
##   land.own.from = 250.0          out of which direction

const FLEET := 9
const FIELD := 11000.0
var land: Land
var sea: OpenSea
var wind := 7.0:
	set(v):
		wind = v
		sea.waves.wind = v
var from := 250.0:
	set(v):
		from = v
		sea.waves.from = v
var grey := -1.0                                             # how closed the sky is, 0 to 1. Below 0: as the wind wants it
var raining := -1.0                                          # 0 to 1. Below 0: as the wind wants it
var boat: Floater
var lit := 0.0                                               # the boat's lamp, by itself when it gets dark
var sounds := false:                                          # real recordings: lands/water/sound/SOURCES.md
	set(v):
		sounds = v
		for n: AudioStreamPlayer in _voices.values():
			n.playing = v
var _voices := {}
var _shapes := {}
var _drops: MeshInstance3D
var _spume: MultiMeshInstance3D
var _lamp: Node3D
var _log: Floater
var _whale: MeshInstance3D
var _deep: MeshInstance3D                                    # the same whale, as one sees it through the water
var _breath: MeshInstance3D
var _dive := {t = 40.0, at = Vector2(60, -70), way = 0.6, round = 0}
var _night := 0.0
var _now := {}
var _deck: ShaderMaterial
var _tower: ShaderMaterial
var _rain: ShaderMaterial
var _roof: ShaderMaterial
var _flown := Vector2.ZERO
var _ships: MultiMesh
var _fleet := []
var _wait := 0.0
var _gone := 0.0


func _init(of: Land) -> void:
	land = of
	name = "own"
	sea = OpenSea.new(land)
	wind = 7.0
	from = 250.0


func _ready() -> void:
	add_child(sea)
	sea.waves.settle()
	_clouds()
	_air()
	_floats()
	_alive()
	_speak()


func closed() -> float:
	return grey if grey >= 0.0 else smoothstep(11.0, 21.0, float(sea.waves.now.wind))


func _speak() -> void:
	for n: String in ["swell", "surge", "wind", "howl", "bow", "creak"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://lands/water/sound/%s.ogg" % n).duplicate()
		(p.stream as AudioStreamOggVorbis).loop = true
		p.volume_db = -80.0
		add_child(p)
		_voices[n] = p
		p.playing = sounds


## how loud each is. Nothing jumps: all of it goes with the wind the sea has answered to
func _sounds() -> void:
	var u: float = sea.waves.now.wind
	var crest := clampf(sea.waves.breaking(boat.still), 0.0, 1.4)      # louder when one falls over close by
	var knocks := clampf(boat._vl.length() * 1.6, 0.0, 1.0)
	var loud := {
		swell = 0.55 * (1.0 - 0.7 * smoothstep(8.0, 16.0, u)),
		surge = smoothstep(6.0, 20.0, u) * (0.35 + 0.35 * crest),
		wind = 0.10 + 0.75 * smoothstep(4.0, 20.0, u),
		howl = 0.55 * smoothstep(15.0, 26.0, u),
		bow = 0.10 + 0.75 * smoothstep(0.2, 4.0, absf(boat.going)),
		creak = 0.05 + 0.30 * knocks,
	}
	for n: String in loud:
		_voices[n].volume_db = lerpf(_voices[n].volume_db, linear_to_db(maxf(loud[n], 0.0005)), 0.06)


func wet() -> float:
	return raining if raining >= 0.0 else smoothstep(17.0, 25.0, float(sea.waves.now.wind)) * 0.85


## a mesh that a shader lays out by itself, all round the eye
func _put(mesh: Mesh, paint: String, when: int) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	(mesh as ArrayMesh).custom_aabb = AABB(Vector3(-6000, -400, -6000), Vector3(12000, 3600, 12000))
	n.mesh = mesh
	n.material_override = land.mat(paint)
	n.material_override.render_priority = when
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	add_child(n)
	return n


static func _cards(many: int, luck: int) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = luck
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var l := PackedVector2Array()
	var t := PackedInt32Array()
	for i in many:
		var p := Vector3(g.randf(), g.randf(), g.randf())
		var q := Vector2(g.randf(), float(i) / many)
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(p)
			uv.append(c)
			l.append(q)
		for k: int in [0, 1, 2, 0, 2, 3]:
			t.append(i * 4 + k)
	return _mesh(v, uv, l, t)


static func _mesh(v: PackedVector3Array, uv: PackedVector2Array, l: PackedVector2Array, t: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = l
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## spray off the crests, and rain
func _air() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 9
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	(mm.mesh as QuadMesh).size = Vector2(2, 2)
	mm.instance_count = 2600
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(g.randf(), g.randf(), g.randf(), 0.0))
	mm.custom_aabb = AABB(Vector3(-6000, -400, -6000), Vector3(12000, 3600, 12000))
	_spume = MultiMeshInstance3D.new()
	_spume.multimesh = mm
	_spume.material_override = land.mat("spume")
	_spume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spume.layers = 2
	add_child(_spume)
	land.mat("spume").set_shader_parameter("sheet", load(land.path("spray.png")))
	land.mat("spume").render_priority = 2
	sea.waves.feed(land.mat("spume"))
	_drops = _put(_cards(1500, 3), "downpour", 3)
	sea.waves.feed(land.mat("downpour"))


func _mesh_of(what: String, paint: String) -> MeshInstance3D:
	if not _shapes:
		var k: Node = (load(land.path("kinds.glb")) as PackedScene).instantiate()
		for n in k.get_children():
			if n is MeshInstance3D:
				_shapes[String(n.name)] = n.mesh
		k.free()
	var n := MeshInstance3D.new()
	n.mesh = _shapes[what]
	n.material_override = land.mat(paint)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	return n


func _floats() -> void:
	var m := land.mat("boat")
	m.set_shader_parameter("stuff", load("res://assets/scans/wood.png"))
	m.set_shader_parameter("second", load("res://assets/scans/rope.png"))
	m.set_shader_parameter("weeds", load("res://assets/scans/moss.png"))
	boat = Floater.new(sea, 6.4, 1.9)
	boat.name = "boat"
	boat.sinks = -0.27
	boat.still = Vector2(6, -9)
	boat.yaw = 0.7
	boat.hull = Transform3D(Basis.from_scale(Vector3(3.2, 0.62, 0.95)), Vector3(0, -0.62, 0))
	boat.add_child(_mesh_of("skiff", "boat"))
	_lamp = Node3D.new()
	_lamp.position = Vector3(-2.54, 1.55, 0.35)
	_lamp.add_child(_mesh_of("lantern", "boat"))
	boat.add_child(_lamp)
	add_child(boat)
	sea.hulls.append(boat)
	var wet_part := _mesh_of("skiff", "hull_below")            # the same boat once more, for what one sees of it through the water
	boat.add_child(wet_part)
	_under("hull_below", "res://assets/scans/wood.png", Vector3(0.80, 0.62, 0.66))
	boat.add_child(_mesh_of("skiff", "mirrored"))            # and once more, upside down in calm water
	_lamp.add_child(_mesh_of("lantern", "mirrored"))
	_under("mirrored", "res://assets/scans/wood.png", Vector3.ONE)
	_log = Floater.new(sea, 5.4, 0.6)
	_log.name = "log"
	_log.sinks = 0.10
	_log.stiff = 5.0
	_log.still = Vector2(-26, -34)
	_log.yaw = 2.1
	_log.add_child(_mesh_of("log", "boat"))
	add_child(_log)


func _under(paint: String, skin: String, tint: Vector3) -> ShaderMaterial:
	var m := land.mat(paint)
	m.render_priority = 5                                    # after the spray, before the ink
	m.set_shader_parameter("stuff", load(skin))
	m.set_shader_parameter("tint", tint)
	_sunk.append(m)
	return m


const FISH := 66
const SHOALS := 3
var _fish: MultiMesh
var _school := []                                            # each: where, which way, its own number
var _sunk: Array[ShaderMaterial] = []
## fish in three shoals. They keep near the boat, closer when its lamp burns, and scatter from a whale or a boat that comes fast
func _shoals() -> void:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var t := PackedInt32Array()
	var thick: Array = [[0.26, 0.004, 0.008], [0.16, 0.036, 0.060], [0.02, 0.046, 0.074], [-0.14, 0.026, 0.042], [-0.24, 0.007, 0.014]]      # along, half as wide, half as high
	for i in thick.size():
		for j in 6:
			var a := TAU * j / 6.0
			v.append(Vector3(thick[i][0], sin(a) * thick[i][2], cos(a) * thick[i][1]))
			nn.append(Vector3(0, sin(a), cos(a)).normalized())
			uv2.append(Vector2.ZERO)
	for i in thick.size() - 1:
		for j in 6:
			var a := i * 6 + j
			var b := i * 6 + (j + 1) % 6
			t.append_array([a, b, a + 6, b, b + 6, a + 6])
	for s: float in [-1.0, 1.0]:                             # the tail stands upright: from above it is only a line
		var k := v.size()
		for p: Vector3 in [Vector3(-0.22, 0, 0), Vector3(-0.35, 0.08, 0), Vector3(-0.31, 0, 0), Vector3(-0.35, -0.08, 0)]:
			v.append(p)
			nn.append(Vector3(0, 0.5, s).normalized())
			uv2.append(Vector2.ZERO)
		t.append_array([k, k + 1, k + 2, k, k + 2, k + 3] if s > 0.0 else [k, k + 2, k + 1, k, k + 3, k + 2])
	for i in 7:                                              # the light it leaves behind at night, lying flat
		for s: float in [-1.0, 1.0]:
			v.append(Vector3(-0.30 - i * 0.15, 0.0, s * 0.045 * (1.0 + i * 0.25)))
			nn.append(Vector3.UP)
			uv2.append(Vector2(0.02 + i / 6.2, 0.0))
	var k := v.size() - 14
	for i in 6:
		var a := k + i * 2
		t.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3, a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = t
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_fish = MultiMesh.new()
	_fish.transform_format = MultiMesh.TRANSFORM_3D
	_fish.use_custom_data = true
	_fish.mesh = mesh
	_fish.instance_count = FISH
	_fish.custom_aabb = AABB(Vector3(-6000, -400, -6000), Vector3(12000, 3600, 12000))
	var g := RandomNumberGenerator.new()
	g.seed = 21
	for i in FISH:
		_fish.set_instance_custom_data(i, Color(g.randf(), g.randf(), g.randf(), 0))
		_school.append([Vector3(1e4, 0, 0), 0.0, g.randf(), g.randf()])
	var n := MultiMeshInstance3D.new()
	n.multimesh = _fish
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # they are moved in every picture already
	n.material_override = _under("fish", "res://assets/scans/ash.png", Vector3(1.5, 1.9, 1.9))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	add_child(n)
	land.mat("fish").set_shader_parameter("wags", 0.07)


func _swim(dt: float) -> void:
	var c := sea.waves.clock
	var home := boat.still
	var fast := smoothstep(1.5, 3.5, absf(boat.going))
	var whale := Vector2(_whale.position.x, _whale.position.z) if _whale.visible or _deep.visible else Vector2.INF
	for i in FISH:
		var f: Array = _school[i]
		var s := i % SHOALS
		var p: Vector2 = Vector2(f[0].x, f[0].z)
		var ring: float = lerpf(7.0 + 5.0 * s, 2.6 + 1.1 * s, lit) * (1.0 + 0.5 * fast)
		var turn: float = (c * 0.17) + s * 2.1 - (f[2] - 0.5) * 1.5
		var goal: Vector2 = home + Vector2.from_angle(turn) * (ring + (f[3] - 0.5) * 2.0) + Vector2(sin(c * 0.11), cos(c * 0.09)) * 1.2
		if p.distance_to(home) > 60.0:                       # out of sight: it is another fish by now
			p = goal
			f[1] = turn + PI * 0.5
		var way: Vector2 = (goal - p).limit_length(2.5)
		if whale != Vector2.INF and p.distance_to(whale) < 9.0:
			way = (p - whale).normalized() * 5.0
		var want: float = way.angle() if way.length() > 0.15 else float(f[1])
		f[1] = f[1] + clampf(wrapf(want - f[1], -PI, PI), -4.0 * dt, 4.0 * dt)
		var v: float = 0.35 + way.length() * 0.9
		p += Vector2.from_angle(f[1]) * v * dt
		var y: float = sea.waves.height(p, 0.0, 14.0) - 0.7 - 1.5 * f[2] - 0.5 * s
		f[0] = Vector3(p.x, y, p.y)
		_fish.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -f[1]).scaled(Vector3.ONE * (0.75 + 0.7 * f[3])), f[0]))


func _alive() -> void:
	var w := PackedVector3Array()
	var uv := PackedVector2Array()
	var l := PackedVector2Array()
	var t := PackedInt32Array()
	var g := RandomNumberGenerator.new()
	g.seed = 5
	for i in 11:                                              # long narrow wings and nothing between them: a body would make a cross
		var q := Vector2((i + g.randf() * 0.7) / 11.0, g.randf())
		for s: float in [-1.0, 1.0]:
			var k := w.size()
			for p: Vector3 in [Vector3(0, 0, 0.14), Vector3(0, 0, -0.12), Vector3(0.24 * s, 0.10, 0.13), Vector3(0.24 * s, 0.10, -0.06), Vector3(0.62 * s, 0.03, -0.12)]:
				w.append(p)
				uv.append(Vector2(absf(p.x) / 0.62, 0))
				l.append(q)
			for j: int in [0, 1, 2, 2, 1, 3, 2, 3, 4]:
				t.append(k + j)
	_put(_mesh(w, uv, l, t), "glider", 1)
	sea.waves.feed(land.mat("glider"))
	_whale = _mesh_of("leviathan", "whale")
	var m := land.mat("whale")
	m.set_shader_parameter("stuff", load("res://assets/scans/ash.png"))
	m.set_shader_parameter("tint", Vector3(0.30, 0.34, 0.38))
	m.set_shader_parameter("paint", Vector3(0.10, 0.11, 0.12))
	m.set_shader_parameter("shines", 1.0)
	_whale.visible = false
	add_child(_whale)
	_deep = _mesh_of("leviathan", "whale_below")
	_deep.visible = false
	add_child(_deep)
	_under("whale_below", "res://assets/scans/ash.png", Vector3(1.9, 1.5, 1.5))
	_shoals()
	_breath = _put(_cards(26, 8), "breath", 2)
	land.mat("breath").set_shader_parameter("sheet", load(land.path("spray.png")))
	sea.waves.feed(land.mat("breath"))


const UP_EACH := 9.0                                          # so long from one breath to the next,
const BREATHS := 4                                            # so many, and then it stays down
const GLIDE := 30.0
func _bends(tail: float, beat: float) -> void:
	land.mat("whale").set_shader_parameter("arch", tail)
	land.mat("whale").set_shader_parameter("beat", beat)
	land.mat("whale").set_shader_parameter("clock", sea.waves.clock)
	land.mat("whale_below").set_shader_parameter("arch", tail)
	land.mat("whale_below").set_shader_parameter("wags", -beat)


## a whale comes up, breathes out, sinks a little, comes again, and after the last breath bends its back high and is gone for two minutes. It comes up somewhere else round the eye
func _swims(dt: float) -> void:
	_dive.t += dt
	var t: float = _dive.t
	if t > UP_EACH * BREATHS + 110.0 or not _dive.has("been"):
		_dive.been = true
		_dive.t = 0.0 if t > UP_EACH * BREATHS + 110.0 else t
		_dive.round += 1
		var c := land.eye()
		if c and _dive.t < 1.0:
			var a := float(_dive.round) * 2.4 + 0.6
			_dive.at = Vector2(c.global_position.x, c.global_position.z) + Vector2.from_angle(a) * 85.0
			_dive.way = a + 1.9
		t = _dive.t
	var ahead := Vector2(cos(_dive.way), sin(_dive.way))
	var glides: float = t - UP_EACH * BREATHS - 14.0          # it has gone down, and some time later it goes by right under the one who was watching
	if glides > 0.0 and glides < GLIDE and sea.waves.now.wind < 16.0:
		if glides - dt <= 0.0 or not _dive.has("by"):
			_dive.by = float(_dive.round) * 1.3 + 0.4
		var w := Vector2.from_angle(_dive.by)
		var q := boat.still + w * (glides / GLIDE - 0.5) * GLIDE * 3.4 + Vector2(-w.y, w.x) * sin(glides * 0.13) * 2.0
		_whale.visible = false
		_deep.visible = true
		var deep := 4.6 + 5.0 * pow(absf(glides / GLIDE - 0.5) * 2.0, 2.0)
		_deep.transform = Transform3D(Basis(Vector3.UP, -_dive.by) * Basis(Vector3.RIGHT, sin(glides * 0.3) * 0.12), Vector3(q.x, sea.waves.height(q, 0.0, 20.0) - deep, q.y))
		_bends(0.0, 0.55)
		return
	var on: bool = t < UP_EACH * BREATHS and not _now.is_empty() and sea.waves.now.wind < 16.0
	_whale.visible = on
	_deep.visible = on
	if not on:
		return
	var n := int(t / UP_EACH)
	var f := fposmod(t, UP_EACH)
	var p: Vector2 = _dive.at + ahead * t * 2.3
	var last := n == BREATHS - 1
	var up := sin(clampf(f / 6.5, 0.0, 1.0) * PI)
	var tip := cos(clampf(f / 6.5, 0.0, 1.0) * PI) * 0.05       # head up first, then down
	var y := sea.waves.height(p, 0.0, 14.0) - 2.0 + up * 2.7
	var tail := 0.0
	if last:                                                 # it bends its back high, goes down head first, and its tail is the last one sees of it
		var g := smoothstep(2.6, 6.2, f)
		tip = lerpf(0.05, -0.62, g)
		y += 0.25 * up - 2.2 * smoothstep(5.4, 8.8, f)
		tail = 3.0 * smoothstep(3.4, 5.6, f)
		y = maxf(y, -12.0)
	_bends(tail, 0.25)
	_whale.transform = Transform3D(Basis(Vector3.UP, -_dive.way) * Basis(Vector3.BACK, tip), Vector3(p.x, y, p.y))
	_deep.transform = _whale.transform
	sea.stir.touch(_whale, p + ahead * 1.5, ahead, 4.2, 1.1, 0.5 * up)
	if f >= 2.3 and _dive.get("breath", -1) != _dive.round * 10 + n:
		_dive.breath = _dive.round * 10 + n
		var hole := p + ahead * 5.2
		land.mat("breath").set_shader_parameter("blows_at", Vector3(hole.x, sea.waves.height(hole, 0.0, 14.0) + 0.5, hole.y))
		land.mat("breath").set_shader_parameter("born", sea.waves.clock)


func _clouds() -> void:
	var none := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	land.sky.set_shader_parameter("puffs", ImageTexture.create_from_image(none))
	_deck = land.mat("deck")
	_deck.set_shader_parameter("fleet", load(land.path("fleet.png")))
	_deck.set_shader_parameter("box", FIELD)
	_deck.render_priority = -98
	_rain = land.mat("rain")
	_rain.render_priority = -97
	var g := RandomNumberGenerator.new()
	g.seed = 5
	for i in FLEET * FLEET:
		var p := (Vector2(i % FLEET, i / FLEET) + Vector2(g.randf_range(0.05, 0.95), g.randf_range(0.05, 0.95))) * FIELD / FLEET
		_fleet.append([Vector3(p.x, g.randf_range(780, 960), p.y), 300.0 + 480.0 * pow(g.randf(), 1.6), Color(fposmod(((i % FLEET) * 3 + (i / FLEET) * 5 + 0.5) / 8.0, 1.0), g.randf(), g.randf(), 0.0)])
	_ships = MultiMesh.new()
	_ships.transform_format = MultiMesh.TRANSFORM_3D
	_ships.use_colors = true
	_ships.use_custom_data = true
	_ships.mesh = QuadMesh.new()
	(_ships.mesh as QuadMesh).size = Vector2(2, 2)
	_ships.instance_count = _fleet.size()
	_ships.custom_aabb = AABB(Vector3(-1e5, -500, -1e5), Vector3(2e5, 3000, 2e5))
	var n := MultiMeshInstance3D.new()
	n.multimesh = _ships
	n.material_override = _deck
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	add_child(n)
	sea.glass.shows(n)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _ships.mesh
	var stand: Array = [[0.02, 0.1, 0.0, 0.30], [0.17, 0.9, 1.0, 0.18], [0.30, 0.4, 0.0, 0.42], [0.46, 0.6, 1.0, 0.22], [0.60, 0.1, 1.0, 0.36], [0.75, 0.9, 0.0, 0.26], [0.88, 0.4, 1.0, 0.15]]      # where (turns), which, which way round, how wide
	mm.instance_count = stand.size()
	for i in stand.size():
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_color(i, Color(stand[i][0], 0, 0))
		mm.set_instance_custom_data(i, Color(stand[i][1], stand[i][2], stand[i][3], 0.3))
	mm.custom_aabb = AABB(Vector3(-1e5, -500, -1e5), Vector3(2e5, 9000, 2e5))
	_tower = land.mat("tower")
	_tower.set_shader_parameter("heaps", load(land.path("towers.png")))
	_tower.render_priority = -99                             # behind the clouds that sail
	var far := MultiMeshInstance3D.new()
	far.multimesh = mm
	far.material_override = _tower
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.layers = 2
	add_child(far)
	sea.glass.shows(far)
	_roof = land.mat("overcast")
	_roof.render_priority = -96
	var r := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	r.mesh = q
	r.material_override = _roof
	r.extra_cull_margin = 16384.0
	r.layers = 2
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(r)
	sea.glass.shows(r)


## the furthest cloud first, or a far one would be drawn over a near one
func _line_up() -> void:
	var c := land.eye()
	if not c:
		return
	var w: Vector4 = _deck.get_shader_parameter("clouds") if _deck.get_shader_parameter("clouds") else Vector4(0, 1, 0, 0)
	var gone := -Vector2(w.z, w.w) / maxf(w.y, 1e-6) - Vector2(c.global_position.x, c.global_position.z)
	var far := []
	for s: Array in _fleet:
		var p := Vector2(s[0].x, s[0].z) + gone
		p = (p / FIELD + Vector2(0.5, 0.5)).posmod(1.0) - Vector2(0.5, 0.5)
		far.append([p.length_squared(), s])
	far.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in far.size():
		var s: Array = far[i][1]
		_ships.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * s[1]), s[0]))
		_ships.set_instance_color(i, Color.WHITE)
		_ships.set_instance_custom_data(i, s[2])


## weather changes the hour's numbers before anything is told about them
func before(now: Dictionary) -> void:
	var dark: float = clampf(now.stars * 1.3, 0.0, 1.0)         # open water at night has the whole sky for a lamp
	now.top *= 1.0 + 0.7 * dark
	now.air *= 1.0 + 0.45 * dark
	now.up *= 1.0 + 0.5 * dark
	var g := closed()
	if g <= 0.0:
		return
	var dull: Vector3 = Vector3.ONE * (now.air as Vector3).dot(Vector3(0.3, 0.59, 0.11))
	now.air = now.air.lerp(dull * Vector3(0.74, 0.79, 0.83), 0.75 * g)
	now.top = now.top.lerp(dull * Vector3(0.50, 0.55, 0.61), 0.85 * g)
	now.glow *= 1.0 - 0.7 * g
	now.sun *= 1.0 - 0.80 * g
	now.stars *= 1.0 - g
	now.cloud = now.cloud.lerp(dull * 0.80, 0.8 * g)
	now.under = now.under.lerp(dull * Vector3(0.42, 0.46, 0.51), 0.85 * g)
	now.far *= 1.0 - 0.62 * g
	now.mist = lerpf(now.mist, 0.35, g)


func hour(now: Dictionary) -> void:
	if not _deck:
		return
	_now = now
	var night: float = clampf(now.stars * 1.3, 0.0, 1.0)
	_night = night
	lit = maxf(maxf(night, smoothstep(0.62, 0.36, (now.sun as Vector3).y)), smoothstep(0.75, 1.0, closed()) * 0.6)
	land.mat("boat").set_shader_parameter("lamp", Vector3(1.25, 0.82, 0.38) * lit)
	_deck.set_shader_parameter("cloud", now.cloud)
	_deck.set_shader_parameter("under", now.under)
	_deck.set_shader_parameter("disc", land.sky.get_shader_parameter("disc"))
	_rain.set_shader_parameter("under", now.under)
	var g := closed()
	_deck.set_shader_parameter("cover", lerpf(0.60, 1.1, g))
	_deck.set_shader_parameter("swell", lerpf(1.0, 1.9, g))
	_tower.set_shader_parameter("cloud", now.cloud)
	_tower.set_shader_parameter("under", now.under)
	_tower.set_shader_parameter("disc", land.sky.get_shader_parameter("disc"))
	_tower.set_shader_parameter("there", 1.0 - smoothstep(0.35, 0.9, g))
	_roof.set_shader_parameter("cloud", now.cloud)
	_roof.set_shader_parameter("under", now.under)
	_roof.set_shader_parameter("closed", g)
	var m := land.mat("open")
	m.set_shader_parameter("cloud", now.cloud)
	m.set_shader_parameter("under", now.under)
	m.set_shader_parameter("cover", lerpf(0.35, 1.0, g))
	m.set_shader_parameter("glimmer", night)
	m.set_shader_parameter("weed", smoothstep(13.0, 7.0, float(sea.waves.now.wind)))
	m.set_shader_parameter("raining", wet())
	land.mat("downpour").set_shader_parameter("raining", wet())
	_drops.visible = wet() > 0.01
	land.mat("glider").set_shader_parameter("awake", 1.0 - night)


func _process(dt: float) -> void:
	_gone += dt
	_swims(dt)
	_swim(dt)
	var level := sea.waves.height(boat.still, 0.0, 5.0)
	for m in _sunk:
		m.set_shader_parameter("clock", sea.waves.clock)
		m.set_shader_parameter("level", level)
		m.set_shader_parameter("glimmer", _night)
	land.mat("mirrored").set_shader_parameter("calm", smoothstep(8.5, 2.0, float(sea.waves.now.wind)))
	land.mat("mirrored").set_shader_parameter("lamp", Vector3(1.25, 0.82, 0.38) * lit)
	land.mat("fish").set_shader_parameter("moves", 0.8)
	land.mat("whale_below").set_shader_parameter("moves", 1.0)
	land.mat("whale_below").set_shader_parameter("level", sea.waves.height(Vector2(_deep.position.x, _deep.position.z), 0.0, 14.0))
	land.mat("hull_below").set_shader_parameter("moves", smoothstep(0.3, 3.0, absf(boat.going)))
	if sounds:
		_sounds()
	_spume.visible = sea.waves.now.wind > 6.0
	var swing := boat.global_basis.inverse() * Vector3.DOWN    # the lamp hangs straight down, a little late
	_lamp.basis = _lamp.basis.slerp(Basis(Quaternion(Vector3.DOWN, swing.normalized())), 1.0 - exp(-dt * 3.0)).orthonormalized()
	land.fire(_lamp.global_position - land.place + Vector3(0, -0.16, 0), Vector3(1.0, 0.60, 0.26) * 2.6 * lit * maxf(_night, clampf(1.15 - (_now.sun as Vector3).y * 1.1 - (_now.up as Vector3).y * 0.5 if _now else 1.0, 0.12, 1.0)))
	_flown += sea.waves.wind_to() * dt * sea.waves.now.wind * 0.0011
	_tower.set_shader_parameter("gone", _gone * 0.0004)
	_roof.set_shader_parameter("gone", _flown)
	_wait -= dt
	if _wait < 0.0:
		_wait = 1.5
		_line_up()
