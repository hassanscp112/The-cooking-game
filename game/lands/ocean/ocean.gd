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


func closed() -> float:
	return grey if grey >= 0.0 else smoothstep(11.0, 21.0, float(sea.waves.now.wind))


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


func _process(dt: float) -> void:
	_gone += dt
	_flown += sea.waves.wind_to() * dt * sea.waves.now.wind * 0.0011
	_roof.set_shader_parameter("gone", _flown)
	_wait -= dt
	if _wait < 0.0:
		_wait = 1.5
		_line_up()
