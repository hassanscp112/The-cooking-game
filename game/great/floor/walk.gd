extends Control
## To walk and ride through the first forest, 200 x 200 m round its camp. WASD and mouse, Shift fast, Q on the horse's back and off it, C crouch, X sit, Space hop,
## 1 to 4 and N the hour, T lets the hour run, R lets a shower come, M another morning, B a week on, 5 to 0 places, P measures the speed.
##   walk.tscn -- OUT_DIR : walks by itself and takes pictures (the check)
const EYE := [1.65, 0.95, 0.72]                              # standing, crouching, sitting
const TIMES := [6.6, 11.0, 18.0, 19.3]
const RIDES := 2.35                                         # the eye on horseback
const STOPS := [["the brook", 1.5, -5.5, PI], ["the camp's place", 32.0, -40.0, 0.55], ["the dark part", 79.0, -148.0, 2.3], ["the light part", 75.0, 4.0, -0.75], ["the wet hollow", 48.0, -88.0, 0.2], ["the ford", -25.0, -36.0, 1.95]]      # keys 5 to 0: where, which way
var pix := PixelView.new()
var wood := ForestFloor.new()
var cam := Camera3D.new()
var at := Vector2(1.5, -5.5)
var yaw := PI
var pitch := -0.12
var eye := 1.65
var pose := 0
var feet_y := 0.0
var trod_at := Vector2.INF                                  # where the grass was last trodden down
var up_ := 0.0                                               # above the ground in a hop
var going := Vector2.ZERO
var fall := 0.0
var walked := 0.0
var left := false
var rides := false
var stems := {}                                              # trunks by squares of 8 m, or one would ask thousands
var runs := false
var text := Label.new()
var sounds := {}
var steps: Array[AudioStreamPlayer] = []
var in_grass: Array[AudioStreamPlayer] = []
var meadow := 0.0                                            # how much of a meadow lies round about, for the grasshoppers
var by_itself := Vector2.ZERO
var gallops := false
var ridden := 0.0
var heard := 0.0
var near := 30.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE                         # a Control as wide as the window swallows the mouse otherwise, and nobody can look round
	add_child(pix)
	pix.view.add_child(wood)
	pix.view.add_child(cam)
	cam.near = 0.05
	cam.far = 320.0
	cam.fov = 66.0
	cam.current = true
	pix.use_camera(cam)
	pix.view.msaa_3d = Viewport.MSAA_2X                       # blades of grass thinner than a dot sparkled while one walked
	var ink := pix.ink.material_override as ShaderMaterial
	ink.shader = preload("res://great/floor/ink.gdshader")
	wood.tell(ink)
	for t: Array in wood.told.stems:
		var k := Vector2i(floori(t[0] / 8.0), floori(t[1] / 8.0))
		stems[k] = stems.get(k, []) + [t]
	# 2048: the shade of crowns is most of what a picture costs the graphics card, and it goes with this number squared. Finer than 2048 a picture of 360 lines cannot show
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	text.position = Vector2(20, 16)
	text.add_theme_font_size_override("font_size", 17)
	text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	add_child(text)
	feet_y = _floor(at)
	_eye()
	wood.see(cam, true)
	_sounds()
	_begin()


func _begin() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 1:                                           # only the measuring of P, quickly: does it run through?
		pix.veiled = true                                      # drawn tiny, or it takes ten minutes without a graphics card
		RenderingServer.directional_shadow_atlas_set_size(256, true)
		await measure(0.01, a[0].path_join("speed.txt"))
		get_tree().quit()
	elif a.size() > 0:
		_check(a[0])
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _sounds() -> void:
	for k: String in ["birds", "stream", "wind", "crickets", "hoppers", "rain", "crowns"]:
		var p := "res://assets/great/%s/sound/%s.ogg" % ["air" if k == "crowns" else "floor", k]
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
	for k: String in ["step", "grass"]:
		for i in 9:
			var p := "res://assets/great/floor/sound/%s_%d.ogg" % [k, i]
			if ResourceLoader.exists(p):
				var n := AudioStreamPlayer.new()
				n.stream = load(p)
				add_child(n)
				(steps if k == "step" else in_grass).append(n)


