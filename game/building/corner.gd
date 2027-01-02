extends Control
## The first test of the building system: one house corner in the first forest that can be pulled longer and higher.
## WASD and mouse. Look at a wall's end or at the straw's edge, hold the left button and pull. B builds it from the ground up, the wheel goes through the work by hand.
const EYE := 1.65
const TIMES := [6.6, 11.0, 18.0, 19.3]
const PLACE := Vector2(24.5, -51.0)
const YAW := 2.50
const REACH := 7.5
var pix := PixelView.new()
var wood := ForestFloor.new()
var cam := Camera3D.new()
var house := House.new()
var clearing: HouseClearing
var at := Vector2.ZERO
var yaw := 0.0
var pitch := 0.03
var feet_y := 0.0
var up_ := 0.0
var fall := 0.0
var going := Vector2.ZERO
var walked := 0.0
var left := false
var stems := {}
var help := Label.new()
var hint := Label.new()
var point := ColorRect.new()
var cord := MeshInstance3D.new()
var steps: Array[AudioStreamPlayer] = []
var clacks := {}
var over := ""                                               # what one looks at and could pull: "0", "1" a wall's end, "up" the straw's edge
var held := ""
var grip := Vector3.ZERO                                     # where it was taken hold of, in the house's measures
var took := 0.0                                              # and how far that was from the thing's own measure
var wish := 0.0
var still := 0.0
var works := false                                           # B: it is being built
var done := 1e6
var looked := 0.0
var talks := false                                           # "-- talk": says every picture where everything is, for hands.py


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(pix)
	pix.view.add_child(wood)
	pix.view.add_child(house)
	pix.view.add_child(cord)
	pix.view.add_child(cam)
	cam.near = 0.05
	cam.far = 320.0
	cam.fov = 66.0
	cam.current = true
	pix.use_camera(cam)
	var ink := pix.ink.material_override as ShaderMaterial
	ink.shader = preload("res://great/floor/ink.gdshader")
	wood.tell(ink)
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	for t: Array in wood.told.stems:
		var k := Vector2i(floori(t[0] / 8.0), floori(t[1] / 8.0))
		stems[k] = stems.get(k, []) + [t]
	wood.hour = 11.0
	wood.show_hour()
	house.dress(wood.tell, ForestFloor.picture("ground_3"))
	house.stand(PLACE, YAW, wood.high)
	house.build()
	house.quiet = false
	house.built.connect(_clack)
	clearing = HouseClearing.new(wood, house)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	cord.material_override = m
	cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var from := house.transform * Vector3(-4.3, 0, -5.3)          # before the corner, both walls in sight
	var to := house.transform * Vector3(1.3, 0, 1.2)
	at = Vector2(from.x, from.z)
	yaw = atan2(from.x - to.x, from.z - to.z)
	feet_y = wood.high(at)
	_eye()
	wood.see(cam, true)
	clearing.tidy()
	for l: Label in [help, hint]:
		l.add_theme_font_size_override("font_size", 17 if l == help else 19)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 1)
		l.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(l)
	help.position = Vector2(20, 16)
	hint.set_anchors_and_offsets_preset(PRESET_HCENTER_WIDE)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.offset_top = 46
	point.color = Color(1, 1, 1, 0.75)
	point.size = Vector2(4, 4)
	point.mouse_filter = MOUSE_FILTER_IGNORE
	point.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	add_child(point)
	_sounds()
	talks = "talk" in OS.get_cmdline_user_args()
	if "small" in OS.get_cmdline_user_args():
		_small()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _small() -> void:
	pix.veiled = not pix.veiled
	wood.visible = not pix.veiled


func _sounds() -> void:
	for k: Array in [["birds", 0.3], ["wind", 0.15]]:
		var s: AudioStreamOggVorbis = load("res://assets/great/floor/sound/%s.ogg" % k[0])
		s.loop = true
		var n := AudioStreamPlayer.new()
		n.stream = s
		n.volume_db = linear_to_db(k[1])
		add_child(n)
		n.play()
	for i in 9:
		var n := AudioStreamPlayer.new()
		n.stream = load("res://assets/great/floor/sound/step_%d.ogg" % i)
		add_child(n)
		steps.append(n)
	for k: String in ["stone", "wood", "straw"]:
		clacks[k] = []
		for i in 3:
			var n := AudioStreamPlayer.new()
			n.stream = load("res://assets/building/sound/%s_%d.ogg" % [k, i])
			add_child(n)
			clacks[k].append(n)


