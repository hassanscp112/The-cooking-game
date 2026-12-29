extends Node3D
## What only the warm coast has: the pictures its water needs, the creek's mirror (only beside the creek), boats that ride on the lagoon.
##   land.own.glimmers = 0.0      no blue glimmer in the breaking waves at night

const CREEK := Rect2(-128, 124, 260, 124)                     # x, z: where the still water lies
var land: Land
var glimmers := 1.0
var _water: ShaderMaterial
var _boats: Array = []


func _init(of: Land) -> void:
	land = of
	name = "own"


func _ready() -> void:
	var near := _table("shore.bin")
	var far := _table("shore_far.bin")
	for m in land._all:
		if m.shader.resource_path.begins_with("res://lands/beach/"):
			m.set_shader_parameter("shore", near)
			m.set_shader_parameter("shore_far", far)
	_water = land.mat("lagoon")
	_water.set_shader_parameter("faces", load(land.path("near_faces.png")))
	land.glass.waters.append(_water)
	for n in land.get_children():
		if n is MeshInstance3D and n.material_override == _water:
			n.extra_cull_margin = 2.0
			n.sorting_offset = -50.0                              # before mist and leaves with soft edges
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(land.path("places.json")))
	var k: Node = (load(land.path("kinds.glb")) as PackedScene).instantiate()
	for i in (told.boats as Array).size():
		var b: Array = told.boats[i]
		var n := MeshInstance3D.new()
		n.mesh = (k.find_child("boat_%d" % [0, 1, 1][i], true, false) as MeshInstance3D).mesh
		n.material_override = land.mat("boat").duplicate()
		n.material_override.set_shader_parameter("planted", 0.0)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = 2 | Mirror.LAYER
		add_child(n)
		_boats.append([n, Vector3(b[0], 0.0, b[1]), float(b[2]), land.mat("boat")])
	k.free()


func _table(file: String) -> ImageTexture:
	var a := FileAccess.get_file_as_bytes(land.path(file))
	var n := int(sqrt(a.size() / 8.0))
	return ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RGBAH, a))


func hour(now: Dictionary) -> void:
	if _water:
		_water.set_shader_parameter("shines", now.glimmer * glimmers)


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := Vector2(cam.global_position.x, cam.global_position.z)
	var off := p.distance_to(p.clamp(CREEK.position, CREEK.end))
	var to := CREEK.get_center() - p
	var way := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z)
	var on := off < 60.0 and (off < 1.0 or to.dot(way) > -0.2 * to.length())
	_water.set_shader_parameter("mirrors", smoothstep(60.0, 40.0, off) if on else 0.0)
	land.glass.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	var t := Time.get_ticks_msec() * 0.001
	for i in _boats.size():
		var b: Array = _boats[i]
		var s := t * (0.9 + 0.13 * i) + i * 2.1
		var n: MeshInstance3D = b[0]
		n.transform = Transform3D(Basis.from_euler(Vector3(sin(s) * 0.035, b[2] + sin(s * 0.31) * 0.05, sin(s * 0.77 + 1.0) * 0.022)), b[1] + Vector3(0, 0.02 + 0.035 * sin(s * 0.9 + 0.6), 0))
