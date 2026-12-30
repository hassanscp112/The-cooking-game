class_name Land
extends Node3D
## One kind of open land to look at: its ground, rocks, plants, water, sky and light, hour by hour. It knows nothing about cooking.
## The shapes come from tools/art/lands/ (assets/lands/NAME/), how they are painted and lit stands in lands/looks/NAME.gd.
##   var l := Land.new("snow"); add_child(l); l.show_hour(17.0)

const STEPS := [0.05, 0.16, 0.28, 0.42, 0.58, 0.72, 0.84, 0.95]      # SUN_STEPS in tools/art/lands/landkit.py
const NEAR := 512.0
const FAR := 4096.0
const TILES := "res://assets/lands/tiles.png"
const GRIT := "res://assets/scans/moss.png"
const USUAL := {grows = 1.0, mist_top = 20.0, near = 0.8, near_sun = 0.55, wind = Vector4.ZERO}      # what a look need not say
const AIR := ["air", "glow", "far", "mist", "grows", "mist_top"]
var land := ""
var look := {}
var now := {}
var sky := ShaderMaterial.new()
var high := DirectionalLight3D.new()
var air := Environment.new()
var glass: Glass
var crowds: Array[Throng] = []
var spots := {}                                              # places the builder has named: Vector3
var line := PackedVector3Array()                              # the way through it
var ink: ShaderMaterial
var own: Node3D                                              # what only this land has: lands/NAME/NAME.gd, if there is one
var leans := ""                                               # towards which neighbour the light and the air go here, and how far (0 to 1)
var leans_much := 0.0
var _next := {}                                              # that neighbour's look
var _gone := Vector2.ZERO                                    # how far the clouds' shade has come
var _fire := {}
var _shines := {}                                            # what the shaders hear of the light
var _all: Array[ShaderMaterial] = []
var _mats := {}
var _heights := PackedFloat32Array()
var _n := 0
var _hour := 12.0
var realm: Realm                                             # the big map it lies on (lands/realm.gd), or nothing. That one has the sky, the sun and the far ground, and says what the light is
var place := Vector3.ZERO                                    # where its own (0, 0, 0) is there. All its scripts and shaders go on counting from it
var owner_is := -1.0                                         # its number there
var _eye := LandEye.new()
var _todo: Array[Callable] = []


## a land that stands alone, or many squares of land that come and go (lands/country.gd)
static func of(which: String) -> Land:
	return Country.new(which) if FileAccess.file_exists("res://assets/lands/%s/country.json" % which) else Land.new(which)


func _init(which: String) -> void:
	land = which
	look = look_of(which)


static func look_of(which: String) -> Dictionary:
	return load("res://lands/looks/%s.gd" % which).LOOK


func path(file: String) -> String:
	return "res://assets/lands/%s/%s" % [land, file]


func _ready() -> void:
	position = place
	if realm:
		return                                               # the big map has sky, sun and air, and puts this land up bit by bit
	var we := WorldEnvironment.new()
	air.background_mode = Environment.BG_COLOR
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	air.fog_enabled = true
	air.fog_mode = Environment.FOG_MODE_DEPTH
	air.fog_density = 1.0
	air.fog_sky_affect = 0.0
	we.environment = air
	add_child(we)
	high.light_cull_mask = 1
	add_child(high)
	_stand()
	while _todo:
		_todo.pop_front().call()
	show_hour(12.0)


## the eye, as this land counts places
func eye() -> LandEye:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return _eye.be(cam, place) if cam else null


## everything that stands there: puts it on the list, so that on a big map it can be done bit by bit
func _stand() -> void:
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path("places.json")))
	_place(told, FileAccess.get_file_as_bytes(path("heights.bin")).to_float32_array(), FileAccess.get_file_as_bytes(path("places.bin")).to_float32_array() if told.crowds else PackedFloat32Array())