func _eye() -> void:
	cam.position = Vector3(at.x, feet_y + up_ + EYE, at.y)
	cam.rotation = Vector3(pitch, yaw, 0)


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.0024
		pitch = clampf(pitch - e.relative.y * 0.0024, -1.5, 1.4)
	elif e is InputEventMouseButton:
		if e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed and over != "":
				_take()
			elif not e.pressed:
				held = ""
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			works = false
			done = clampf(minf(done, HousePlan.T.all) + (9.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -9.0), 0.0, HousePlan.T.all)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE:
				if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
					get_tree().quit()
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_1, KEY_2, KEY_3, KEY_4:
				wood.hour = TIMES[e.physical_keycode - KEY_1]
				wood.show_hour()
			KEY_N:
				wood.hour = 22.5
				wood.show_hour()
			KEY_B:
				works = true
				done = 0.0
			KEY_F:                                               # the last panels: still in work, or finished
				house.plan.open = [0, 0] if house.plan.open[1] > 0 else [0, 1]
				house.build()
			KEY_G:                                               # another house from the same drawing: only the luck differs
				house.plan.seed += 1
				house.build()
			KEY_H:
				help.visible = not help.visible
			KEY_F11:
				var full := get_window().mode == Window.MODE_FULLSCREEN
				get_window().mode = Window.MODE_WINDOWED if full else Window.MODE_FULLSCREEN
			KEY_F9:                                              # hands.py: small pictures go quicker, big ones are for looking at
				if talks:
					_small()
			KEY_SPACE:
				if up_ <= 0.0:
					fall = 3.4


## the eye's line in the house's own measures
func _line() -> Array:
	var back := house.transform.affine_inverse()
	return [back * cam.global_position, (back.basis * -cam.global_basis.z).normalized()]


## how close two lines come: [how far along the first, how far along the second, how far apart]
static func _meet(a: Vector3, u: Vector3, b: Vector3, v: Vector3) -> Array:
	var w := a - b
	var d := u.dot(v)
	var n := 1.0 - d * d
	if n < 0.0005:
		return [0.0, 0.0, INF]
	var s := (d * v.dot(w) - u.dot(w)) / n
	var t := (v.dot(w) - d * u.dot(w)) / n
	return [s, t, (a + u * s - b - v * t).length()]


## looks for something to pull where the eye looks
func _seek() -> void:
	over = ""
	var l := _line()
	var best := 0.42
	var p := house.plan
	for w in 2:
		var place := HousePlan.wall(w)
		var m := _meet(l[0], l[1], place * Vector3(p.long[w], 0, -0.16), Vector3.UP)
		if m[0] > 0.3 and m[0] < REACH and m[1] > -0.9 and m[1] < p.tall - 0.25 and m[2] < best:
			best = m[2]
			over = str(w)
			grip = l[0] + l[1] * m[0]
			took = place.affine_inverse().basis.x.dot(Vector3.ZERO) + (place.affine_inverse() * grip).x - p.long[w]
		var eave := p.straw_under(-HousePlan.OVER + 0.05) + 0.2
		var e := _meet(l[0], l[1], place * Vector3(0, eave, HousePlan.OVER - 0.05), place.basis.x)
		if e[0] > 0.3 and e[0] < REACH and e[1] > -0.5 and e[1] < p.long[w] + 0.25 and e[2] < minf(best, 0.30):
			best = e[2]
			over = "up"
			grip = l[0] + l[1] * e[0]
			took = grip.y - p.tall


func _take() -> void:
	held = over
	wish = house.plan.tall if held == "up" else house.plan.long[int(held)]
	works = false
	done = 1e6


