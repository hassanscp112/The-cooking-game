extends Control
## To walk through the first 20 x 20 m. WASD and mouse, Shift fast, C crouch, X sit, Space hop, 1 to 4 the hour, T lets the hour run, R rain.
##   walk.tscn -- OUT_DIR : walks by itself and takes pictures (the check)
const EYE := [1.65, 0.95, 0.72]                              # standing, crouching, sitting
const TIMES := [7.1, 11.0, 17.6, 19.1]
const LIMIT := 15.0
var pix := PixelView.new()
var wood := ForestFloor.new()
var cam := Camera3D.new()
var at := Vector2(1.5, -5.5)
var yaw := PI
var pitch := -0.12
var eye := 1.65
var pose := 0
var feet_y := 0.0
var up_ := 0.0                                               # above the ground in a hop
var going := Vector2.ZERO
var fall := 0.0
var walked := 0.0
var left := false
var runs := false
var raining := false
var text := Label.new()
var sounds := {}
var steps: Array[AudioStreamPlayer] = []
var by_itself := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(pix)
	pix.view.add_child(wood)
	pix.view.add_child(cam)
	cam.near = 0.05
	cam.far = 200.0
	cam.fov = 66.0
	cam.current = true
	pix.use_camera(cam)
	var ink := pix.ink.material_override as ShaderMaterial
	ink.shader = preload("res://great/floor/ink.gdshader")
	ink.set_shader_parameter("spot", ForestFloor.picture("spot"))
	ink.set_shader_parameter("gaps", ForestFloor.picture("gaps"))
	ink.set_shader_parameter("high_map", wood.high_map)
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	text.position = Vector2(20, 16)
	text.add_theme_font_size_override("font_size", 17)
	text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	add_child(text)
	feet_y = _floor(at)
	_sounds()
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_check(a[0])
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _sounds() -> void:
	for k: String in ["birds", "stream", "wind", "crickets", "rain"]:
		var p := "res://assets/great/floor/sound/%s.ogg" % k
		if not ResourceLoader.exists(p):
			continue
		var s: AudioStreamOggVorbis = load(p)
		s.loop = true
		var n := AudioStreamPlayer.new()
		n.stream = s
		n.volume_db = -60.0
		add_child(n)
		n.play()
		sounds[k] = n
	for i in 9:
		var p := "res://assets/great/floor/sound/step_%d.ogg" % i
		if ResourceLoader.exists(p):
			var n := AudioStreamPlayer.new()
			n.stream = load(p)
			add_child(n)
			steps.append(n)


func _loud(k: String, much: float, dt: float) -> void:
	if sounds.has(k):
		var n: AudioStreamPlayer = sounds[k]
		n.volume_db = linear_to_db(move_toward(db_to_linear(n.volume_db), maxf(much, 0.0001), dt * 0.5))


## what the feet stand on: the ground, or the fallen trunk, nobody has to walk round it
func _floor(p: Vector2) -> float:
	var h := wood.high(p)
	var a := Vector3(wood.told.log[0][0], wood.told.log[0][1], wood.told.log[0][2])
	var b := Vector3(wood.told.log[1][0], wood.told.log[1][1], wood.told.log[1][2])
	var on := Vector2(a.x, a.z)
	var along := Vector2(b.x, b.z) - on
	var t := (p - on).dot(along) / along.length_squared()
	if t > 0.0 and t < 1.0:
		var off := (p - on - along * t).length()
		var r := lerpf(0.34, 0.21, t)
		h = maxf(h, lerpf(a.y, b.y, t) + r * 0.95 - maxf(off - r * 0.5, 0.0) * 1.6)
	return h


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.0024
		pitch = clampf(pitch - e.relative.y * 0.0024, -1.5, 1.4)
	elif e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and not e.echo:
		if measuring:
			return
		result = ""
		match e.physical_keycode:
			KEY_ESCAPE:
				if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
					get_tree().quit()
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_1, KEY_2, KEY_3, KEY_4:
				wood.hour = TIMES[e.physical_keycode - KEY_1]
				wood.show_hour()
			KEY_P:
				measure()
			KEY_T:
				runs = not runs
			KEY_R:
				raining = not raining
			KEY_C:
				pose = 0 if pose == 1 else 1
			KEY_X:
				pose = 0 if pose == 2 else 2
			KEY_H:
				text.visible = not text.visible
			KEY_F11:
				var full := get_window().mode == Window.MODE_FULLSCREEN
				get_window().mode = Window.MODE_WINDOWED if full else Window.MODE_FULLSCREEN
			KEY_SPACE:
				if up_ <= 0.0:
					pose = 0
					fall = 3.4


