extends Node3D
## What only the savanna has and what moves in it: the long grass.

var land: Land
var straw: Straw


func _init(of: Land) -> void:
	land = of
	name = "own"
	straw = Straw.new(of)
	add_child(straw)
	if of.ink:                                               # a line belongs to its thing: where grass stands before that, no line is seen either
		var s := Shader.new()
		s.code = of.ink.shader.code.replace("depth_test_disabled, ", "").replace("	ALBEDO = ink_color;", "	ALBEDO = ink_color;\n	DEPTH = textureLod(scene_depth, uv, 0.0).r * 1.01;")
		of.ink.shader = s
	for what: String in ["bushes", "low", "twigs", "leaves"]:         # thin things full of holes, drawn after the ink's picture of the depth is taken: no line round every leaf
		var m := of.mat(what)
		var s := Shader.new()
		s.code = m.shader.code.replace("#include \"light", "#include \"res://lands/light").replace("render_mode unshaded, ", "render_mode unshaded, blend_mix, depth_draw_always, ").replace("	ALBEDO = through_air", "	ALPHA = 1.0;\n	ALBEDO = through_air")
		m.shader = s
		m.render_priority = -90


## the mirror in the waterhole is only taken while one can see the water
func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and land.glass:
		var at: Vector3 = land.spots.pool
		var d := cam.global_position.distance_to(at)
		var seen := d < 34.0 or d < 120.0 and (-cam.global_basis.z).angle_to(at - cam.global_position) < deg_to_rad(cam.fov) * 0.9 + asin(minf(34.0 / d, 1.0))
		land.glass.render_target_update_mode = SubViewport.UPDATE_ALWAYS if seen else SubViewport.UPDATE_DISABLED


func hour(_now: Dictionary) -> void:
	if land.ink:                                             # over a wide plain every small rise would draw a line to the edge of the world
		(func() -> void:
			land.ink.set_shader_parameter("fade_start", 14.0)
			land.ink.set_shader_parameter("fade_end", 44.0)).call_deferred()
