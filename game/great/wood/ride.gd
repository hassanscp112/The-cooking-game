extends "res://great/floor/walk.gd"
## On horseback through the whole first forest, 6.6 x 6.6 km. W rides, A and D turn, Shift gallops, the mouse looks round. E off the horse and on again. 5 to 0 places,
## 1 to 4 and N the hour, T lets it run, R a shower, M and B other days, G the horse goes along the road by itself, P measures the speed (two minutes).
##   ride.tscn -- OUT_DIR road [FROM TO] : gallops along the road by itself, without drawing, and says how long it all took
##   ride.tscn -- OUT_DIR speed [SECONDS] : what P does
##   ride.tscn -- OUT_DIR look WHERE ... : pictures as one sees them who rides there: so many metres along the road, or GOAL:HOUR, or STEPS@ROAD:HOUR : a picture after so many steps of a gallop
const SEAT := 2.24                                           # the eye over the ground when one sits in the saddle
const TO_GO := 10.5
const GOALS := [["the camp", 0, 1.0], ["the village's place", 1, 1.0], ["the river", 2, 1.0], ["the wide hill", Vector2(666, 1030), -2.3], ["the sea bay", 3, 1.0], ["the deep wood", Vector2(866, -2670), 0.6]]


## what the horse asks of the land (mount.gd)
class Ground extends RefCounted:
	var wood: GreatWood

	func floor_at(x: float, z: float) -> float:
		return wood.stand(Vector2(x, z))

	func deep(x: float, z: float) -> float:
		return maxf(0.0, -wood.over(Vector2(x, z)))

	func deck(x: float, z: float) -> Array:
		var b := wood.bridge_at(Vector2(x, z))
		var h := b.under(Vector2(x, z)) if b else Vector2(NAN, 0)
		return [] if is_nan(h.x) else [h.x, h.y]

	func walls(x: float, z: float) -> float:                     # the rail, for one who stands beside the bridge
		var b := wood.bridge_at(Vector2(x, z))
		var h := b.under(Vector2(x, z), 4.0) if b else Vector2(NAN, 0)
		return INF if is_nan(h.x) or h.y < ForestBridge.HALF else h.y - ForestBridge.HALF

	func trunks(x: float, z: float, r: float) -> PackedVector3Array:
		var o := wood.trunks(Vector2(x, z), r)
		for i in o.size():
			o[i].z *= 0.55                                      # thick at breast height, and its foot is wider
		return o


var great: GreatWood
var mount := preload("res://great/wood/mount.gd").new()
var horse: Node3D
var road := PackedVector2Array()
var marks := PackedInt32Array([0, 0, 0, 0])                    # where on the road the camp, the village, the view over the river and the bay lie
var along := false                                           # the horse goes along the road by itself
var back := false                                            # the other way
var _on := 0                                                 # where on the road it is
var mounting := 1.0
var _whoa := false
var _from := Vector3.ZERO
var _bob := 0.0
var _trod := [Vector2.INF, Vector2.INF]
var _hoofs: Array[AudioStreamPlayer] = []


func _init() -> void:
	wood.free()
	wood = GreatWood.new()
	great = wood
	rides = true
	pitch = -0.05


func _ready() -> void:
	if GreatWood.found() == null:                              # somebody took the program along without the file beside it
		text.text = "wood_maker.dll is missing.\n\nThis forest needs both files in the same folder:\n" + OS.get_executable_path().get_file() + "\nwood_maker.dll"
		text.position = Vector2(60, 60)
		text.add_theme_font_size_override("font_size", 28)
		add_child(text)
		for f: Callable in [set_process, set_process_input, set_process_unhandled_input]:
			f.call(false)
		return
	var g := Ground.new()
	g.wood = great
	mount.land = g
	super()


func _begin() -> void:
	cam.far = 12500.0
	for p: Array in great.told.road:
		road.append(Vector2(p[0], p[1]))
	marks[0] = _nearest(Vector2(24, -52))
	marks[1] = _nearest(Vector2(-1281, -1290))
	marks[2] = marks[0] - 900
	marks[3] = road.size() - 30
	if ResourceLoader.exists("res://assets/horse/horse.glb"):
		_horse()
	leap_to(0)
	var a := OS.get_cmdline_user_args()
	if a.is_empty():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_tests(a)


