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
var _breath: MeshInstance3D
var _dive := {t = 40.0, at = Vector2(60, -70), way = 0.6, round = 0}
var _now := {}
var _deck: ShaderMaterial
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
	_log = Floater.new(sea, 5.4, 0.6)
	_log.name = "log"
	_log.sinks = 0.10
	_log.stiff = 5.0
	_log.still = Vector2(-26, -34)
	_log.yaw = 2.1
	_log.add_child(_mesh_of("log", "boat"))
	add_child(_log)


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
	_whale = _mesh_of("whale", "whale")
	var m := land.mat("whale")
	m.set_shader_parameter("stuff", load("res://assets/scans/ash.png"))
	m.set_shader_parameter("tint", Vector3(0.30, 0.34, 0.38))
	m.set_shader_parameter("paint", Vector3(0.10, 0.11, 0.12))
	m.set_shader_parameter("shines", 1.0)
	_whale.visible = false
	add_child(_whale)
	_breath = _put(_cards(26, 8), "breath", 2)
	land.mat("breath").set_shader_parameter("sheet", load(land.path("spray.png")))
	sea.waves.feed(land.mat("breath"))


const UP_EACH := 9.0                                          # so long from one breath to the next,
const BREATHS := 4                                            # so many, and then it stays down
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
	var on: bool = t < UP_EACH * BREATHS and not _now.is_empty() and sea.waves.now.wind < 16.0
	_whale.visible = on
	if not on:
		return
	var n := int(t / UP_EACH)
	var f := fposmod(t, UP_EACH)
	var ahead := Vector2(cos(_dive.way), sin(_dive.way))
	var p: Vector2 = _dive.at + ahead * t * 2.3
	var last := n == BREATHS - 1
	var up := sin(clampf(f / 6.5, 0.0, 1.0) * PI)
	var tip := cos(clampf(f / 6.5, 0.0, 1.0) * PI) * (0.17 if last else 0.09)       # head up first, then down
	var y := sea.waves.height(p, 0.0, 14.0) - 2.0 + up * (3.4 if last else 2.7)
	_whale.transform = Transform3D(Basis(Vector3.UP, -_dive.way) * Basis(Vector3.BACK, tip), Vector3(p.x, y, p.y))
	if f >= 1.5 and _dive.get("breath", -1) != _dive.round * 10 + n:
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
	lit = maxf(smoothstep(0.62, 0.36, (now.sun as Vector3).y), smoothstep(0.75, 1.0, closed()) * 0.6)
	land.mat("boat").set_shader_parameter("lamp", Vector3(1.25, 0.82, 0.38) * lit)
	_deck.set_shader_parameter("cloud", now.cloud)
	_deck.set_shader_parameter("under", now.under)
	_deck.set_shader_parameter("disc", land.sky.get_shader_parameter("disc"))
	_rain.set_shader_parameter("under", now.under)
	var g := closed()
	_deck.set_shader_parameter("cover", lerpf(0.60, 1.1, g))
	_deck.set_shader_parameter("swell", lerpf(1.0, 1.9, g))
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
	if sounds:
		_sounds()
	_spume.visible = sea.waves.now.wind > 6.0
	var swing := boat.global_basis.inverse() * Vector3.DOWN    # the lamp hangs straight down, a little late
	_lamp.basis = _lamp.basis.slerp(Basis(Quaternion(Vector3.DOWN, swing.normalized())), 1.0 - exp(-dt * 3.0)).orthonormalized()
	land.fire(_lamp.global_position - land.place + Vector3(0, -0.16, 0), Vector3(1.0, 0.60, 0.26) * 2.6 * lit * clampf(1.15 - (_now.sun as Vector3).y * 1.1 - (_now.up as Vector3).y * 0.5 if _now else 1.0, 0.12, 1.0))
	_flown += sea.waves.wind_to() * dt * sea.waves.now.wind * 0.0011
	_roof.set_shader_parameter("gone", _flown)
	_wait -= dt
	if _wait < 0.0:
		_wait = 1.5
		_line_up()