func _place(told: Dictionary, heights: PackedFloat32Array, rows: PackedFloat32Array) -> void:
	for k: String in told.spots:
		spots[k] = Vector3(told.spots[k][0], told.spots[k][1], told.spots[k][2])
	for p: Array in told.get("line", []):
		line.append(Vector3(p[0], p[1], p[2]))
	_heights = heights
	_n = int(sqrt(_heights.size()))
	if not realm:
		_sky(path("puffs.png"), path("horizon.png"))
	var level: float = told.get("water", -1e6)
	if told.has("water"):
		glass = Glass.new()
		glass.level = level
		glass.place = place
		add_child(glass)
	var whole: Node = (load(path("land.glb")) as PackedScene).instantiate()
	for n: MeshInstance3D in whole.find_children("*", "MeshInstance3D", true, false):
		var paint := String(n.mesh.surface_get_material(0).resource_name)
		n.get_parent().remove_child(n)
		n.owner = null
		if realm and realm.not_here(self, String(n.name), n.mesh.get_aabb()):
			n.free()
			continue
		if realm:                                              # what of it still has a place there
			n.mesh = realm.part_of(land, String(n.name), n.mesh)
		_todo.append(func() -> void:
			n.material_override = mat(paint)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.layers = 2
			if look.paints[paint].get("mirrored", false) and glass:
				n.layers |= Mirror.LAYER
			add_child(n))
	whole.free()
	if told.crowds:
		var kinds := {}
		var k: Node = (load(path("kinds.glb")) as PackedScene).instantiate()
		for n: MeshInstance3D in k.find_children("*", "MeshInstance3D", true, false):
			kinds[String(n.name)] = [n.mesh, String(n.mesh.surface_get_material(0).resource_name)]
		k.free()
		var mirrored: Array = look.paints.keys().filter(func(p: String) -> bool: return glass and look.paints[p].get("mirrored", false))
		for c: Dictionary in told.crowds:
			_todo.append(func() -> void:
				var one := Throng.new()
				one.set_up(c, rows, kinds, mat, mirrored)
				add_child(one)
				crowds.append(one))
	if told.has("veils"):
		_todo.append(_veils.bind(told.veils))
	_todo.append(func() -> void:
		if glass:
			for m in _all:
				m.set_shader_parameter("level", level)
		var mine := "res://lands/%s/%s.gd" % [land, land]
		if ResourceLoader.exists(mine):
			own = load(mine).new(self)
			add_child(own)
			for n: GeometryInstance3D in own.find_children("*", "GeometryInstance3D", true, false):
				if n.material_override is ShaderMaterial:   # also what it made without mat()
					n.material_override.set_shader_parameter("land_at", place))


## clouds on the walls, spray under a waterfall: sheets that face the eye. Each: x, y, z, wide, high, luck, how thick, spray or not
func _veils(them: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = them.size()
	for i in them.size():
		var v: Array = them[i]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(v[3], v[4], 1.0)), Vector3(v[0], v[1], v[2])))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(v[5], v[6], v[7], 0.0))
	mm.custom_aabb = AABB(Vector3(-2100, -400, -2100), Vector3(4200, 1600, 4200))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat("veil")
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	n.sorting_offset = 100.0
	add_child(n)


## the material for something the builder has painted `what`
func mat(what: String) -> ShaderMaterial:
	if not _mats.has(what):
		_mats[what] = new_mat(look, what, path(""), path(""), path(""))
	return _mats[what]