## the thing follows the eye along its one direction
func _pull(dt: float) -> void:
	var p := house.plan
	var l := _line()
	var way := Vector3.UP if held == "up" else HousePlan.wall(int(held)).basis.x
	var m := _meet(l[0], l[1], grip, way)
	var was := p.tall if held == "up" else p.long[int(held)]
	if m[2] < INF and m[0] > 0.0:
		wish = (grip.y if held == "up" else (HousePlan.wall(int(held)).affine_inverse() * grip).x) + m[1] - took
	var lim := HousePlan.TALL if held == "up" else HousePlan.LONG
	still = absf(wish - clampf(wish, lim.x, lim.y))
	var to := clampf(wish, lim.x, lim.y)
	var now := move_toward(was, lerpf(was, to, 1.0 - exp(-dt * 12.0)), dt * 4.0)
	if absf(now - was) < 0.003:
		return
	if held == "up":
		p.tall = now
	else:
		p.long[int(held)] = now
	house.follow()


func _clack(news: Dictionary) -> void:
	for k: String in news:
		if news[k] and clacks.has(k):
			var n: AudioStreamPlayer = clacks[k].pick_random()
			n.pitch_scale = randf_range(0.9, 1.12)
			n.volume_db = linear_to_db(0.5)
			n.play()


## a cord round what can be pulled: pale, and red where it goes no further
func _cord() -> void:
	var k := held if held else over
	cord.visible = k != "" and done > HousePlan.T.all
	if not cord.visible:
		return
	var p := house.plan
	var all := PackedVector3Array()
	if k == "up":
		for w in [0, 1]:
			var place := HousePlan.wall(w)
			var y := p.straw_under(-HousePlan.OVER + 0.05) + 0.16
			all.append_array([place * Vector3(-HousePlan.OVER - 0.02, y, HousePlan.OVER + 0.045), place * Vector3(p.long[w] + HousePlan.VERGE + 0.03, y, HousePlan.OVER + 0.045)])
	else:
		var place := HousePlan.wall(int(k))
		var s := p.long[int(k)] + 0.04
		var g: float = p.ground.call((place * Vector3(s, 0, -0.25)).x, (place * Vector3(s, 0, -0.25)).z)
		var c := [Vector3(s, g + 0.05, 0.05), Vector3(s, p.tall - 0.45, 0.05), Vector3(s, p.tall - 0.45, -HousePlan.THICK - 0.04), Vector3(s, g + 0.05, -HousePlan.THICK - 0.04)]
		for i in 4:
			all.append_array([place * c[i], place * c[(i + 1) % 4]])
	var tone := Color(0.86, 0.72, 0.46) if still < 0.05 or not held else Color(0.85, 0.22, 0.12)
	if not held:
		tone = tone.darkened(0.15)
	var pen := HousePen.new()
	for i in range(0, all.size(), 2):
		HouseCarpenter.pole(p, pen, PackedVector3Array([all[i], all[i + 1]]), 0.009, 0.009, 1, 4, 1.0, 0.0, false)
	for i in pen.tint.size():
		pen.tint[i] = tone
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pen.arrays())
	cord.mesh = mesh
	cord.transform = house.transform


