extends Node
## How fast the round world runs on a real graphics card, in Compatibility and in Forward+. One program, no words needed: it measures the first, starts itself again with the second, waits for
## it, shows both with big numbers and writes them into speed.txt beside the program. See pack.sh. Words for trying it out: -- quick DIR (few frames each, pictures of every place into DIR)

const PLACES := [
	["Green valley", "land", "green"],
	["Wide view from a mountain", "wood", "map 206177 42700; clear 26; look 180 -8 26", 10.0, Vector2.ZERO, 100.0],
	["Deep in the forest", "wood", "map 204508 44014; look 80 2 1.7", 10.0, Vector2(49.2, -8.7), 0.0]]
const WARM := 5.0
const LONG := 8.0
const NAMES := {gl_compatibility = "Compatibility", forward_plus = "Forward+", mobile = "Mobile"}

var box := CanvasLayer.new()
var note := Label.new()
var quick := ""
var second := false
var way := RenderingServer.get_current_rendering_method()
var got := []                                                 # [place, pictures a second, slowest hundredth, card ms, triangles, draws, MB]


func _ready() -> void:
	ProjectSettings.load_resource_pack("res://lands.pck")
	var a := OS.get_cmdline_user_args()
	second = a.has("second")
	if a.has("quick"):
		quick = a[a.find("quick") + 1]
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if quick == "":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	RenderingServer.global_shader_parameter_set("world_bent", PI / 300000.0)
	box.layer = 50
	add_child(box)
	note.add_theme_constant_override("outline_size", 10)
	note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	box.add_child(note)
	await get_tree().process_frame
	await get_tree().process_frame
	note.add_theme_font_size_override("font_size", int(_high() * 34))
	note.position = Vector2(40, 30) * _high()
	for i in PLACES.size():
		var p: Array = PLACES[i]
		note.text = "Speed test, part %d of %d: %s\nIt takes about two minutes. Please wait." % [i + 1 + (PLACES.size() if second else 0), PLACES.size() * 2, p[0]]
		await get_tree().process_frame
		if p[1] == "wood":
			await _wood(p)
		else:
			await _land(p)
	_keep()
	if second or quick != "":
		get_tree().quit()
		return
	note.text = "Part two starts now, in a window of its own."
	var child := OS.create_process(OS.get_executable_path(), ["--rendering-method", "forward_plus", "--rendering-driver", "vulkan", "--", "second"])
	Engine.max_fps = 4                                         # this one rests, and the card is free for the other
	var since := Time.get_ticks_msec()
	while child > 0 and OS.is_process_running(child):
		await get_tree().create_timer(0.5).timeout
		if Time.get_ticks_msec() - since > (300000 if not OS.get_cmdline_user_args().has("hurry") else 60000):
			OS.kill(child)                                     # it hangs: better half an answer than none
			break
	Engine.max_fps = 30
	DisplayServer.window_move_to_foreground()
	_show()


func _high() -> float:
	return get_window().size.y / 1080.0


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and (e as InputEventKey).keycode == KEY_ESCAPE:
		get_tree().quit()


func _wood(p: Array) -> void:
	var g: Node = (load("res://tests/forest/forest.tscn") as PackedScene).instantiate()
	g.by_hand = true
	add_child(g)
	await g.grown
	g.hour = p[3]
	await g._do(p[2])
	var from := Vector2(g.mx, g.mz)
	var looked: float = g.turn
	await _measure(p[0], g.view, func(t: float) -> void:
		g.clock = Time.get_ticks_msec() / 1000.0
		g.mx = from.x + p[4].x * t
		g.mz = from.y + p[4].y * t
		g.turn = looked + p[5] * t
		g._draw_world())
	g.queue_free()
	await get_tree().process_frame


func _land(p: Array) -> void:
	var view := PixelView.new()
	var world := Node3D.new()
	var cam := Camera3D.new()
	add_child(view)
	view.view.add_child(world)
	var land := Land.of(p[2])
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
	await _measure(p[0], view, func(t: float) -> void:          # 8 m a second along the land's own way
		var on := clampf(all * 0.3 + t * 64.0, 0.0, all - 30.0)
		var at := c.sample_baked(on, true)
		var to := c.sample_baked(on + 26.0, true)
		at.y = land.floor_at(at.x, at.z) + 2.4
		to.y = land.floor_at(to.x, to.z) + 2.6
		cam.look_at_from_position(at, to))
	view.queue_free()
	await get_tree().process_frame