func _loud(k: String, much: float, dt: float) -> void:
	if sounds.has(k):
		var n: AudioStreamPlayer = sounds[k]
		n.volume_db = linear_to_db(move_toward(db_to_linear(n.volume_db), maxf(much, 0.0001), dt * 0.5))


## what the feet stand on: the ground, or the fallen trunk, nobody has to walk round it
func _floor(p: Vector2) -> float:
	var h := wood.high(p)
	for l: Dictionary in wood.told.logs:
		var a := Vector3(l.a[0], l.a[1], l.a[2])
		var b := Vector3(l.b[0], l.b[1], l.b[2])
		var on := Vector2(a.x, a.z)
		var along := Vector2(b.x, b.z) - on
		var t := (p - on).dot(along) / along.length_squared()
		if t > 0.0 and t < 1.0:
			var off := (p - on - along * t).length()
			var r := lerpf(l.r[0], l.r[1], t)
			h = maxf(h, lerpf(a.y, b.y, t) + r * 0.95 - maxf(off - r * 0.5, 0.0) * 1.6)
	return h


## another day or hour, and what the hours before it have left behind: wet ground, dripping leaves
func _to(day: int, hour: float) -> void:
	wood.air.day = posmod(day, 365)
	wood.hour = hour
	wood.air.settle()
	wood.show_hour()


func _eye() -> void:
	cam.position = Vector3(at.x, feet_y + eye, at.y)
	cam.rotation = Vector3(pitch, yaw, 0)


## to somewhere else at once: waits until the forest stands there
func leap(x: float, z: float, way: float) -> void:
	at = Vector2(x, z); yaw = way; pitch = -0.08; going = Vector2.ZERO
	feet_y = _floor(at)
	_eye()
	wood.see(cam, true)


## _input, not _unhandled_input: nothing that lies over the picture may take the mouse away. Before giving a file away: hands.py, with a real mouse
func _input(e: InputEvent) -> void:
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
				_to(wood.air.day, TIMES[e.physical_keycode - KEY_1])
			KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0:
				var k: Array = STOPS[(e.physical_keycode - KEY_5) if e.physical_keycode != KEY_0 else 5]
				leap(k[1], k[2], k[3])
			KEY_N:
				_to(wood.air.day, 22.5)
			KEY_Q:
				rides = not rides
				pose = 0
			KEY_P:
				measure()
			KEY_T:
				runs = not runs
				wood.air.clock = runs
				wood.air.pace = 0.12                          # a day in a bit over three minutes
			KEY_R:
				wood.air.shower()
			KEY_M:                                              # the next day, same hour: its own weather
				_to(wood.air.day + 1, wood.hour)
			KEY_B:
				_to(wood.air.day + 7, wood.hour)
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


const PLACES := [[1.5, -6.0, PI, -0.12, 11.0], [79.0, -148.0, 2.3, -0.05, 11.0], [75.0, 4.0, -0.75, -0.05, 18.0], [48.0, -88.0, 0.2, -0.10, 6.6], [32.0, -40.0, 0.55, -0.05, 11.0], [1.5, -6.0, PI, -0.12, 13.0, 264]]      # where, which way, hour, day (or 21 August, which has mist at 6.6); the last one stands in the rain
var measuring := false


