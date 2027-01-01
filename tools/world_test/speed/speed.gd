extends Node
## How fast the round world and our lands run on a real graphics card, in Compatibility and in Forward+. Started without anything it measures the first, starts itself again with the second,
## and then shows both. Writes speed.txt beside the program. See pack.sh. Words for trying it out: -- quick DIR (few frames each, pictures of every place into DIR)

const PLACES := [
	["round world: over a wood", "globe", "lonlat 10.5 47.8", "look 180 -7 32", 9.0, Vector2(0, 260)],
	["round world: coast from the sea", "globe", "lonlat -73.5 -33", "look 90 1.5 3", 15.5, Vector2(-260, 0)],
	["green valley", "green"], ["rainforest", "rainforest"], ["snow", "snow"], ["desert", "desert"]]
const WARM := 3.0
const LONG := 8.0

var view: PixelView
var world: Node3D
var cam: Camera3D
var land: Land
var note := Label.new()
var quick := ""
var second := false
var lines := PackedStringArray()


func _ready() -> void:
	ProjectSettings.load_resource_pack(OS.get_executable_path().get_base_dir().path_join("lands.pck"))
	var a := OS.get_cmdline_user_args()
	second = a.has("second")
	if a.has("quick"):
		quick = a[a.find("quick") + 1]
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if quick == "":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	RenderingServer.global_shader_parameter_set("world_bent", PI / 300000.0)
	var box := CanvasLayer.new()
	box.layer = 50
	add_child(box)
	note.add_theme_font_size_override("font_size", 24)
	note.add_theme_constant_override("outline_size", 8)
	note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	note.position = Vector2(24, 20)
	box.add_child(note)
	var way := RenderingServer.get_current_rendering_method()
	lines.append("%s, %s, window %s, %s" % [{"gl_compatibility": "Compatibility", "forward_plus": "Forward+"}.get(way, way), RenderingServer.get_video_adapter_name(), DisplayServer.window_get_size(), OS.get_processor_name()])
	for p: Array in PLACES:
		note.text = "%s\n%s\nThis takes about two minutes. Please don't touch anything." % [lines[0].get_slice(",", 0), p[0]]
		if p[1] == "globe":
			await _globe(p)
		else:
			await _land(p)
	_write()
	if quick != "":
		print("\n".join(lines))
		get_tree().quit()
	elif second:
		_show()
	else:
		OS.create_process(OS.get_executable_path(), ["--rendering-method", "forward_plus", "--rendering-driver", "vulkan", "--", "second"])
		get_tree().quit()


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and (e as InputEventKey).keycode == KEY_ESCAPE:
		get_tree().quit()


func _globe(p: Array) -> void:
	var g: Node = (load("res://tests/globe/globe_world.tscn") as PackedScene).instantiate()
	g.by_hand = true
	add_child(g)
	await g.grown
	g.hour = p[4]
	await g._do("%s;%s" % [p[2], p[3]])
	var from := Vector2(g.mx, g.mz)
	await _measure(p[0], g.view, func(t: float) -> void:
		g.mx = from.x + p[5].x * t
		g.mz = from.y + p[5].y * t
		g._draw_world())
	g.queue_free()
	await get_tree().process_frame


func _land(p: Array) -> void:
	view = PixelView.new()
	world = Node3D.new()
	cam = Camera3D.new()
	add_child(view)
	view.view.add_child(world)
	land = Land.of(p[1])
	land.ink = view.ink.material_override
	world.add_child(land)
	world.add_child(cam)
	cam.near = 0.05
	cam.far = 12000.0
	cam.fov = 64.0
	cam.make_current()
	view.use_camera(cam)
	await get_tree().process_frame
	land.show_hour(9.0)
	var c := Curve3D.new()
	c.bake_interval = 1.0
	for q in land.line:
		c.add_point(Vector3(q.x, 0.0, q.z))
	var all := c.get_baked_length()
	await _measure(p[0], view, func(t: float) -> void:                  # 8 m a second along the land's own way
		var on := clampf(all * 0.3 + t * 64.0, 0.0, all - 30.0)
		var at := c.sample_baked(on, true)
		var to := c.sample_baked(on + 26.0, true)
		at.y = land.floor_at(at.x, at.z) + 2.4
		to.y = land.floor_at(to.x, to.z) + 2.6
		cam.look_at_from_position(at, to))
	view.queue_free()
	await get_tree().process_frame


## t goes from 0 to 1. What counts is the time from picture to picture, and what the card itself says it needs for our small picture
func _measure(what: String, v: PixelView, go: Callable) -> void:
	var small: RID = v.view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(small, true)
	var took := PackedFloat32Array()
	var card := PackedFloat32Array()
	var warm := WARM if quick == "" else 0.0
	var long := LONG if quick == "" else 0.0
	var began := Time.get_ticks_usec()
	while (Time.get_ticks_usec() - began) / 1e6 < warm:
		go.call(0.0)
		await get_tree().process_frame
	began = Time.get_ticks_usec()
	var last := began
	var k := 0
	while (last - began) / 1e6 < long or k < 6:
		go.call(clampf((last - began) / 1e6 / maxf(long, 0.1), 0.0, 1.0))
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		took.append((now - last) / 1000.0)
		card.append(RenderingServer.viewport_get_measured_render_time_gpu(small))
		last = now
		k += 1
	if quick != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [quick, what.validate_filename().replace(" ", "_"), RenderingServer.get_current_rendering_method()])
	took.sort()
	card.sort()
	var mid := took[took.size() / 2]
	var bad := took[mini(int(took.size() * 0.99), took.size() - 1)]
	lines.append("  %-34s %6.0f pictures a second, slowest hundredth %5.0f   card %6.2f ms   %d triangles in %d draws" % [what, 1000.0 / mid, 1000.0 / bad, card[card.size() / 2],
		RenderingServer.viewport_get_render_info(small, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		RenderingServer.viewport_get_render_info(small, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])


func _file() -> String:
	return "user://speed.txt" if quick != "" else OS.get_executable_path().get_base_dir().path_join("speed.txt")


func _write() -> void:
	var before := FileAccess.get_file_as_string(_file()) if second else ""
	var f := FileAccess.open(_file(), FileAccess.WRITE)
	if f:
		f.store_string(before + "\n".join(lines) + "\n\n")
		f.close()


func _show() -> void:
	note.text = "Done. This also stands in speed.txt beside the program. Esc closes it.\n\n" + FileAccess.get_file_as_string(_file())
	note.add_theme_font_size_override("font_size", 18)
	var f := SystemFont.new()
	f.font_names = ["Consolas", "DejaVu Sans Mono", "monospace"]
	note.add_theme_font_override("font", f)
