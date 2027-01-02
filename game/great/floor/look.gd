extends Control
## Pictures and films of the forest floor in the game's own look.
##   godot --resolution 1280x720 res://great/floor/look.tscn -- OUT_DIR "hour 9.5; cam X Z TOX TOY TOZ HIGH FOV; shot NAME; ..."
## HIGH is the eye's height over the ground. down X Z HIGH looks straight down. film NAME SECONDS walks (see _do).
var pix := PixelView.new()
var wood := ForestFloor.new()
var cam := Camera3D.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(pix)
	pix.view.add_child(wood)
	pix.view.add_child(cam)
	cam.near = 0.05
	cam.far = 200.0
	cam.current = true
	pix.use_camera(cam)
	(pix.ink.material_override as ShaderMaterial).shader = preload("res://great/floor/ink.gdshader")
	(pix.ink.material_override as ShaderMaterial).set_shader_parameter("spot", ForestFloor.picture("spot"))
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	var a := OS.get_cmdline_user_args()
	for w: String in a[1].split(";"):
		await _do(w.strip_edges().split(" ", false), a[0])
	get_tree().quit()


func _do(w: PackedStringArray, out: String) -> void:
	if w.is_empty():
		return
	match w[0]:
		"hour":
			wood.hour = float(w[1])
			wood.show_hour()
		"set":
			wood.set(w[1], float(w[2]))
			wood.show_hour()
		"cam":
			var at := Vector3(float(w[1]), 0, float(w[2]))
			at.y = wood.high(Vector2(at.x, at.z)) + float(w[6])
			var to := Vector3(float(w[3]), 0, float(w[5]))
			to.y = wood.high(Vector2(to.x, to.z)) + float(w[4])
			cam.fov = float(w[7])
			cam.look_at_from_position(at, to)
		"down":
			var p := Vector3(float(w[1]), 0, float(w[2]))
			p.y = wood.high(Vector2(p.x, p.z))
			cam.fov = 60.0
			cam.look_at_from_position(p + Vector3(0, float(w[3]), 0), p, Vector3.FORWARD)
		"foot":
			wood.feet = [Vector4(float(w[1]), wood.high(Vector2(float(w[1]), float(w[2]))), float(w[2]), 0.38)]
		"shot":
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join(w[1] + ".png"))
			var v := pix.view.get_viewport_rid()
			print(w[1], "  draws ", RenderingServer.viewport_get_render_info(v, 0, 1), "  triangles ", RenderingServer.viewport_get_render_info(v, 0, 0) if false else RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
					"  for the shade ", RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