## stands at six places, in the picture as it is and in the one of 720 lines, and writes down how fast they were drawn
func measure(seconds := 4.0, to := "") -> void:
	if measuring:
		return
	measuring = true
	var v := pix.view.get_viewport_rid()
	var sync := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(v, true)
	var was := [at, yaw, pitch, wood.hour, pix.look, pose, wood.air.day]
	var out := PackedStringArray(["First forest, 200 x 200 m, speed", "%s, %s" % [RenderingServer.get_video_adapter_name(), OS.get_processor_name()], "window %s, %s" % [get_window().size, OS.get_name()], ""])
	for look: int in ([0, 2] if seconds > 0.5 or seconds == 0.0 else [0]):
		pix.choose(look, false)
		for k in PLACES.size():
			var p: Array = PLACES[k]
			at = Vector2(p[0], p[1]); yaw = p[2]; pitch = p[3]; pose = 0
			leap(p[0], p[1], p[2]); pitch = p[3]
			_to(p[5] if p.size() > 5 else 232, p[4])
			for i in (12 if seconds > 0.5 else 2):                                          # the first pictures of a new place don't count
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
	pix.choose(0, false)
	for k in ([1, 2, 3, 5] if seconds > 0.5 else [1] if seconds > 0.0 else []):                # what costs how much there: the same picture without one thing after the other
		var p: Array = PLACES[k]
		leap(p[0], p[1], p[2]); pitch = p[3]
		_to(p[5] if p.size() > 5 else 232, p[4])
		var full: float = await _card(v, minf(seconds, 1.5))
		out.append("place %d, 360 lines, %.1f ms of the graphics card. Without:" % [k + 1, full])
		var kinds := wood.by_paint()
		for name: String in kinds:
			for n: GeometryInstance3D in kinds[name]:
				n.visible = false
			out.append("    %5.1f ms less  %s" % [full - await _card(v, minf(seconds, 0.7)), name])
			if seconds < 0.5:
				print(Time.get_ticks_msec() / 1000, " s ", out[-1])
			for n: GeometryInstance3D in kinds[name]:
				n.visible = true
	for dots: int in ([4096, 1024] if seconds > 0.0 else []):   # and the shade drawn finer and coarser
		RenderingServer.directional_shadow_atlas_set_size(dots, true)
		leap(PLACES[1][0], PLACES[1][1], PLACES[1][2]); pitch = PLACES[1][3]
		out.append("place 2 with a shade of %d dots: %.1f ms" % [dots, await _card(v, minf(seconds, 1.5))])
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	for k in ([1, 2] if seconds > 0.0 else []):                 # and every dot asked once, twice, four times: what the calm edges of the grass cost
		leap(PLACES[k][0], PLACES[k][1], PLACES[k][2]); pitch = PLACES[k][3]
		_to(232, PLACES[k][4])
		for m in 3:
			pix.view.msaa_3d = m as Viewport.MSAA
			out.append("place %d, edges asked %d times: %.1f ms" % [k + 1, [1, 2, 4][m], await _card(v, minf(seconds, 1.5))])
	pix.view.msaa_3d = Viewport.MSAA_2X
	at = was[0]; yaw = was[1]; pitch = was[2]; pose = was[5]
	_to(was[6], was[3])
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


## how long the graphics card takes for a picture, the middle one of so many seconds
func _card(v: RID, seconds: float) -> float:
	for i in (8 if seconds > 0.5 else 2):
		await get_tree().process_frame
	var all := PackedFloat32Array()
	var end := Time.get_ticks_usec() + int(seconds * 1e6)
	while Time.get_ticks_usec() < end or all.size() < 3:
		await get_tree().process_frame
		all.append(RenderingServer.viewport_get_measured_render_time_gpu(v))
	all.sort()
	return all[all.size() / 2]


var result := ""


var alone := 0                                               # since when another window is in front, in real milliseconds
var rests := false


