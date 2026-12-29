extends Node3D
## What only the black volcanic land has: steam, springs that show the sky at any height, mud that boils, and a geyser that breaks out now and then.
##   land.own.steamy = 1.4                             how much steam stands over the springs (1: as the hour wants it, cold mornings have more)
##   land.own.windy = 0.5                              how far the wind bends it, 0 to 1
##   land.own.burst()                                  the geyser breaks out now; by itself it does so every `every` seconds
##   land.own.broke_out.connect(...)                   for whoever wants to hear it

signal broke_out
const WATERS := ["pool", "bath"]
const LUMPS := 230                                          # of water in the jet
const CLOUDS := 46                                          # puffs of steam it leaves
const RUNS := 16.0                                          # seconds until all of it has gone
const SWELLS := 1.15                                        # seconds the dome takes
var land: Land
var steamy := 1.0
var windy := 0.5
var every := 95.0
var wind := Vector2(0.9, -0.42)
var since := 999.0                                          # seconds since it broke out; below 0 it is about to
var _next := 22.0
var _puffs := MultiMeshInstance3D.new()
var _jet := MeshInstance3D.new()
var _dome := MeshInstance3D.new()
var _rest := 0.0                                            # how high the water in its bowl stands
var _glow := Vector3.ZERO
var _luck := RandomNumberGenerator.new()


func _init(of: Land) -> void:
	land = of
	name = "own"


func _ready() -> void:
	_luck.seed = 6
	for k: String in ["near", "far", "spring"]:
		land.mat(k).set_shader_parameter("more", load(land.path(k + "_more.png")))
	var tops := _heights("tops.bin")
	for k: String in WATERS:
		var m := land.mat(k)
		m.set_shader_parameter("heights", tops)
		m.set_shader_parameter("puffs", load(land.path("puffs.png")))
		for f: String in ["all_round", "from_above"]:
			m.set_shader_parameter(f, load(land.path(f + ".png")))
	land.mat("fall").render_priority = 101                   # after the ink, or the lines of the columns behind it would run through the water
	land.mat("pool").set_shader_parameter("bed", _heights("spring.bin"))
	land.mat("bath").set_shader_parameter("bed", _heights("heights.bin"))
	_steam(JSON.parse_string(FileAccess.get_file_as_string(land.path("places.json"))).vents)
	_geyser()


func _heights(file: String) -> ImageTexture:
	var h := FileAccess.get_file_as_bytes(land.path(file))
	var n := int(sqrt(h.size() / 4.0))
	var i := Image.create_from_data(n, n, false, Image.FORMAT_RF, h)
	i.convert(Image.FORMAT_RH)
	return ImageTexture.create_from_image(i)


func _add(n: GeometryInstance3D, paint: String, before_: float) -> void:
	n.material_override = land.mat(paint)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	n.sorting_offset = before_
	add_child(n)


## each vent: x, y, z, how wide its steam begins, how high it goes, how wide it ends, how many puffs, how thick, how much it lies on the water
func _steam(vents: Array) -> void:
	var rows: Array = []
	for v: Array in vents:
		for i in int(v[6]):
			var spread: Vector2 = Vector2.from_angle(i * 2.4) * sqrt((i + 0.5) / v[6]) * v[3] * 0.5
			rows.append([Transform3D(Basis.from_scale(Vector3(v[3], v[4], v[5])), Vector3(v[0] + spread.x, v[1], v[2] + spread.y)), Color((i + _luck.randf() * 0.5) / v[6], _luck.randf(), v[7], v[8])])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	mm.mesh = q
	mm.instance_count = rows.size()
	for i in rows.size():
		mm.set_instance_transform(i, rows[i][0])
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, rows[i][1])
	mm.custom_aabb = AABB(Vector3(-2100, -400, -2100), Vector3(4200, 1600, 4200))
	_puffs.multimesh = mm
	_add(_puffs, "steam", 100.0)