func _horse() -> void:
	horse = (load("res://horse/horse.gd") as GDScript).new()
	horse.dress("brown", ["Packs", "Collar"])
	horse.also(horse.bones.bones, "res://assets/horse/saddle.glb", "res://assets/horse/saddle.png")
	for n: MeshInstance3D in horse.find_children("*", "MeshInstance3D", true, false):
		var m := ShaderMaterial.new()
		m.shader = preload("res://great/wood/fur.gdshader")
		m.set_shader_parameter("paint", (n.material_override as ShaderMaterial).get_shader_parameter("paint"))
		great.tell(m)
		n.material_override = m
	horse.ground = func(p: Vector3) -> float: return great.stand(Vector2(p.x, p.z))
	horse.led = func(_dt: float) -> void:
		horse.position = Vector3(mount.at.x, great.stand(mount.at), mount.at.y)
		horse.yaw = mount.yaw
		horse.speed = mount.v
		horse._turning = mount.turning
	horse.set_process(false)
	horse.stepped.connect(_hoof)
	pix.view.add_child(horse)
	for n in 5:
		var s := AudioStreamPlayer.new()
		s.stream = load("res://assets/sound/hoof_%d.ogg" % n)
		add_child(s)
		_hoofs.append(s)


func _hoof(_foot: int, hard: float) -> void:
	if _hoofs.is_empty() or not (rides or mount.at.distance_to(at) < 30.0):
		return
	var s: AudioStreamPlayer = _hoofs.pick_random()
	var wooden: bool = mount.land.deck(mount.at.x, mount.at.y).size() > 0
	s.volume_db = linear_to_db(clampf(0.06 + hard * 0.11, 0.02, 0.4)) + (5.0 if wooden else 0.0)      # the forest's road is soft
	s.pitch_scale = randf_range(0.82, 1.0) * (0.85 if wooden else 0.9)
	s.play()


func _nearest(p: Vector2) -> int:
	var best := 0
	for i in road.size():
		if road[i].distance_squared_to(p) < road[best].distance_squared_to(p):
			best = i
	return best


func _floor(p: Vector2) -> float:
	return great.stand(p)


## to one of the places: on the road, looking along it, or somewhere in the land
func leap_to(n: int) -> void:
	var g: Array = GOALS[n]
	if g[1] is Vector2:
		leap(g[1].x, g[1].y, g[2])
	else:
		var i := marks[g[1]]
		var d := road[mini(i + 8, road.size() - 1)] - road[mini(i + 8, road.size() - 1) - 8]
		leap(road[i].x, road[i].y, atan2(-d.x, -d.y))
	_on = _nearest(at)


func leap(x: float, z: float, way: float) -> void:
	super(x, z, way)
	mount.stands(at, way)
	if not rides or true:
		rides = true
		mounting = 1.0
		_whoa = false
	if horse:
		horse.stand_at(Vector3(at.x, feet_y, at.y), way)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and not measuring:
		var k: int = e.physical_keycode
		if k == KEY_E or k == KEY_Q:
			result = ""
			_up_or_down()
			return
		if k == KEY_G:
			along = not along and rides
			_on = _nearest(mount.at)
			back = absf(angle_difference(mount.yaw, _way(_on, false))) > PI / 2
			return
		if k >= KEY_5 and k <= KEY_9 or k == KEY_0:
			result = ""
			along = false
			leap_to(k - KEY_5 if k != KEY_0 else 5)
			return
		if rides and k in [KEY_C, KEY_X, KEY_SPACE]:
			return
	super(e)


func _way(i: int, to_start: bool) -> float:
	var d := road[mini(i + 4, road.size() - 1)] - road[maxi(i - 4, 0)]
	return atan2(-d.x, -d.y) if not to_start else atan2(d.x, d.y)


func _up_or_down() -> void:
	along = false
	if rides:
		_whoa = true
	elif at.distance_to(mount.at) < 3.2:
		rides = true
		pose = 0
		mounting = 0.0
		_from = cam.position
	else:                                                     # it has come after you: nobody has to look for it in the wood
		for k in 24:
			var q := at + Vector2.from_angle(TAU * k / 8.0 + 0.4) * (1.7 + k / 8)
			mount._asked = Vector2.INF
			mount.stands(q, yaw)
			if mount.room(q) > 0.75:
				break
		if horse:
			horse.stand_at(Vector3(mount.at.x, great.stand(mount.at), mount.at.y), yaw)