## behind another window or put away it draws nothing and makes no sound: the engine itself would go on and keep the graphics card busy. Measuring goes on
func _rest() -> bool:
	var seen := get_window().has_focus() or measuring or by_itself != Vector2.ZERO or not OS.get_cmdline_user_args().is_empty()
	if seen:
		alone = 0
	elif alone == 0:
		alone = Time.get_ticks_msec()
	var now := not seen and Time.get_ticks_msec() - alone > 400
	if now != rests:
		rests = now
		pix.view.render_target_update_mode = SubViewport.UPDATE_DISABLED if rests else SubViewport.UPDATE_ALWAYS
		RenderingServer.render_loop_enabled = not rests
		Engine.max_fps = 10 if rests else 0
		AudioServer.set_bus_mute(0, rests)
	return rests


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if _rest():
		return
	if measuring:
		text.text = "measuring ..."
		cam.position = Vector3(at.x, feet_y + EYE[0], at.y)
		cam.rotation = Vector3(pitch, yaw, 0)
		wood.see(cam)
		return
	var w := by_itself
	if by_itself == Vector2.ZERO:
		w = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if w != Vector2.ZERO and pose == 2:
		pose = 0
	var fast := (12.5 if Input.is_physical_key_pressed(KEY_SHIFT) or gallops else 5.5) if rides else 1.1 if pose == 1 else 4.4 if Input.is_physical_key_pressed(KEY_SHIFT) else 2.3
	var deep := clampf(-wood.over(at) / 0.6, 0.0, 1.0)
	going = going.lerp(w.limit_length(1.0).rotated(-yaw) * fast * lerpf(1.0, 0.45, deep), 1.0 - exp(-dt * (2.2 if rides else 11.0)))
	var was := at
	at += going * dt
	var c := Vector2i(floori(at.x / 8.0), floori(at.y / 8.0))
	for q in 9:
		for s: Array in stems.get(c + Vector2i(q % 3 - 1, q / 3 - 1), []):      # not through a trunk, but round it
			var to := at - Vector2(s[0], s[1])
			var room: float = s[2] * 0.55 + (0.55 if rides else 0.30)
			if to.length_squared() < room * room:
				at = Vector2(s[0], s[1]) + to.normalized() * room
	at = at.clamp(Vector2(-84, -148), Vector2(116, 52))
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
	if up_ == 0.0 and trod_at.distance_to(at) > 0.2 and going.length() > 0.2:
		trod_at = at
		wood.tread(at, going.normalized(), 0.60 if rides else 0.36, 1.0 if rides or pose > 0 else 0.85)
	ridden += going.length() * dt
	eye = lerpf(eye, RIDES if rides else EYE[pose], 1.0 - exp(-dt * 7.0))
	var bob := sin(ridden * 2.2) * 0.05 * clampf(going.length() / 6.0, 0.0, 1.0) if rides else sin(walked / 0.72 * PI) * 0.022 * clampf(going.length() / 2.0, 0.0, 1.0)
	cam.position = Vector3(at.x, feet_y + up_ + eye + bob, at.y)
	cam.rotation = Vector3(pitch, yaw, 0)
	wood.see(cam)
	var day := smoothstep(-4.0, 3.0, wood.air.high)            # birds begin before the sun is up
	heard -= dt
	if heard <= 0.0:                                           # how near the water is: looked for now and then
		heard = 0.4
		near = 30.0
		for k in 64:
			var far := 1.5 * pow(1.38, k / 8)
			if far < near and wood.over(at + Vector2.from_angle(k % 8 * TAU / 8.0) * far) < 0.0:
				near = far
		meadow = wood.turf(at)
		for k in 24:
			meadow += wood.turf(at + Vector2.from_angle(k % 8 * TAU / 8.0) * [5.0, 11.0, 20.0][k / 8]) * [0.9, 0.5, 0.2][k / 8]
		meadow = minf(meadow / 6.0, 1.0)
	var brook := clampf(1.0 - near / 24.0, 0.06, 1.0)
	_loud("stream", brook * brook * 0.55, dt)
	var w_: Dictionary = wood.air.now
	var blows := wood.air.gust_at(at)                         # the same gust that bends these crowns
	_loud("birds", day * 0.35 * (1.0 - 0.85 * wood.rain) * (1.0 - 0.5 * float(w_.dark)), dt)
	_loud("wind", 0.06 + 0.22 * blows, dt)
	_loud("crowns", 0.75 * maxf(blows - 0.10, 0.0), dt)        # the gust itself: first where it is, then here
	_loud("crickets", (1.0 - day) * 0.25 * (1.0 - wood.rain) * smoothstep(7.0, 14.0, float(w_.temp)), dt)
	_loud("hoppers", meadow * smoothstep(8.0, 28.0, wood.air.high) * 0.30 * (1.0 - wood.rain) * (1.0 - 0.7 * wood.wet) * (1.0 - 0.6 * float(w_.dark)) * smoothstep(15.0, 21.0, float(w_.temp)), dt)      # they sing in the sun, when the dew is gone
	_loud("rain", maxf(wood.rain * 0.5, smoothstep(0.1, 1.0, wood.air.leaf) * 0.10), dt)
	text.text = result if result else "WASD walk   Shift fast   Q on and off the horse (its speed and height, no horse to see yet)   Space hop   C crouch   X sit\n5 brook   6 the camp's place   7 dark part   8 light part   9 wet hollow   0 ford\n1 morning   2 midday   3 evening   4 dusk   N night   T time runs   R a shower   M the next day   B a week on\nP measures the speed, about two minutes, and writes speed.txt beside this program\nF11 full screen   H hide this   Esc mouse, again: quit\n%s, %02d:%02d, %s   %d pictures a second" % [wood.air.date(), int(wood.hour), int(fmod(wood.hour, 1.0) * 60.0), wood.air.words(), Engine.get_frames_per_second()]


