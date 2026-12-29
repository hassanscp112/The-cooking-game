extends Node3D
## What only the rainforest has: the roof of leaves over it, the shafts of light under its holes, what floats in the air, and warm rain.
##   land.own.raining = 0.8; land.show_hour(15.0)      how hard it rains, 0 to 1
## Fireflies and glowing mushrooms are there by night by themselves. Both are real ones, no magic.

const MOTES := 420
const DROPS := 900
var land: Land
var raining := 0.0
var snowing := 0.0:                                          # tests/lands.tscn calls every weather by this name
	set(v):
		raining = v
var blows := 0.0
var _roof: Image
var _shafts := MultiMeshInstance3D.new()
var _motes := MeshInstance3D.new()
var _rain := MeshInstance3D.new()
var _under := 1.0
var _at := Vector3.INF


func _init(of: Land) -> void:
	land = of
	name = "own"


func _ready() -> void:
	var pic: Texture2D = load(land.path("roof.png"))
	_roof = pic.get_image()
	for p: String in ["shaft", "motes", "rain"]:
		land.mat(p)
	for m in land._all:
		m.set_shader_parameter("roof", pic)
		m.set_shader_parameter("roof_is", land.look.roof)
		m.set_shader_parameter("roof_tint", land.look.roof_tint)
	_hang_shafts()
	_motes.mesh = _box_of(MOTES, 5)
	_motes.material_override = land.mat("motes")
	_rain.mesh = _box_of(DROPS, 6)
	_rain.material_override = land.mat("rain")
	for n: GeometryInstance3D in [_shafts, _motes, _rain]:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = 2
		n.sorting_offset = 60.0
		add_child(n)
	_shafts.sorting_offset = 40.0


## small squares strewn over a box one metre wide; the shaders blow it up and move it
func _box_of(many: int, luck_: int) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = luck_
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var luck := PackedVector2Array()
	var t := PackedInt32Array()
	for i in many:
		var p := Vector3(g.randf(), g.randf(), g.randf())
		var l := Vector2(g.randf(), float(i) / many)
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(p)
			uv.append(c)
			luck.append(l)
		for k: int in [0, 1, 2, 0, 2, 3]:
			t.append(i * 4 + k)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = luck
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-2100, -400, -2100), Vector3(4200, 1600, 4200))
	return m


func _hang_shafts() -> void:
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(land.path("places.json")))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = m
	mm.instance_count = told.beams.size()
	for i in told.beams.size():
		var b: Array = told.beams[i]
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(b[0], b[1], b[2])))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(clampf(b[3] / 5.0, 0.0, 1.0), fposmod(i * 0.618, 1.0), 0, 0))
	mm.custom_aabb = AABB(Vector3(-300, -50, -300), Vector3(600, 200, 600))
	_shafts.multimesh = mm
	_shafts.material_override = land.mat("shaft")


## before the hour goes to the paints: rain takes the sun and the far away
func before(now: Dictionary) -> void:
	var s := raining
	var dull: Vector3 = now.up * 0.62 + now.sun * 0.06
	now.air = (now.air as Vector3).lerp(dull, s * 0.85)
	now.glow *= 1.0 - s
	now.sun *= 1.0 - 0.92 * s
	now.up *= 1.0 - 0.22 * s
	now.far = lerpf(now.far, 330.0, pow(s, 0.4))
	now.mist = lerpf(now.mist, 0.5, s)
	land.sky.set_shader_parameter("hidden", minf(s * 1.5, 0.96))
	_rain.visible = s > 0.01


func hour(now: Dictionary) -> void:
	var night: float = clampf(now.stars * 1.3, 0.0, 1.0)
	for p: String in ["motes", "glow"]:
		land.mat(p).set_shader_parameter("night", night)
	land.mat("rain").set_shader_parameter("much", raining)
	land.mat("shaft").set_shader_parameter("much", (1.0 - raining) * (1.0 - 0.6 * night))
	_motes.visible = raining < 0.4
	_shafts.visible = raining < 0.9


## how much of the sky the eye stands under: the air near it takes its colour from that
func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	var n := _roof.get_width()
	var u := (Vector2(p.x, p.z) / Land.NEAR + Vector2(0.5, 0.5)) * (n - 1)
	var sees := 1.0
	var low := land.ground(p.x, p.z)
	if u.x > 0 and u.y > 0 and u.x < n - 1 and u.y < n - 1:
		var h: float = land.look.roof.y
		sees = lerpf(_roof.get_pixel(int(u.x), int(u.y)).g, 1.0, smoothstep(h * 0.8, h * 1.25, p.y - low))
	_under = sees if _at.distance_to(p) > 3.0 else lerpf(_under, sees, 1.0 - exp(-dt * 1.5))
	_at = p
	for m in land._all:
		m.set_shader_parameter("eye_sky", _under)
	for q: String in ["motes", "rain"]:
		land.mat(q).set_shader_parameter("floor_y", low)
	if land.glass:                                            # nobody needs the pool's mirror from far away
		var there: bool = Vector2(p.x - 0.0, p.z - 6.0).length() < 75.0
		land.glass.render_target_update_mode = SubViewport.UPDATE_ALWAYS if there else SubViewport.UPDATE_DISABLED