func _down() -> void:
	_whoa = false
	rides = false
	var side := Vector2(cos(mount.yaw), -sin(mount.yaw))
	at = mount.at + side * (-1.1 if mount.room(mount.at - side * 1.1) >= mount.room(mount.at + side * 1.1) else 1.1)
	going = Vector2.ZERO
	feet_y = _floor(at)


## the keys as somebody would press them who rides along the road
func _along_keys() -> Vector2:
	var d := -1 if back else 1
	for n in range(_on, clampi(_on + 12 * d, 0, road.size() - 1), d):
		if mount.at.distance_squared_to(road[n]) < mount.at.distance_squared_to(road[_on]):
			_on = n
	var ahead := clampi(_on + d * int(4.0 + absf(mount.v) * 0.55), 0, road.size() - 1)
	if absi(ahead - _on) < 4:
		return Vector2.ZERO
	var to := road[ahead] - mount.at
	var off := angle_difference(mount.yaw, atan2(-to.x, -to.y))
	return Vector2(clampf(-off * 1.8, -1.0, 1.0) if absf(off) > 0.03 else 0.0, -1.0)


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	if _rest() or measuring and not along:
		if measuring:
			text.text = "measuring ..."
			_sit(0.0)
			wood.see(cam)
		return
	go(dt)
	wood.see(cam)
	_hear(dt)
	_says()
	if measuring:
		text.text = "measuring ..."


func _says() -> void:
	text.text = result if result else "W rides   A D turn   Shift gallops   the mouse looks round   E off the horse and on again   G the horse follows the road by itself\n5 camp   6 village's place   7 river   8 wide hill   9 sea bay   0 deep wood\n1 morning   2 midday   3 evening   4 dusk   N night   T time runs   R a shower   M the next day   B a week on\nP measures the speed, about two minutes, and writes speed.txt beside this program\nF11 full screen   H hide this   Esc mouse, again: quit\n%s, %02d:%02d, %s   %d pictures a second" % [wood.air.date(), int(wood.hour), int(fmod(wood.hour, 1.0) * 60.0), wood.air.words(), Engine.get_frames_per_second()]


func go(dt: float) -> void:
	var w := Vector2.ZERO
	var fast := gallops
	if along:
		w = _along_keys()
	if not measuring and OS.get_cmdline_user_args().is_empty():
		var k := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		fast = Input.is_physical_key_pressed(KEY_SHIFT)
		if along and k != Vector2.ZERO and k.y >= 0.0:            # a hand on the reins
			along = false
		if not along:
			w = k
	if rides:
		if mounting < 1.0:
			mounting = minf(1.0, mounting + dt / 0.95)
			w = Vector2.ZERO
		var was := mount.means
		mount.step(w, fast, _whoa, dt)
		yaw += angle_difference(was, mount.means)               # the eyes stay on the way while the horse goes round a trunk
		at = mount.at
		feet_y = great.stand(at)
		if _whoa and absf(mount.v) < 2.4:
			_down()
	else:
		mount.step(Vector2.ZERO, false, true, dt)
		_walks(w, fast, dt)
	for who: Array in ([[mount.at, mount.ahead() * signf(mount.v), 0.55, absf(mount.v) > 0.2]] + ([] if rides else [[at, going.normalized(), 0.36, up_ == 0.0 and going.length() > 0.2]])):      # high grass lies down where the horse goes, and where one walks
		var k := int(who[2] == 0.36)
		if who[3] and _trod[k].distance_to(who[0]) > 0.2:
			_trod[k] = who[0]
			wood.tread(who[0], who[1], who[2], 1.0)
	if horse:
		horse.reined = rides
		horse.frame(dt)
	_sit(dt)