## a new one. from: whose look. pictures, near, far: the folders of its own pictures, of the near ones and of the far ones. lies: of the picture of what lies where, if it is another
func new_mat(from: Dictionary, what: String, pictures: String, near: String, far: String, lies := "") -> ShaderMaterial:
	var l: Dictionary = from.paints[what]
	var m := ShaderMaterial.new()
	var tiles: String = from.get("tiles", TILES)
	m.shader = load(l.shader if (l.shader as String).begins_with("res://") else "res://lands/%s.gdshader" % l.shader)
	m.set_shader_parameter("land_at", place)
	m.set_shader_parameter("tiles", load(tiles))
	m.set_shader_parameter("grit", load(GRIT))
	m.set_shader_parameter("drifting", load("res://assets/lands/drifting.png"))
	m.set_shader_parameter("drift_map", load("res://assets/lands/drifting.png"))
	if near:
		m.set_shader_parameter("shade_near_a", load(near + "shade_near_a.png"))
		m.set_shader_parameter("shade_near_b", load(near + "shade_near_b.png"))
	else:                                                    # it lies in no square: only the far shade
		m.set_shader_parameter("near_at", Vector4(1e7, 1e7, NEAR, 1.0))
	m.set_shader_parameter("shade_far_a", load(far + "shade_far_a.png"))
	m.set_shader_parameter("shade_far_b", load(far + "shade_far_b.png"))
	for k: String in l:
		match k:
			"shader", "mirrored":
				pass
			"picture":
				m.set_shader_parameter("sheet", load(pictures + l[k]))
			"maps":
				var there := (near if l[k] == "near" else far) + (l[k] as String)
				if l.shader == "far":
					m.set_shader_parameter("colours", load(there + "_colours.png"))
				else:
					m.set_shader_parameter("lies", load((lies + l[k] if lies else there) + "_lies.png"))
				m.set_shader_parameter("faces", load(there + "_faces.png"))
				m.set_shader_parameter("wide", NEAR if l[k] == "near" else FAR)
			"tint":
				if l[k] is Array:
					var t := PackedVector3Array()
					for c: Variant in l[k]:
						t.append(c if c is Vector3 else Vector3.ONE * c)
					m.set_shader_parameter(k, t)
				else:
					m.set_shader_parameter(k, l[k])
			"reliefs":
				m.set_shader_parameter(k, load(pictures + l[k]))
			"which":
				m.set_shader_parameter(k, PackedFloat32Array(l[k]))
				var light: Array = load(tiles.replace(".png", ".json")).data
				var usual: Array = light[int(l[k][0])]
				var t: Variant = l.tint[0]
				var bright := sqrt((t as Vector3).dot(Vector3(0.3, 0.59, 0.11)) if t is Vector3 else float(t))
				m.set_shader_parameter("usual", Vector2(usual[0], usual[1]) * bright)
				if l.shader == "far":
					m.set_shader_parameter("means", Vector3(light[int(l[k][0])][0] ** 2, light[int(l[k][1])][0] ** 2, light[int(l[k][2])][0] ** 2))
			_:
				m.set_shader_parameter(k, l[k])
	if l.shader == "sprite" and not l.has("cells"):         # a cell is 128 dots, unless the look says otherwise
		m.set_shader_parameter("cells", (load(pictures + l.picture) as Texture2D).get_size() / 128.0)
	_all.append(m)
	if realm:
		realm.settle(self, m)
	if l.shader == "fine":
		m.render_priority = -90                              # after the sky (-100), before clouds and dust
	if l.shader == "water":
		m.set_shader_parameter("faces", load(near + "near_faces.png"))
	if l.shader == "water" and glass:
		glass.waters.append(m)
	return m


func _sky(puffs: String, horizon: String) -> void:
	sky.shader = preload("res://lands/sky.gdshader")
	sky.set_shader_parameter("grit", load(GRIT))
	sky.set_shader_parameter("puffs", load(puffs))
	sky.set_shader_parameter("horizon", load(horizon))
	for k: String in look.sky:
		sky.set_shader_parameter(k, look.sky[k])
	var n := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	n.mesh = q
	sky.render_priority = -100                               # before clouds, spray and flakes, which would vanish behind it
	n.material_override = sky
	n.extra_cull_margin = 16384.0
	n.layers = 2 | Mirror.LAYER
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


## how high the ground is
func ground(x: float, z: float) -> float:
	var p := (Vector2(x, z) / NEAR + Vector2(0.5, 0.5)) * (_n - 1)
	p = p.clamp(Vector2.ZERO, Vector2.ONE * (_n - 1.01))
	var i := int(p.x)
	var j := int(p.y)
	var f := p - Vector2(i, j)
	return lerpf(lerpf(_heights[j * _n + i], _heights[j * _n + i + 1], f.x), lerpf(_heights[(j + 1) * _n + i], _heights[(j + 1) * _n + i + 1], f.x), f.y)