## a foot comes down: the loose leaves give way there, and it is heard
func _tread(hard: float) -> void:
	left = not left
	var aside := Vector2(0.11 if left else -0.11, -0.12).rotated(-yaw)
	var p := at + aside
	wood.feet.push_front(Vector4(p.x, wood.high(p), p.y, 0.34))
	wood.feet.resize(mini(wood.feet.size(), 4))
	if steps.is_empty() or wood.over(p) < 0.0:
		return
	var s: AudioStreamPlayer = (in_grass if randf() < smoothstep(0.25, 0.75, wood.turf(p)) and in_grass else steps).pick_random()
	s.volume_db = linear_to_db(0.5 * hard * lerpf(1.0, 0.55, wood.wet))
	s.pitch_scale = randf_range(0.92, 1.08) * lerpf(1.0, 0.88, wood.wet)      # wet leaves are softer
	s.play()


## walks a bit, measures, then gallops right across the land and writes down the longest wait of any picture (drawing left out: here is no graphics card)
func _check(out: String) -> void:
	for i in 3:
		await get_tree().process_frame
	_shot(out, "walk_0")
	RenderingServer.render_loop_enabled = false                # needs --fixed-fps 60
	by_itself = Vector2(0, -1)
	for i in 180:
		await get_tree().process_frame
	print("stands at ", at, "  feet ", feet_y, "  sounds ", sounds.size(), " ", steps.size(), " ", in_grass.size())
	rides = true
	gallops = true
	for leg: Array in [[-60.0, 45.0, 5.69], [110.0, 40.0, 0.6], [100.0, -140.0, 2.36]]:
		leap(leg[0], leg[1], leg[2])
		for i in 5:
			await get_tree().process_frame
		wood.longest = 0
		var from := at
		var all := PackedInt32Array()
		var late := 0
		var last := Time.get_ticks_usec()
		for i in 60 * 12:
			yaw += sin(i * 0.02) * 0.01
			await get_tree().process_frame
			RenderingServer.free_rid(RenderingServer.instance_create())      # makes the engine take in what is new, as every drawn picture does; else it piles up
			var now := Time.get_ticks_usec()
			if i:                                                   # the first one still has the leap in it
				all.append(now - last)
			if now - last > 14000 and OS.has_environment("WHY"):
				print("  ", i, " ", now - last - 6000, " ", wood.took)
			last = now
			var here := Vector2i(floori((at.x - float(wood.told.x0)) / 32.0), floori((at.y - float(wood.told.z0)) / 32.0))
			if wood.tiles[here].near != 2:
				late += 1
			OS.delay_usec(6000)                                       # as if the picture took its time
		all.sort()
		print("rode from ", from, " to ", at, "  middle ", all[all.size() / 2] - 6000, " us, slowest in a hundred ", all[int(all.size() * 0.99)] - 6000, ", slowest ", all[-1] - 6000, ", longest job ", wood.longest, ", pictures without the fine floor ", late)
	gallops = false
	rides = false
	by_itself = Vector2.ZERO
	RenderingServer.render_loop_enabled = true
	await measure(0.0, out.path_join("speed.txt"))
	print(result)
	get_tree().quit()


func _shot(out: String, n: String) -> void:
	get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