func _walks(w: Vector2, fast: bool, dt: float) -> void:
	if w != Vector2.ZERO and pose == 2:
		pose = 0
	var speed := 1.1 if pose == 1 else 4.4 if fast else 2.3
	going = going.lerp(w.limit_length(1.0).rotated(-yaw) * speed * lerpf(1.0, 0.45, clampf(-wood.over(at) / 0.6, 0.0, 1.0)), 1.0 - exp(-dt * 11.0))
	var was := at
	at += going * dt
	for t in great.trunks(at, 2.0):
		var to := at - Vector2(t.x, t.y)
		var room := t.z * 0.55 + 0.30
		if to.length_squared() < room * room:
			at = Vector2(t.x, t.y) + to.normalized() * room
	var deck: Array = mount.land.deck(at.x, at.y)
	if (deck and deck[1] > 1.45) or (not deck and mount.land.deep(at.x, at.y) > 1.15) or absf(great.stand(at) - feet_y) > 0.9:      # the rail, deep water, a bridge's side
		at = was
	var to_horse := at - mount.at
	if to_horse.length() < 0.75:
		at = mount.at + to_horse.normalized() * 0.75
	feet_y = lerpf(feet_y, great.stand(at), 1.0 - exp(-dt * 14.0))
	fall -= 11.0 * dt
	up_ = maxf(up_ + fall * dt, 0.0)
	walked += was.distance_to(at) if up_ == 0.0 else 0.0
	if walked > (0.95 if speed > 3.0 else 0.72):
		walked = 0.0
		_tread(0.6 if pose == 1 else 1.0)


func _sit(dt: float) -> void:
	var p: Vector3
	if rides:
		_bob += absf(mount.v) * dt * (2.3 if mount.v < 6.0 else 1.5)
		var much := clampf(absf(mount.v) / 8.0, 0.0, 1.0) * 0.035
		p = horse.global_transform * (horse.bones.carried("body", Vector3(0, 1.425, 0.12)) as Vector3) + Vector3.UP * (SEAT - 1.425 + sin(_bob) * much) if horse else Vector3(at.x, feet_y + SEAT, at.y)
		if mounting >= 1.0 and absf(cam.position.y - p.y) < 0.6 and dt > 0.0:
			p.y = lerpf(cam.position.y, p.y, 1.0 - exp(-14.0 * dt))
		if mounting < 1.0:
			var e := smoothstep(0.0, 1.0, mounting)
			p = _from.lerp(p, e) + Vector3.UP * 0.25 * sin(PI * e)
			yaw = lerp_angle(yaw, mount.yaw, e * 0.2)
	else:
		eye = lerpf(eye, EYE[pose], 1.0 - exp(-dt * 7.0))
		p = Vector3(at.x, feet_y + up_ + eye + sin(walked / 0.72 * PI) * 0.022 * clampf(going.length() / 2.0, 0.0, 1.0), at.y)
	cam.position = p
	cam.rotation = Vector3(pitch, yaw, 0)


func _hear(dt: float) -> void:
	var day := smoothstep(-4.0, 3.0, wood.air.high)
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
	var w_: Dictionary = wood.air.now
	var blows := wood.air.gust_at(at)
	_loud("stream", brook * brook * 0.55, dt)
	_loud("birds", day * 0.35 * (1.0 - 0.85 * wood.rain) * (1.0 - 0.5 * float(w_.dark)), dt)
	_loud("wind", 0.06 + 0.22 * blows + 0.10 * clampf(absf(mount.v) / TO_GO, 0.0, 1.0) * float(rides), dt)
	_loud("crowns", 0.75 * maxf(blows - 0.10, 0.0), dt)
	_loud("crickets", (1.0 - day) * 0.25 * (1.0 - wood.rain) * smoothstep(7.0, 14.0, float(w_.temp)), dt)
	_loud("hoppers", meadow * smoothstep(8.0, 28.0, wood.air.high) * 0.30 * (1.0 - wood.rain) * (1.0 - 0.7 * wood.wet) * (1.0 - 0.6 * float(w_.dark)) * smoothstep(15.0, 21.0, float(w_.temp)), dt)
	_loud("rain", maxf(wood.rain * 0.5, smoothstep(0.1, 1.0, wood.air.leaf) * 0.10), dt)