const PLACES := [[1.5, -6.0, PI, -0.12, 11.0], [-2.2, -5.6, 2.55, -0.14, 11.0], [7.5, 2.5, 0.45, -0.10, 7.1], [1.0, 3.2, 2.57, -0.35, 17.6]]      # where, which way, hour
var measuring := false


## stands at four places, in the picture as it is and in the one of 720 lines, and writes down how fast they were drawn
func measure(seconds := 4.0, to := "") -> void:
	if measuring:
		return
	measuring = true
	var v := pix.view.get_viewport_rid()
	var sync := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(v, true)
	var was := [at, yaw, pitch, wood.hour, pix.look, pose]
	var out := PackedStringArray(["First forest floor, speed", "%s, %s" % [RenderingServer.get_video_adapter_name(), OS.get_processor_name()], "window %s, %s" % [get_window().size, OS.get_name()], ""])
	for look: int in [0, 2]:
		pix.choose(look, false)
		for k in PLACES.size():
			var p: Array = PLACES[k]
			at = Vector2(p[0], p[1]); yaw = p[2]; pitch = p[3]; pose = 0
			feet_y = _floor(at)
			wood.hour = p[4]
			wood.show_hour()
			for i in (12 if seconds > 0.0 else 2):                                          # the first pictures of a new place don't count
				await get_tree().process_frame
			if k == 0:
				out.append("%s, drawn at %s" % [PixelView.LOOKS[look].title, pix.view.size])
			var all := PackedFloat32Array()
			var card := 0.0
			var last := Time.get_ticks_usec()
			var end := last + int(seconds * 1e6)
			while last < end or all.size() < 2:
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				all.append((now - last) / 1000.0)
				card += RenderingServer.viewport_get_measured_render_time_gpu(v)
				last = now
			var sum := 0.0
			for x in all:
				sum += x
			all.sort()
			out.append("  place %d: %5.1f pictures a second, slowest in a hundred %5.1f ms, graphics card %5.1f ms, %d triangles and %d for the shade, %d draws" % [k + 1, 1000.0 * all.size() / sum, all[int(all.size() * 0.99)], card / all.size(),
					RenderingServer.viewport_get_render_info(v, 0, 1), RenderingServer.viewport_get_render_info(v, 1, 1), RenderingServer.viewport_get_render_info(v, 0, 2)])
	at = was[0]; yaw = was[1]; pitch = was[2]; wood.hour = was[3]; pose = was[5]
	wood.show_hour()
	pix.choose(was[4], false)
	DisplayServer.window_set_vsync_mode(sync)
	RenderingServer.viewport_set_measure_render_time(v, false)
	var file := to if to else OS.get_executable_path().get_base_dir().path_join("speed.txt")
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f == null:                                             # a folder one may not write to
		file = OS.get_user_data_dir().path_join("speed.txt")
		f = FileAccess.open(file, FileAccess.WRITE)
	f.store_string("\n".join(out) + "\n")
	f.close()
	result = "\n".join(out) + "\n\nwritten to " + file + "     (any key)"
	measuring = false


