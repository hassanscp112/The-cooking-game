class_name Warm
extends Node
## Before the game opens, everything that is painted is painted once, very small and unseen. The graphics card prepares each kind of paint
## the first time it needs it, and that takes up to a second: in here nobody waits for it in the middle of cooking. The card remembers
## it for the next start. It finds the shaders by itself, a new part has nothing to do for it.

const SLOW := 0.045              # a picture that took longer: something was prepared, one kind at a time from here on

var all := true                  # false: only the few pictures it takes to draw what already stands there
var air: Environment             # the air of the camp: fog is part of the paint
var done := 0.0                  # 0..1
var _view := SubViewport.new()
var _sun := DirectionalLight3D.new()
var _stand := Node3D.new()
var _cube := BoxMesh.new()


## every shader in the game
static func shaders(dir := "res://") -> PackedStringArray:
	var out := PackedStringArray()
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			if f != "tests/" and not f.begins_with("."):
				out.append_array(shaders(dir + f))
		elif f.ends_with(".gdshader"):
			out.append(dir + f)
	return out


func _ready() -> void:
	_view.size = Vector2i(64, 64)
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_DISABLED
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var c := Camera3D.new()
	c.environment = air
	_view.add_child(c)
	_view.add_child(_sun)
	var key := SpotLight3D.new()                              # as the first lantern: the only one that throws shadows
	key.shadow_enabled = true
	key.spot_range = 9.0
	key.spot_angle = 60.0
	key.position = Vector3(0, 0.5, 0.5)
	_view.add_child(key)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 0.8
	lamp.position = Vector3(-1.2, 0, -2.0)
	_view.add_child(lamp)
	_view.add_child(_stand)
	_cube.size = Vector3.ONE * 0.2
	_go()


func _go() -> void:
	if not all or DisplayServer.get_name() == "headless":
		for i in 5:
			await get_tree().process_frame
		queue_free()
		return
	var list := shaders()
	var paints: Array[Material] = [StandardMaterial3D.new()]
	(paints[0] as StandardMaterial3D).metallic_specular = 0.0
	(paints[0] as StandardMaterial3D).roughness = 1.0
	var flat: Array[ShaderMaterial] = []
	for f in list:
		var s: Shader = load(f)
		var m := ShaderMaterial.new()
		m.shader = s
		if s.get_mode() == Shader.MODE_SPATIAL:
			paints.append(m)
		elif s.get_mode() == Shader.MODE_CANVAS_ITEM:
			flat.append(m)
	for m in flat:
		var r := ColorRect.new()
		r.material = m
		r.size = Vector2(4, 4)
		_view.add_child(r)
	var at := 0
	var much := 1
	while at < paints.size():
		var n := mini(much, paints.size() - at)
		for i in n:
			_show(paints[at + i])
		var slow := false
		for sun in [true, false]:                             # by day and by night, see Night.high
			_sun.visible = sun
			var t := Time.get_ticks_usec()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			slow = slow or (Time.get_ticks_usec() - t) * 1e-6 > SLOW
		for x in _stand.get_children():
			x.free()
		at += n
		done = float(at) / paints.size()
		much = 1 if slow else mini(much * 2, 8)
	queue_free()


## by the lamp and away from it, one alone and many at once
func _show(m: Material) -> void:
	for x: float in [-1.2, 1.2]:
		var one := MeshInstance3D.new()
		one.mesh = _cube
		one.material_override = m
		one.position = Vector3(x, 0, -2.0)
		_stand.add_child(one)
		var many := MultiMeshInstance3D.new()
		many.multimesh = MultiMesh.new()
		many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		many.multimesh.use_colors = true
		many.multimesh.use_custom_data = true
		many.multimesh.mesh = _cube
		many.multimesh.instance_count = 1
		many.multimesh.set_instance_transform(0, Transform3D(Basis(), Vector3(x, 0.4, -2.0)))
		many.material_override = m
		_stand.add_child(many)