## the ground, or the ice on the water if the look says it carries
func floor_at(x: float, z: float) -> float:
	return maxf(ground(x, z), glass.level) if glass and look.get("carries", false) else ground(x, z)


## one look's own row of hours; everything between two of them is mixed
static func hour_of(from: Dictionary, hour: float) -> Dictionary:
	var rows: Array = from.hours
	hour = fposmod(hour, 24.0)
	var i := rows.size() - 1
	while i > 0 and rows[i].at > hour:
		i -= 1
	if rows[i].at > hour:
		i = rows.size() - 1
	var a: Dictionary = rows[i]
	var b: Dictionary = rows[(i + 1) % rows.size()]
	var f: float = fposmod(hour - a.at, 24.0) / fposmod(b.at - a.at, 24.0)
	var out := {}
	for k: String in a:
		out[k] = lerp(a[k], b[k], f)
	out.sun *= smoothstep(0.0, 0.09, Sun.to(Hours.way(hour)).y)
	var much: Vector2 = from.get("light", Vector2.ONE)
	out.up *= much.x
	out.down *= much.x
	out.sun *= much.y
	for k: String in USUAL:
		out[k] = from.get(k, USUAL[k])
	return out


## what this land's hour is like here: its own, or on the way to the neighbour's. The air changes first, then the sun and the sky
func hour_at(hour: float) -> Dictionary:
	var out := hour_of(look, hour)
	if leans_much > 0.0:
		var b := hour_of(_next, hour)
		var first := smoothstep(0.0, 0.75, leans_much)
		var then := smoothstep(0.25, 1.0, leans_much)
		for k: String in out:
			out[k] = lerp(out[k], b[k], first if k in AIR else then)
	return out


## on the way into another land: `much` 0 is all this one, 1 all the other. Only light, air and sky; ground and plants are the builder's
func lean(which: String, much: float) -> void:
	if which != leans:
		leans = which
		_next = look_of(which)
		sky.set_shader_parameter("puffs_next", load("res://assets/lands/%s/puffs.png" % which))
	leans_much = clampf(much, 0.0, 1.0)
	show_hour(_hour)


## a fire people have lit: where, how strong (0: out)
func fire(at: Vector3, light: Vector3) -> void:
	_fire = {fire_at = at, fire_light = light}
	_shines.merge(_fire, true)
	for m in _all:
		m.set_shader_parameter("fire_at", at)
		m.set_shader_parameter("fire_light", light)


## the light of now for one material
func shine(m: ShaderMaterial) -> void:
	for k: StringName in _shines:
		m.set_shader_parameter(k, _shines[k])


func show_hour(hour: float) -> void:
	_hour = hour
	now = hour_at(hour)
	if own and own.has_method("before"):
		own.before(now)
	_shine_all(hour)


## the big map says what the light is here
func shown(what: Dictionary, hour: float) -> void:
	_hour = hour
	now = what
	if own and own.has_method("before"):
		own.before(now)
	_shine_all(hour)