## nobody walks through a wall: out of it by the nearest side
func _solid() -> void:
	if done < HousePlan.T.foot + 60.0:
		return
	var q := house.transform.affine_inverse() * Vector3(at.x, house.position.y, at.y)
	var room := 0.28
	for w in 2:
		var s := q.x if w == 0 else q.z
		var d := q.z if w == 0 else q.x
		var l := house.plan.long[w]
		if s > -room and s < l + room and d > -room and d < HousePlan.THICK + room:
			var out := [d + room, HousePlan.THICK + room - d, l + room - s]
			if out[2] < minf(out[0], out[1]):
				s = l + room
			elif out[0] < out[1] or s < HousePlan.THICK:
				if s < 0.0 and s + room < out[0]:
					s = -room
				else:
					d = -room
			else:
				d = HousePlan.THICK + room
			q = Vector3(s, 0, d) if w == 0 else Vector3(d, 0, s)
	var g := house.transform * Vector3(q.x, 0, q.z)
	at = Vector2(g.x, g.z)


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	var w := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var fast := 4.4 if Input.is_physical_key_pressed(KEY_SHIFT) else 2.3
	going = going.lerp(w.limit_length(1.0).rotated(-yaw) * fast, 1.0 - exp(-dt * 11.0))
	var was := at
	at += going * dt
	var c := Vector2i(floori(at.x / 8.0), floori(at.y / 8.0))
	for q in 9:
		for s: Array in stems.get(c + Vector2i(q % 3 - 1, q / 3 - 1), []):
			var to := at - Vector2(s[0], s[1])
			var room: float = s[2] * 0.55 + 0.30
			if to.length_squared() < room * room:
				at = Vector2(s[0], s[1]) + to.normalized() * room
	_solid()
	at = at.clamp(Vector2(-84, -148), Vector2(116, 52))
	feet_y = lerpf(feet_y, wood.high(at), 1.0 - exp(-dt * 14.0))
	fall -= 11.0 * dt
	up_ = maxf(up_ + fall * dt, 0.0)
	walked += was.distance_to(at) if up_ == 0.0 else 0.0
	if walked > (0.95 if fast > 3.0 else 0.72):
		walked = 0.0
		_tread()
	_eye()
	if held:
		_pull(dt)
	elif done > HousePlan.T.all - 1.0:
		_seek()
	else:
		over = ""
	_cord()
	if works:
		var before := done
		done += dt * 26.0
		for t: String in ["foot", "post", "rafter", "straw"]:
			if done < HousePlan.T.batten or t == "straw":
				if int(done / 7.0) != int(before / 7.0) and done > HousePlan.T[t] and done < HousePlan.T[{foot = "sill", post = "rafter", rafter = "batten", straw = "stave"}[t]]:
					_clack({({foot = "stone", post = "wood", rafter = "wood", straw = "straw"} as Dictionary)[t]: true})
		if done >= HousePlan.T.all:
			works = false
			done = 1e6
	if done != house.done:
		house.done = done if done < HousePlan.T.all else 1e6
	var t0 := Time.get_ticks_usec()
	wood.see(cam)
	var t1 := Time.get_ticks_usec()
	looked -= dt
	if looked < 0.0:
		looked = 0.25
		clearing.tidy()
	var t2 := Time.get_ticks_usec()
	var p := house.plan
	if held:
		var lim := HousePlan.TALL if held == "up" else HousePlan.LONG
		var much := p.tall if held == "up" else p.long[int(held)]
		hint.text = "%.1f m %s%s" % [much, "high" if held == "up" else "long", "" if still < 0.05 else "   that is as far as it goes" if wish > lim.y else "   shorter it can't be"]
	else:
		hint.text = "" if over == "" else "hold the left mouse button and pull it higher or lower" if over == "up" else "hold the left mouse button and pull it longer or shorter"
	if talks:
		print("AT %.3f %.3f %.3f EYE %.4f %.4f OVER %s HELD %s LONG %.3f %.3f TALL %.3f DONE %.0f SEE %.1f TIDY %.1f AT_ALL %d DRAWN %d MADE %.1f WAITED %.1f MS %.1f" % [cam.position.x, cam.position.y, cam.position.z, yaw, pitch, over if over else "-", held if held else "-", p.long[0], p.long[1], p.tall, minf(done, 9999.0), (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, Time.get_ticks_msec(), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), house.lasted.x, house.lasted.y, dt * 1000.0])
	help.text = "WASD walk   Shift fast   look at a wall's end or the straw's edge, hold the left mouse button and pull\nB builds it from the ground up   mouse wheel: the work by hand, back and on   F last panels finished or not   G other stones and beams\n1 morning   2 midday   3 evening   4 dusk   N night   F11 full screen   H hide this   Esc mouse, again: quit\n%d pictures a second" % Engine.get_frames_per_second()


func _tread() -> void:
	left = not left
	var q := at + Vector2(0.11 if left else -0.11, -0.12).rotated(-yaw)
	wood.feet.push_front(Vector4(q.x, wood.high(q), q.y, 0.34))
	wood.feet.resize(mini(wood.feet.size(), 4))
	var s: AudioStreamPlayer = steps.pick_random()
	s.volume_db = linear_to_db(0.45)
	s.pitch_scale = randf_range(0.92, 1.08)
	s.play()