## how fast it runs: stands at eight places all over the land, in the picture as it is and in the one of 720 lines, then gallops along the road
func measure(seconds := 3.0, to := "") -> void:
	if measuring:
		return
	measuring = true
	var v := pix.view.get_viewport_rid()
	var sync := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(v, true)
	var was := [mount.at, mount.yaw, wood.hour, pix.look, wood.air.day]
	var out := PackedStringArray(["First forest, 6.6 x 6.6 km, speed", "%s, %s" % [RenderingServer.get_video_adapter_name(), OS.get_processor_name()], "window %s, %s" % [get_window().size, OS.get_name()], ""])
	along = false
	for look: int in [0, 2]:
		pix.choose(look, false)
		for k in 8:
			_to(232, [11.0, 11.0, 18.0, 11.0, 11.0, 11.0, 6.6, 11.0][k])
			if k < 6:
				leap_to(k)
			else:
				var i: int = marks[0] + [1400, -1500][k - 6]
				leap(road[i].x, road[i].y, _way(i, false))
			var g := await _timed(v, seconds)
			if k == 0:
				out.append("%s, drawn at %s" % [PixelView.LOOKS[look].title, pix.view.size])
			out.append("  place %d, %s: %s" % [k + 1, GOALS[k][0] if k < 6 else "on the road", g])
	for look: int in [0, 2]:
		pix.choose(look, false)
		_to(232, 11.0)
		leap_to(0)
		back = look == 2
		if back:
			mount.stands(at, _way(_on, true))
			yaw = mount.yaw
		gallops = true
		along = true
		great.late = 0
		wood.longest = 0
		out.append("%s, galloping along the road for %d s: %s" % [PixelView.LOOKS[look].title, int(seconds * 12), await _timed(v, seconds * 12)])
		out.append("    rode %d m, pieces that came late %d, longest single job %.1f ms, memory %d MB" % [absi(_on - marks[0]), great.late, wood.longest / 1000.0, OS.get_static_memory_usage() / 1e6])
		along = false
		gallops = false
	pix.choose(was[3], false)
	_to(was[4], was[2])
	leap(was[0].x, was[0].y, was[1])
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


func _timed(v: RID, seconds: float) -> String:
	for i in (12 if seconds > 0.5 else 2):                      # the first pictures of a new place don't count
		await get_tree().process_frame
	var all := PackedFloat32Array()
	var card := PackedFloat32Array()
	var last := Time.get_ticks_usec()
	var end := last + int(seconds * 1e6)
	while last < end or all.size() < 2:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		all.append((now - last) / 1000.0)
		card.append(RenderingServer.viewport_get_measured_render_time_gpu(v))
		last = now
	var sum := 0.0
	for x in all:
		sum += x
	var long := 0
	for x in all:
		long += int(x > 16.7)
	all.sort()
	card.sort()
	return "%5.1f pictures a second, slowest in a hundred %5.1f ms, longest %5.1f ms, %d of %d over 16.7 ms, graphics card %5.1f ms (most %5.1f), %d triangles and %d for the shade, %d draws" % [1000.0 * all.size() / sum, all[int(all.size() * 0.99)], all[-1], long, all.size(), card[card.size() / 2], card[int(card.size() * 0.99)],
			RenderingServer.viewport_get_render_info(v, 0, 1), RenderingServer.viewport_get_render_info(v, 1, 1), RenderingServer.viewport_get_render_info(v, 0, 2)]