## `now` goes to everything that stands here
func _shine_all(hour: float) -> void:
	var way := Hours.way(hour)
	var to := Sun.to(way)
	var day := Hours.day(hour)
	var w := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])
	var i := 0
	while i < 6 and STEPS[i + 1] < way:
		i += 1
	var f := clampf(inverse_lerp(STEPS[i], STEPS[i + 1], way), 0.0, 1.0)
	w[i] = 1.0 - f
	w[i + 1] = f
	_shines = {sun_to = to, top = now.top, air = now.air, air_glow = now.glow, sun_light = now.sun, sky_up = now.up, sky_down = now.down, hours_a = Vector4(w[0], w[1], w[2], w[3]),
			hours_b = Vector4(w[4], w[5], w[6], w[7]), haze = Vector4(now.far, now.grows, now.mist, now.mist_top)}
	_shines.merge(_fire)
	now.to = to
	for m in _all:
		shine(m)
	if realm:                                                # the sky is the big map's, but own scripts may ask this one, and may say what they would do with it
		sky.set_shader_parameter("moon", 0.0 if day else 1.0)
		sky.set_shader_parameter("disc", _disc(day))
		sky.set_shader_parameter("hidden", 0.0)
		if own and own.has_method("hour"):
			own.hour(now)
		return
	for k: String in ["sun_to", "top", "air", "air_glow", "sun_light"]:
		sky.set_shader_parameter(k, _shines[k])
	sky.set_shader_parameter("cloud", now.cloud)
	sky.set_shader_parameter("under", now.under)
	sky.set_shader_parameter("stars", now.stars)
	sky.set_shader_parameter("moon", 0.0 if day else 1.0)
	sky.set_shader_parameter("turned", hour / 24.0 * TAU)
	sky.set_shader_parameter("disc", _disc(day))
	var much := smoothstep(0.25, 1.0, leans_much)
	sky.set_shader_parameter("next_much", much)
	for k: String in look.sky.keys() + (_next.sky.keys() if much > 0.0 else []):
		if k == "lights":                                      # the northern lights keep their direction and only fade
			var l: Vector4 = look.sky.get(k, Vector4.ZERO)
			var m: Vector4 = _next.sky.get(k, Vector4.ZERO) if much > 0.0 else l
			var most := l if l.x >= m.x else m
			sky.set_shader_parameter(k, Vector4(lerpf(l.x, m.x, much) * now.stars, most.y, most.z, most.w))
			continue
		var usual: Variant = RenderingServer.shader_get_parameter_default(sky.shader.get_rid(), k)
		var mine: Variant = look.sky.get(k, usual)
		sky.set_shader_parameter(k, lerp(mine, _next.sky.get(k, usual), much) if much > 0.0 else mine)
	if own and own.has_method("hour"):
		own.hour(now)
	# for what moves: the horse, people, the cart
	var a: Vector3 = now.air
	air.background_color = Color(a.x, a.y, a.z)
	air.fog_light_color = air.background_color
	air.fog_depth_begin = now.far * 0.03
	air.fog_depth_end = now.far * 2.2
	air.fog_depth_curve = 1.0
	var amb: Vector3 = (now.up * 0.65 + now.down * 0.35)
	var most := maxf(amb.x, maxf(amb.y, amb.z))
	air.ambient_light_color = Color(amb.x / most, amb.y / most, amb.z / most)
	air.ambient_light_energy = most * now.near
	var s: Vector3 = now.sun
	most = maxf(maxf(s.x, s.y), maxf(s.z, 0.001))
	high.light_color = Color(s.x / most, s.y / most, s.z / most)
	high.light_energy = most * now.near_sun
	if to.y > 0.001:
		high.look_at_from_position(to * 5.0, Vector3.ZERO, Vector3.UP)
	if ink:
		ink.set_shader_parameter("fade_start", 22.0)
		ink.set_shader_parameter("fade_end", 60.0)
		ink.set_shader_parameter("crease_fade_start", 6.0)
		ink.set_shader_parameter("crease_fade_end", 14.0)


func _disc(day: bool) -> Vector3:
	return Vector3(1.0, 0.88, 0.68) * minf(now.sun.length(), 1.3) if day else Vector3(0.80, 0.86, 0.84) * smoothstep(0.0, 0.3, now.sun.length())


## every crowd shows what one can see from here
func _sort(cam: LandEye) -> void:
	for c in crowds:
		c.see(cam)


func _process(dt: float) -> void:
	var cam := eye()
	if cam:
		get_viewport().get_camera_3d().cull_mask &= ~Throng.ONLY_MIRROR
		_sort(cam)
		if now.wind != Vector4.ZERO:
			_gone += Vector2(now.wind.z, now.wind.w) * dt
			for m in _all:
				m.set_shader_parameter("clouds", Vector4(now.wind.x, now.wind.y, _gone.x, _gone.y))