## t goes from 0 to 1, once to get everything ready and once for the numbers: the time from picture to picture, and what the card itself says it needs for our small picture
func _measure(what: String, v: PixelView, go: Callable) -> void:
	var small: RID = v.view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(small, true)
	var took := PackedFloat32Array()
	var card := PackedFloat32Array()
	var warm := WARM if quick == "" else 0.1
	var long := LONG if quick == "" else 0.1
	var began := Time.get_ticks_usec()
	while (Time.get_ticks_usec() - began) / 1e6 < warm:
		go.call(clampf((Time.get_ticks_usec() - began) / 1e6 / warm, 0.0, 1.0))
		await get_tree().process_frame
	began = Time.get_ticks_usec()
	var last := began
	while (last - began) / 1e6 < long or took.size() < 6:
		go.call(clampf((last - began) / 1e6 / long, 0.0, 1.0))
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		took.append((now - last) / 1000.0)
		card.append(RenderingServer.viewport_get_measured_render_time_gpu(small))
		last = now
	if quick != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [quick, what.replace(" ", "_"), way])
	took.sort()
	card.sort()
	var tri := 0
	var draws := 0
	for kind in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		tri += RenderingServer.viewport_get_render_info(small, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		draws += RenderingServer.viewport_get_render_info(small, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	got.append([what, 1000.0 / took[took.size() / 2], 1000.0 / took[mini(int(took.size() * 0.99), took.size() - 1)], card[card.size() / 2], tri, draws, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])


func _passed_on(k: String) -> String:
	return OS.get_user_data_dir().path_join("speed_%s.json" % k)


func _keep() -> void:
	var about := "%s, %s, %d x %d, %s" % [NAMES.get(way, way), RenderingServer.get_video_adapter_name(), get_window().size.x, get_window().size.y, OS.get_processor_name()]
	var f := FileAccess.open(_passed_on("second" if second else "first"), FileAccess.WRITE)
	f.store_string(JSON.stringify({about = about, way = way, got = got}))
	f.close()
	if not second:                                             # so that an old one is never taken for the new
		DirAccess.remove_absolute(_passed_on("second"))
	if quick != "":
		print(_words([{about = about, got = got}]))


func _words(all: Array) -> String:
	var s := ""
	for one: Dictionary in all:
		s += one.about + "\n"
		for g: Array in one.got:
			s += "  %-28s %5.0f pictures a second, slowest hundredth %5.0f, the card needs %6.2f ms, %5d thousand triangles in %4d draws, %5.0f MB\n" % [g[0], g[1], g[2], g[3], g[4] / 1000, g[5], g[6]]
		s += "\n"
	return s


func _show() -> void:
	var all := [JSON.parse_string(FileAccess.get_file_as_string(_passed_on("first")))]
	var other: Variant = JSON.parse_string(FileAccess.get_file_as_string(_passed_on("second"))) if FileAccess.file_exists(_passed_on("second")) else null
	if other:
		all.append(other)
	var words := _words(all)
	if not other:
		words += "Forward+ did not run on this computer.\n"
	var wrote := ""
	for where: String in [OS.get_executable_path().get_base_dir(), OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP), OS.get_user_data_dir()]:
		var f := FileAccess.open(where.path_join("speed.txt"), FileAccess.WRITE)
		if f:
			f.store_string(words.replace("\n", "\r\n"))
			f.close()
			wrote = where.path_join("speed.txt")
			break
	note.hide()
	var k := _high()
	var back := ColorRect.new()
	back.color = Color(0.09, 0.075, 0.065)
	back.size = get_window().size
	box.add_child(back)
	var put := func(text: String, x: float, y: float, wide: float, size: int, col: Color, mid: bool) -> void:
		var l := Label.new()
		l.text = text
		l.position = Vector2(x, y) * k
		l.size = Vector2(wide, 10) * k
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if mid else HORIZONTAL_ALIGNMENT_LEFT
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", int(size * k))
		l.add_theme_color_override("font_color", col)
		back.add_child(l)
	var pale := Color(0.80, 0.74, 0.64)
	put.call("Pictures a second", 80, 50, 1700, 60, Color(0.96, 0.90, 0.78), false)
	for c in 2:
		put.call(["Compatibility", "Forward+"][c], 800 + c * 520, 170, 500, 48, pale, true)
	for i in PLACES.size():
		put.call(PLACES[i][0], 80, 300 + i * 190, 700, 48, pale, false)
		for c in 2:
			var fits: bool = c < all.size() and all[c].way == ["gl_compatibility", "forward_plus"][c]
			var n: float = all[c].got[i][1] if fits else 0.0
			put.call("%d" % roundi(n) if fits else "did not run", 800 + c * 520, 240 + i * 190 if fits else 300 + i * 190, 500, 130 if fits else 40, Color(0.62, 0.80, 0.50) if n >= 60.0 else Color(0.92, 0.74, 0.40) if n >= 30.0 else Color(0.88, 0.48, 0.38), true)
	put.call("60 or more is smooth. Please send a photo of this screen, or the file:\n%s\nEsc closes this." % wrote, 80, 880, 1700, 36, pale, false)
	if OS.get_cmdline_user_args().has("photo"):                # for trying it out where nobody looks
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_executable_path().get_base_dir().path_join("photo.png"))
		get_tree().quit()