var result := ""


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if measuring:
		text.text = "measuring ..."
		cam.position = Vector3(at.x, feet_y + EYE[0], at.y)
		cam.rotation = Vector3(pitch, yaw, 0)
		return
	var w := by_itself
	if by_itself == Vector2.ZERO:
		w = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if w != Vector2.ZERO and pose == 2:
		pose = 0
	var fast := 1.1 if pose == 1 else 4.4 if Input.is_physical_key_pressed(KEY_SHIFT) else 2.3
	var deep := clampf(-wood.over(at) / 0.6, 0.0, 1.0)
	going = going.lerp(w.limit_length(1.0).rotated(-yaw) * fast * lerpf(1.0, 0.45, deep), 1.0 - exp(-dt * 11.0))
	var was := at
	at += going * dt
	for s: Array in wood.told.stems:                          # not through a trunk
		var to := at - Vector2(s[0], s[1])
		var room: float = s[2] * 0.5 + 0.30
		if to.length_squared() < room * room:
			at = Vector2(s[0], s[1]) + to.normalized() * room
	at = at.clamp(Vector2.ONE * -LIMIT, Vector2.ONE * LIMIT)
	feet_y = lerpf(feet_y, _floor(at), 1.0 - exp(-dt * 14.0))
	fall -= 11.0 * dt
	var high_was := up_
	up_ = maxf(up_ + fall * dt, 0.0)
	if high_was > 0.0 and up_ == 0.0:
		_tread(1.3)
	walked += was.distance_to(at) if up_ == 0.0 else 0.0
	if walked > (0.95 if fast > 3.0 else 0.72):
		walked = 0.0
		_tread(0.6 if pose == 1 else 1.0)
	eye = lerpf(eye, EYE[pose], 1.0 - exp(-dt * 7.0))
	var bob := sin(walked / 0.72 * PI) * 0.022 * clampf(going.length() / 2.0, 0.0, 1.0)
	cam.position = Vector3(at.x, feet_y + up_ + eye + bob, at.y)
	cam.rotation = Vector3(pitch, yaw, 0)
	if runs:
		wood.hour += dt * 0.12
		if wood.hour > 19.6:
			wood.hour = 5.4
	wood.rain = move_toward(wood.rain, float(raining), dt * 0.25)
	wood.wet = move_toward(wood.wet, float(raining), dt * (0.14 if raining else 0.008))      # wet fast, dry slowly
	if runs or (wood.rain > 0.0 and wood.rain < 1.0) or not raining:
		wood.show_hour()
	var day := smoothstep(5.2, 6.6, wood.hour) * (1.0 - smoothstep(18.2, 19.4, wood.hour))
	var brook := clampf(1.0 - (at.x + 5.0) / 20.0, 0.12, 1.0)
	_loud("stream", brook * brook * 0.55, dt)
	_loud("birds", day * 0.35 * (1.0 - 0.85 * wood.rain), dt)
	_loud("wind", 0.16 + 0.1 * wood.rain, dt)
	_loud("crickets", (1.0 - day) * 0.25 * (1.0 - wood.rain), dt)
	_loud("rain", wood.rain * 0.5, dt)
	text.text = result if result else "WASD walk   Shift fast   Space hop   C crouch   X sit\n1 morning   2 midday   3 evening   4 dusk   T time runs   R rain\nP measures the speed, about 40 seconds, and writes speed.txt beside this program\nF11 full screen   H hide this   Esc mouse, again: quit\n%02d:%02d   %d pictures a second" % [int(wood.hour), int(fmod(wood.hour, 1.0) * 60.0), Engine.get_frames_per_second()]


## a foot comes down: the loose leaves give way there, and it is heard
func _tread(hard: float) -> void:
	left = not left
	var aside := Vector2(0.11 if left else -0.11, -0.12).rotated(-yaw)
	var p := at + aside
	wood.feet.push_front(Vector4(p.x, wood.high(p), p.y, 0.34))
	wood.feet.resize(mini(wood.feet.size(), 4))
	if steps.is_empty() or wood.over(p) < 0.0:
		return
	var s: AudioStreamPlayer = steps.pick_random()
	s.volume_db = linear_to_db(0.5 * hard * lerpf(1.0, 0.55, wood.wet))
	s.pitch_scale = randf_range(0.92, 1.08) * lerpf(1.0, 0.88, wood.wet)      # wet leaves are softer
	s.play()


func _check(out: String) -> void:
	for i in 4:
		await get_tree().process_frame
	_shot(out, "walk_0")
	RenderingServer.render_loop_enabled = false                # needs --fixed-fps 60
	by_itself = Vector2(0, -1)
	var least := 99.0
	for i in 240:
		await get_tree().process_frame
		for s: Array in wood.told.stems:
			least = minf(least, at.distance_to(Vector2(s[0], s[1])) - s[2] * 0.5)
	print("stands at ", at, "  feet ", feet_y, "  nearest to a trunk ", least, "  steps ", wood.feet.size(), "  sounds ", sounds.size(), " ", steps.size())
	pitch = -0.7
	RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	await get_tree().process_frame
	_shot(out, "walk_1")
	raining = true
	by_itself = Vector2.ZERO
	pitch = -0.15
	RenderingServer.render_loop_enabled = false
	for i in 600:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await get_tree().process_frame
	_shot(out, "walk_2")
	await measure(0.0, out.path_join("speed.txt"))
	await get_tree().process_frame
	await get_tree().process_frame
	_shot(out, "walk_3")
	print(result)
	get_tree().quit()


func _shot(out: String, n: String) -> void:
	get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