## the checks on a machine without a graphics card
func _tests(a: PackedStringArray) -> void:
	var out := a[0]
	await get_tree().process_frame
	await get_tree().process_frame
	if a.size() > 1 and a[1] == "speed":
		pix.veiled = true
		RenderingServer.directional_shadow_atlas_set_size(256, true)
		await measure(float(a[2]) if a.size() > 2 else 0.05, out.path_join("speed.txt"))
		print(result)
		get_tree().quit()
		return
	set_process(false)
	if a.size() > 1 and a[1] == "look":
		for w in a.slice(2):
			var h := w.get_slice(":", 1).to_float() if ":" in w else 11.0
			var i := int(w.get_slice(":", 0).get_slice("@", 1) if "@" in w else w.get_slice(":", 0))
			_to(232, h)
			if i < 10 and not "@" in w:
				leap_to(i)
			else:
				leap(road[i].x, road[i].y, _way(i, false))
			_on = _nearest(mount.at)
			wood.see(cam, true)
			along = "@" in w
			gallops = along
			pix.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
			for k in (int(w.get_slice("@", 0)) if along else 30):
				go(1.0 / 60.0)
				wood.see(cam)
				if k % 4 == 0:
					RenderingServer.force_draw(false)
			wood.see(cam, true)
			_hear(0.1)
			pix.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			_says()
			text.visible = not "@" in w
			for k in 3:
				await get_tree().process_frame
			_shot(out, "ride_" + w.replace("@", "_").replace(":", "_"))
			print(w, " at ", mount.at, ", ", "%.1f" % mount.v, " m/s, meadow ", "%.2f" % meadow, ", sky ", wood.air.words())
		get_tree().quit()
		return
	pix.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var from := int(a[2]) if a.size() > 2 else 0
	var to := int(a[3]) if a.size() > 3 else road.size() - 1
	leap(road[from].x, road[from].y, _way(from, to < from))
	_on = from
	back = to < from
	along = true
	gallops = true
	RenderingServer.force_draw(false)
	great.late = 0
	wood.longest = 0
	var idle := Time.get_ticks_usec()
	for i in 60:
		RenderingServer.force_draw(false)
	print("the engine alone, when nothing changes: %.2f ms" % [(Time.get_ticks_usec() - idle) / 60000.0])
	var t := {horse = PackedFloat32Array(), wood = PackedFloat32Array(), engine = PackedFloat32Array()}
	var most := 0.0
	var off := 0.0
	var slow := 0
	var steps := 0
	var begin := Time.get_ticks_usec()
	var still := 0.0
	var put := 0
	var nearest := {near = INF, far = INF}                     # how near a piece was that was not all there yet
	var small := PackedFloat32Array()
	while absi(_on - to) > 8 and still < 20.0:
		var t0 := Time.get_ticks_usec()
		go(1.0 / 60.0)
		var t1 := Time.get_ticks_usec()
		wood.see(cam)
		var t2 := Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		var t3 := Time.get_ticks_usec()
		put += wood.took[2]
		var least := {near = INF, far = INF}
		for q: Vector2i in great.tiles:
			for k: String in least:
				if great.tiles[q][k] != 2:
					var o := Vector2(q) * 32.0
					least[k] = minf(least[k], mount.at.distance_to(mount.at.clamp(o, o + Vector2(32, 32))))
		if steps > 300:
			small.append(least.near)
			for k: String in least:
				nearest[k] = minf(nearest[k], least[k])
		t.horse.append((t1 - t0) / 1000.0)
		t.wood.append((t2 - t1) / 1000.0)
		t.engine.append((t3 - t2) / 1000.0)
		steps += 1
		if steps % 60 == 0:
			await get_tree().process_frame                      # sounds that have ended are only put away between two pictures
		if steps % 600 == 0:
			most = maxf(most, OS.get_static_memory_usage() / 1e6)
			print("   at %d: memory %d MB, for pictures %d, for shapes %d, %d objects, %d nodes, %d resources, %d pieces, %d far blocks, %d jobs waiting, putting up took %.2f ms a picture" % [_on, OS.get_static_memory_usage() / 1e6, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1e6, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), great.tiles.size(), great.far.blocks.size(), wood._jobs.size(), put / 600000.0])
			put = 0
		slow += int(mount.v < 6.0)
		still = still + 1.0 / 60.0 if mount.v < 1.0 else 0.0
		var d := mount.at.distance_to(road[_on])
		if d > off:
			off = d
		if still > 2.0 and still < 2.02:
			print("stands still at ", _on, " ", mount.at, " of the road ", d, " m")
			for z in range(-2, 12):                               # what is in its way there
				var q := mount.at + mount.ahead() * z * 0.5
				print("   %.1f m ahead: room %.2f, ground %.2f, deep %.2f, rail %s, deck %s, rises %.2f" % [z * 0.5, mount.room(q), great.stand(q), mount.land.deep(q.x, q.y), mount.land.walls(q.x, q.y), mount.land.deck(q.x, q.y), mount._rise(q, mount.ahead())])
		var rest := begin + steps * 16667 - Time.get_ticks_usec()
		if rest > 0:
			OS.delay_usec(rest)
	print("road %d to %d of %d: %d s ridden, slower than 6 m/s for %d s, never more than %.1f m beside the road; late pieces %d, memory %d MB, longest job %.1f ms" % [from, _on, to, steps / 60, slow / 60, off, great.late, most, wood.longest / 1000.0])
	small.sort()
	print("   the nearest piece that was not all there yet: its small things %.0f m away (in the middle %.0f), its trees %.0f m" % [nearest.near, small[small.size() / 2], nearest.far])
	for k: String in t:
		var x: PackedFloat32Array = t[k]
		x.sort()
		print("   %s: in the middle %.2f ms, 99 of 100 under %.2f, longest %.2f" % [k, x[x.size() / 2], x[x.size() * 99 / 100], x[-1]])
	get_tree().quit()