func _geyser() -> void:
	var mouth: Vector3 = land.spots.geyser_mouth
	_rest = mouth.y
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in LUMPS + CLOUDS:
		var steam := i >= LUMPS
		st.set_color(Color(_luck.randf(), _luck.randf(), _luck.randf(), 1.0 if steam else 0.0))
		st.set_uv2(Vector2(_luck.randf() if steam else float(i) / LUMPS, sqrt(_luck.randf()) if steam else _luck.randf()))
		for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_uv(e * Vector2(0.5, -0.5) + Vector2(0.5, 0.5))
			st.add_vertex(Vector3(e.x, e.y, 0.0))
	var m := st.commit()
	m.custom_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 60, 80))
	_jet.mesh = m
	_jet.position = mouth
	_add(_jet, "jet", 50.0)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROUND := 18
	const RINGS := [0.0, 0.16, 0.32, 0.48, 0.62, 0.76, 1.0]
	for r in RINGS.size() - 1:
		for k in ROUND:
			var a := Vector3(cos(TAU * k / ROUND), 0, sin(TAU * k / ROUND))
			var b := Vector3(cos(TAU * (k + 1) / ROUND), 0, sin(TAU * (k + 1) / ROUND))
			for p: Vector3 in ([a * RINGS[r], b * RINGS[r + 1], a * RINGS[r + 1]] + ([a * RINGS[r], b * RINGS[r], b * RINGS[r + 1]] if r else [])):
				st.add_vertex(p)
	m = st.commit()
	m.custom_aabb = AABB(Vector3(-1, -3, -1), Vector3(2, 6, 2))
	_dome.mesh = m
	_dome.position = mouth
	_dome.scale = Vector3(3.3, 1.0, 3.3)
	_add(_dome, "dome", 0.0)


## it breaks out: first the dome, then the jet
func burst() -> void:
	since = -SWELLS
	_next = every * _luck.randf_range(0.8, 1.25)


func _process(dt: float) -> void:
	var before_ := since
	since += dt
	if since > RUNS + 8.0:
		_next -= dt
		if _next < 0.0:
			burst()
	if before_ < 0.0 and since >= 0.0:
		broke_out.emit()
	_jet.visible = since > 0.0 and since < RUNS
	land.mat("jet").set_shader_parameter("since", since)
	var dome := 0.0
	var high := 0.0
	var stirred := 0.0
	if since < 0.0:                                         # it draws breath, swells and is a dome of blue glass for a moment
		var t := 1.0 + since / SWELLS
		dome = pow(smoothstep(0.25, 1.0, t), 1.6) * 1.15
		high = -0.10 * sin(t * PI) + 0.06 * t
		stirred = 0.6 * (1.0 - t)
	elif since < 5.0:
		dome = maxf(0.0, 1.15 - since * 5.0)
		stirred = 1.0
		high = -0.05 - 0.10 * since
	elif since < 24.0:                                       # the bowl has run dry and fills again
		high = lerpf(-0.55, 0.0, smoothstep(9.0, 24.0, since))
		stirred = 0.5 * smoothstep(12.0, 5.0, since)
	else:
		high = 0.035 * sin(since * 0.9) + 0.05 * maxf(sin(since * 0.31), 0.0)
		stirred = 0.18 * maxf(sin(since * 0.31), 0.0)
	_dome.position.y = _rest + high
	land.mat("dome").set_shader_parameter("dome", dome)
	land.mat("dome").set_shader_parameter("stirred", stirred)


func hour(now: Dictionary) -> void:
	for k: String in WATERS:
		var m := land.mat(k)
		m.set_shader_parameter("cloud", now.cloud)
		m.set_shader_parameter("under", now.under)
		m.set_shader_parameter("stars", now.stars)
		m.set_shader_parameter("disc", land.sky.get_shader_parameter("disc"))
		m.set_shader_parameter("moon", land.sky.get_shader_parameter("moon"))
	var h: float = land._hour
	var cold := maxf(smoothstep(8.5, 6.5, h), smoothstep(18.0, 20.0, h))      # in cold air one sees more of it
	for k: String in ["steam", "jet"]:
		land.mat(k).set_shader_parameter("wind", wind)
		land.mat(k).set_shader_parameter("windy", windy)
	land.mat("steam").set_shader_parameter("much", steamy * lerpf(0.86, 1.12, cold))
	var lit := maxf(smoothstep(17.8, 19.2, h), 1.0 - smoothstep(5.6, 6.8, h))
	land.mat("lamp").set_shader_parameter("lit", lit)
	if not _other_fire():                                   # the window's light before the hut, as long as nobody burns a fire in this land
		_glow = Vector3(0.62, 0.34, 0.13) * lit
		land.fire(land.spots.window, _glow)


func _other_fire() -> bool:
	var it: Variant = land.mat("near").get_shader_parameter("fire_light")
	return it is Vector3 and not (it as Vector3).is_equal_approx(_glow) and (it as Vector3).length() > 0.01
