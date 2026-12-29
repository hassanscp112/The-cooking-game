extends Node3D
## What only the rice terraces have: water that shows the sky at a hundred different heights, and the sea of mist in the valley.
##   land.own.misty = 0.4; land.show_hour(8.0)         how much mist lies in the valley, 0 to 1.5 (1: as the hour wants it)

const WATERS := ["water", "near", "far"]
var land: Land
var misty := 1.0
var _glow := Vector3.ZERO
var _sheets: MultiMeshInstance3D


func _init(of: Land) -> void:
	land = of
	name = "own"


func _ready() -> void:
	var h := FileAccess.get_file_as_bytes(land.path("tops.bin"))
	var n := int(sqrt(h.size() / 4.0))
	var i := Image.create_from_data(n, n, false, Image.FORMAT_RF, h)
	i.convert(Image.FORMAT_RH)
	var tops := ImageTexture.create_from_image(i)
	for k: String in WATERS:
		var m := land.mat(k)
		m.set_shader_parameter("heights", tops)
		m.set_shader_parameter("puffs", load(land.path("puffs.png")))
		for f: String in ["all_round", "from_above"]:
			m.set_shader_parameter(f, load(land.path(f + ".png")))
	land.mat("water").set_shader_parameter("edges", load(land.path("edges.png")))
	_sea(tops)


## three soft sheets over the valley (sea.gdshader)
func _sea(tops: Texture2D) -> void:
	var h := FileAccess.get_file_as_bytes(land.path("far.bin"))
	var n := int(sqrt(h.size() / 4.0))
	var i := Image.create_from_data(n, n, false, Image.FORMAT_RF, h)
	i.convert(Image.FORMAT_RH)
	var m := land.mat("sea")
	m.set_shader_parameter("heights", tops)
	m.set_shader_parameter("heights_far", ImageTexture.create_from_image(i))
	var q := PlaneMesh.new()
	q.size = Vector2(2600, 2600)
	q.subdivide_width = 40
	q.subdivide_depth = 40
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = 3
	for k in 3:
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(260, 0, -150)))
		mm.set_instance_color(k, Color.WHITE)
		mm.set_instance_custom_data(k, Color(2.0 - k, 0, 0, 0))        # the lowest first
	mm.custom_aabb = AABB(Vector3(-2100, -400, -2100), Vector3(4200, 1600, 4200))
	_sheets = MultiMeshInstance3D.new()
	_sheets.multimesh = mm
	_sheets.material_override = m
	_sheets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheets.layers = 2
	_sheets.sorting_offset = -50.0
	add_child(_sheets)


func before(now: Dictionary) -> void:
	now.mist *= misty


func hour(now: Dictionary) -> void:
	for k: String in WATERS:
		var m := land.mat(k)
		m.set_shader_parameter("cloud", now.cloud)
		m.set_shader_parameter("under", now.under)
		m.set_shader_parameter("stars", now.stars)
		m.set_shader_parameter("disc", land.sky.get_shader_parameter("disc"))
		m.set_shader_parameter("moon", land.sky.get_shader_parameter("moon"))
	var much: float = now.mist
	_sheets.visible = much > 0.03
	land.mat("sea").set_shader_parameter("level_", lerpf(9.0, 27.0, clampf(much / 0.7, 0.0, 1.2)))
	land.mat("sea").set_shader_parameter("thick", smoothstep(0.02, 0.45, much))
	# people cook in the morning and in the evening
	var h: float = land._hour
	land.mat("smoke").set_shader_parameter("much", maxf(smoothstep(5.2, 6.2, h) * smoothstep(10.5, 8.5, h), smoothstep(16.5, 17.5, h) * smoothstep(22.5, 21.0, h)))
	var lit := maxf(smoothstep(17.6, 19.0, h), 1.0 - smoothstep(5.6, 6.8, h))
	land.mat("lamp").set_shader_parameter("lit", lit)
	if not _other_fire():                                   # the window's light on the yard, as long as nobody burns a fire in this land
		_glow = Vector3(0.62, 0.34, 0.13) * lit
		land.fire(land.spots.window, _glow)


func _other_fire() -> bool:
	var now: Variant = land.mat("near").get_shader_parameter("fire_light")
	return now is Vector3 and not (now as Vector3).is_equal_approx(_glow) and (now as Vector3).length() > 0.01
