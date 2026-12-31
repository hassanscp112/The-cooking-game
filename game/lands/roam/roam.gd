extends Node
## The big test map to play: on foot and on a horse through every land there is, without a loading screen. A test of feel, ways and borders and nothing else.
## WASD and the mouse, Shift is faster, E on and off the horse, F calls it, M the map (a click there goes there), T lets the hours run.
## For tests: godot res://lands/roam/roam.tscn -- OUT_DIR "at snow 0 100 0; hour 15; key W 3; shot a"

const WALK := 4.2                                            # metres a second
const RUN := 8.0
const RIDE := [1.5, 5.0, 11.5]                               # it walks, trots, runs
const TALL := 1.64
const SADDLE := 2.32                                         # your eyes over the ground up there
const HOURS := 36.0                                          # real minutes a whole day takes

var _whole := _join()                                    # before anything asks for the ground between the lands
var view := PixelView.new()
var world := Node3D.new()
var cam := Camera3D.new()
var realm := Realm.new("world")
var solids := Solids.new()
var body := CharacterBody3D.new()
var horse: Horse
var hour := 9.0
var yaw := 0.0
var pitch := -0.06
var feet := Vector3.ZERO
var going := Vector3.ZERO                                    # how fast one goes, over the ground
var riding := true
var _eye := 0.0                                              # how high the eyes are, softly
var _step := 0.0
var _comes := false
var _still := true                                           # for tests: the mouse belongs to nobody
var _keys := {}                                              # and these keys are held
var _map: Control
var _dot: Control
var _hint := Label.new()
var _wait: ColorRect
var _bird := 0.0


## the packed game carries the ground between the lands in a second file beside it (tests/pack_world.gd)
static func _join() -> bool:
	if OS.has_feature("editor") and FileAccess.file_exists("res://assets/lands/world/country.json"):
		return true
	for at: String in [OS.get_executable_path().get_base_dir(), "."]:
		if FileAccess.file_exists(at.path_join("World.pck")) and ProjectSettings.load_resource_pack(at.path_join("World.pck")):
			return true
	if not FileAccess.file_exists("res://assets/lands/world/country.json"):
		OS.alert("World.pck is missing. Unpack both zip files into the same folder.", "The big test map")
		OS.kill(OS.get_process_id())
	return true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(view)
	view.view.add_child(world)
	realm.ink = view.ink.material_override
	world.add_child(cam)
	cam.near = 0.06
	cam.far = 5000.0
	cam.fov = 66.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.make_current()
	view.use_camera(cam)
	_wait = ColorRect.new()
	_wait.color = Color(0.09, 0.06, 0.05)
	_wait.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wait.mouse_filter = Control.MOUSE_FILTER_IGNORE         # faded out it still lies over everything, and nobody could look around
	add_child(_wait)
	_words()
	await get_tree().process_frame
	await get_tree().process_frame
	world.add_child(realm)
	Sfx.move_in(world)
	solids.realm = realm
	world.add_child(solids)
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.3
	s.height = 1.3
	c.shape = s
	c.position.y = 1.15                                      # what is lower than half a metre is stepped over
	body.add_child(c)
	body.collision_layer = 0
	body.collision_mask = 1
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(body)
	horse = Horse.new(3)
	horse.ground = func(p: Vector3) -> float: return solids.floor_at(Vector3(p.x, maxf(p.y, horse.position.y), p.z))
	horse.reined = true
	world.add_child(horse)
	horse.dress("brown", ["Collar", "Packs"])
	horse.led = _lead
	horse.stepped.connect(_hoof)
	_draw_map()
	var a := OS.get_cmdline_user_args()
	if a.size() < 2:
		await _warm()
	var r: Array = realm.told.roads[9]                        # the valley's mouth, near the middle of everything
	go_to(Vector3(r[4][0], 0, r[4][1]), Horse.yaw_to(Vector3(r[7][0] - r[4][0], 0, r[7][1] - r[4][1])))
	realm.show_hour(hour)
	if a.size() > 1:
		_wait.hide()
		await _test(a)
		get_tree().quit()
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_still = false
	for i in 8:
		await get_tree().process_frame
	_uncover(0.8)
	_say("WASD rides, the mouse looks, Shift is faster, E gets off\nM opens the map, hold T and the hours run", 14.0)


## every paint there is once before the eye while the picture is still covered: the graphics card makes them ready now and not on the road
func _warm() -> void:
	var paths := {}
	for l: String in realm.each:
		for p: Dictionary in realm.each[l].look.paints.values():
			var f: String = p.shader
			paths[f if f.begins_with("res://") else "res://lands/%s.gdshader" % f] = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.02
	var all := Node3D.new()
	cam.add_child(all)
	var n := 0
	for f: String in paths:
		n += 1
		if n % 3 == 0:
			_say("Making the lands ready, %d of %d\nOnly the first start takes this long" % [n, paths.size()], 0.0)
			await get_tree().process_frame
		var m := ShaderMaterial.new()
		m.shader = load(f)
		var one := MeshInstance3D.new()
		one.mesh = q
		one.material_override = m
		one.position = Vector3(0, 0, -1)
		all.add_child(one)
		var mm := MultiMesh.new()                            # drawn many at once it is another program for the card
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = q
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D())
		mm.set_instance_color(0, Color.WHITE)
		var many := MultiMeshInstance3D.new()
		many.multimesh = mm
		many.material_override = m
		many.position = Vector3(0, 0, -1)
		all.add_child(many)
	for i in 3:
		await get_tree().process_frame
	print("ROAM %d paints ready" % paths.size())
	all.queue_free()


func go_to(p: Vector3, turn: float) -> void:
	realm.arrive(p)
	p.y = realm.floor_at(p.x, p.z)
	feet = p
	yaw = turn
	pitch = -0.06
	going = Vector3.ZERO
	solids._at = Vector3.INF
	solids.round(p)
	horse.stand_at(p, turn)
	horse.speed = 0.0
	riding = true
	_eye = SADDLE
	_place(0.0)


func _held(k: String) -> bool:
	return _keys.has(k) or not _still and Input.is_physical_key_pressed(OS.find_keycode_from_string(k))


func _unhandled_input(e: InputEvent) -> void:
	if _still:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw = wrapf(yaw - e.relative.x * 0.0024, -PI, PI)
		pitch = clampf(pitch - e.relative.y * 0.0024, -1.4, 1.35)
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _map.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_say("", 0.0)
	elif e is InputEventKey and e.pressed and not e.echo:
		press(e.physical_keycode)


func press(k: int) -> void:
	match k:
		KEY_E:
			_on_off()
		KEY_F:
			if not riding:
				_call()
		KEY_M:
			_open_map(not _map.visible)
		KEY_F11:
			var w := get_window()
			w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		KEY_ESCAPE:
			if _map.visible:
				_open_map(false)
			elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				_say("Esc again closes the game. A click goes on.", 0.0)
			else:
				get_tree().quit()


func _on_off() -> void:
	if riding:
		var side := Basis(Vector3.UP, horse.yaw) * Vector3(-0.95, 0, 0.1)
		if absf(solids.floor_at(horse.position + side) - horse.position.y) > 0.9 or _blocked(horse.position + side):
			side = -side
		riding = false
		feet = horse.position + side
		feet.y = solids.floor_at(feet)
		_eye = cam.global_position.y - feet.y
		going = Vector3.ZERO
		horse.speed = 0.0
		Sfx.play("saddle", feet, 0.6)
	elif Vector2(horse.position.x - feet.x, horse.position.z - feet.z).length() < 3.2:
		riding = true
		_comes = false
		horse.walk([])
		horse.led = _lead
		feet = horse.position
		_eye = cam.global_position.y - feet.y
		Sfx.play("saddle", feet, 0.6)
	else:
		_say("F calls your horse")


func _blocked(p: Vector3) -> bool:
	body.global_position = p
	return body.test_move(body.global_transform, Vector3.UP * 0.01)


## it comes to where one stands. From far away it is only just out of sight, so nobody waits
func _call() -> void:
	var off := feet - horse.position
	off.y = 0.0
	if off.length() > 45.0:
		var back := Basis(Vector3.UP, yaw) * Vector3(4.0, 0, 22.0)
		horse.stand_at(feet + back, Horse.yaw_to(-back))
	horse.led = Callable()
	horse.pace = 4.5
	_comes = true
	Sfx.play("come", feet + Vector3.UP * 1.5, 0.8)


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if horse == null or horse.bones == null:
		return
	hour = fposmod(hour + dt * 24.0 / 60.0 / HOURS * (90.0 if _held("T") else 1.0), 24.0)
	if not _still or _held("T"):
		if absf(hour - realm._hour) > 0.012:
			realm.show_hour(hour)
	if not riding:
		_walk(dt)
		if _comes:
			var to := feet - horse.position
			to.y = 0.0
			if to.length() > 2.4:
				horse.walk([feet - to.normalized() * 1.9])
			else:
				_comes = false
	solids.round(feet)
	_place(dt)
	_air(dt)


func _wish() -> Vector2:
	if _map.visible:
		return Vector2.ZERO
	return Vector2(float(_held("D")) - float(_held("A")), float(_held("S")) - float(_held("W")))


## over the ground: as far as nothing stands in the way, slower uphill, and not where it is too steep or too deep
func _move(p: Vector3, by: Vector3, wide: float) -> Vector3:
	body.scale = Vector3.ONE
	(body.get_child(0) as CollisionShape3D).shape.radius = wide
	body.global_position = p
	for i in 3:
		var hit := body.move_and_collide(by)
		if hit == null:
			break
		var n := hit.get_normal()
		n.y = 0.0
		by = hit.get_remainder()
		by.y = 0.0
		if n.length() > 0.1:
			by = by.slide(n.normalized())
	var q := body.global_position
	q.y = p.y
	var g := solids.floor_at(q)
	var far := Vector2(q.x - p.x, q.z - p.z).length()
	if g - p.y > far * 1.7 + 0.35 and far > 0.0001 or _deep(q, g):
		for way: Vector3 in [Vector3(by.x, 0, 0), Vector3(0, 0, by.z)]:     # along it, then
			var r := p + way
			var h := solids.floor_at(r)
			if h - p.y <= way.length() * 1.7 + 0.02 and not _deep(r, h) and way.length() > 0.0001:
				r.y = h
				return r
		return p
	q.y = g
	return q


func _deep(p: Vector3, g: float) -> bool:
	var top := -1.0
	var plot: Plot = realm.plots.get(Vector2i(floori(p.x / Country.SQUARE), floori(p.z / Country.SQUARE)))
	if plot is Stay and plot.there and plot.told.get("water") != null:
		top = plot.told.water + plot.land.place.y
		if realm.owner_at(p.x, p.z) == "snow":               # one walks on the ice
			return false
	return g < top - 1.1


func _walk(dt: float) -> void:
	var w := _wish()
	var want := Basis(Vector3.UP, yaw) * Vector3(w.x, 0, w.y).limit_length(1.0) * (RUN if _held("Shift") else WALK)
	going = going.lerp(want, 1.0 - exp(-11.0 * dt))
	if going.length() < 0.02:
		going = Vector3.ZERO
		return
	var was := feet
	feet = _move(feet, going * dt, 0.3)
	var far := Vector2(feet.x - was.x, feet.z - was.z).length()
	_step += far
	if _step > (2.0 if going.length() > 6.0 else 1.45):
		_step = 0.0
		Sfx.play("step", feet, 0.7, 1.05)


## the horse under one: it goes where one looks when one rides on, and it takes a moment to be fast and a moment to stand
func _lead(dt: float) -> void:
	if not riding:
		horse.speed = move_toward(horse.speed, 0.0, dt * 6.0)
		horse._turning = 0.0
		return
	var w := _wish()
	var want := 0.0
	if w.y < 0.0:
		want = RIDE[2] if _held("Shift") else RIDE[0] if _held("Ctrl") else RIDE[1]
	elif w.y > 0.0:
		want = -1.2 if horse.speed < 0.2 else 0.0
	horse.speed = move_toward(horse.speed, want, dt * (4.2 if absf(want) > absf(horse.speed) else 6.5 if w.y > 0.0 else 3.2))
	var most := lerpf(1.7, 1.05, clampf(absf(horse.speed) / RIDE[2], 0.0, 1.0))
	horse._turning = move_toward(horse._turning, -w.x * most, dt * 5.0)
	var turn: float = horse._turning * dt
	horse.yaw = wrapf(horse.yaw + turn, -PI, PI)
	yaw = wrapf(yaw + turn, -PI, PI)                         # one's head goes round with it
	if w.y != 0.0 and absf(w.x) < 0.1:                       # and riding on, it slowly goes where one looks
		var off := wrapf(yaw - horse.yaw, -PI, PI)
		if absf(off) < 1.9 and horse.speed > 0.3:
			var by := clampf(off * 1.8, -most, most) * dt
			horse.yaw += by
			horse._turning = move_toward(horse._turning, by / maxf(dt, 0.001), dt * 6.0)
	var was := horse.position
	var by := Horse.dir(horse.yaw) * horse.speed * dt
	var p := _move(was, by, 0.55)
	var far := Vector2(p.x - was.x, p.z - was.z).length()
	if dt > 0.0 and far < by.length() * 0.5:                 # it stands before what it can't pass
		horse.speed = move_toward(horse.speed, 0.0, dt * 30.0)
	horse.position = Vector3(p.x, horse.position.y, p.z)
	if absf(p.y - horse.position.y) > 1.2:
		horse.position.y = p.y
	feet = horse.position


func _place(dt: float) -> void:
	var p := feet
	var tall := SADDLE if riding else TALL
	_eye = lerpf(_eye, tall, 1.0 - exp(-7.0 * dt))
	if riding:
		var gait := clampf(horse.speed / RIDE[2], 0.0, 1.0)
		var beat: float = TAU * horse._beat
		p += Horse.dir(horse.yaw) * -0.12
		p.y += _eye + sin(beat * (1.0 if gait > 0.6 else 2.0)) * lerpf(0.012, 0.055, gait) * clampf(horse.speed, 0.0, 1.0)
	else:
		p.y += _eye + absf(sin(_step * 2.0)) * 0.03 * clampf(going.length() / WALK, 0.0, 1.0)
	var before := cam.global_position
	if dt > 0.0 and absf(p.y - before.y) < 0.8:                # small bumps don't reach the eyes
		p.y = lerpf(before.y, p.y, 1.0 - exp(-18.0 * dt))
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), p)


func _hoof(_n: int, hard: float) -> void:
	Sfx.play("hoof", horse.position + Horse.dir(horse.yaw) * 0.2, hard * 0.7)


## the wind everywhere, birds where trees stand and it is day, crickets at night
func _air(dt: float) -> void:
	var at := cam.global_position
	Sfx.hold("roam_wind", "wind", at + Vector3(0, 2, -1), 0.30 + 0.35 * clampf((at.y - 20.0) / 120.0, 0.0, 1.0) + (0.25 * clampf(horse.speed / 11.0, 0.0, 1.0) if riding else 0.0), 4.0)
	var green := 0.0
	for l: String in ["green", "autumn", "forest", "meadow", "bloom", "sunny", "terraces", "rainforest", "towers", "marsh", "savanna", "pine"]:
		green += realm._mix.get(l, 0.0)
	var night := smoothstep(19.5, 21.5, hour) + smoothstep(5.5, 4.0, hour)
	if night > 0.02 and green > 0.05:
		Sfx.hold("roam_crickets", "crickets", at + Vector3(1, -1, 0), 0.25 * night * green, 4.0)
	_bird -= dt
	if _bird < 0.0:
		_bird = randf_range(2.0, 8.0)
		if night < 0.3 and randf() < green:
			Sfx.play("bird", at + Vector3(randf_range(-9, 9), randf_range(2, 6), randf_range(-9, 9)), randf_range(0.2, 0.55))


# ------------------------------------------------------------ words and the map

func _words() -> void:
	_hint.add_theme_font_override("font", load("res://assets/ui/chalk.ttf"))
	_hint.add_theme_font_size_override("font_size", 26)
	_hint.add_theme_color_override("font_color", Color(0.93, 0.89, 0.80))
	_hint.add_theme_color_override("font_outline_color", Color(0.07, 0.05, 0.04))
	_hint.add_theme_constant_override("outline_size", 9)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 34)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_hint)


var _fades: Tween


func _say(what: String, secs := 3.0) -> void:
	if _fades:
		_fades.kill()
	_hint.text = what
	_hint.modulate.a = 1.0
	if secs > 0.0:
		_fades = create_tween()
		var t := _fades
		t.tween_interval(secs)
		t.tween_property(_hint, "modulate:a", 0.0, 1.0)


func _draw_map() -> void:
	_map = Control.new()
	_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dark := ColorRect.new()
	dark.color = Color(0.05, 0.04, 0.03, 0.82)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.add_child(dark)
	var p := TextureRect.new()
	p.texture = load("res://assets/lands/world/map.png")
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	_map.add_child(p)
	p.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var wide := minf(p.size.x, p.size.y)
			var q: Vector2 = (e.position - p.size * 0.5) / wide * SHOWS
			if maxf(absf(q.x), absf(q.y)) < SHOWS * 0.5:
				_jump(q))
	_dot = Control.new()
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dot.draw.connect(func() -> void:
		var wide := minf(p.size.x, p.size.y)
		var at := p.position + p.size * 0.5 + Vector2(feet.x, feet.z) / SHOWS * wide
		var d := Vector2(-sin(yaw), -cos(yaw))
		var s := Vector2(-d.y, d.x)
		_dot.draw_colored_polygon(PackedVector2Array([at + d * 15, at - d * 8 + s * 9, at - d * 4, at - d * 8 - s * 9]), Color(1.0, 0.95, 0.85))
		_dot.draw_polyline(PackedVector2Array([at + d * 15, at - d * 8 + s * 9, at - d * 4, at - d * 8 - s * 9, at + d * 15]), Color(0.1, 0.06, 0.04), 2.0)
		var f: Font = load("res://assets/ui/chalk.ttf")
		for l: String in realm.each:
			var o: Vector3 = realm.each[l].at
			var c := p.position + p.size * 0.5 + Vector2(o.x, o.z) / SHOWS * wide
			_dot.draw_string_outline(f, c - Vector2(60, -6), NAMES.get(l, l), HORIZONTAL_ALIGNMENT_CENTER, 120, 17, 7, Color(0.07, 0.05, 0.04))
			_dot.draw_string(f, c - Vector2(60, -6), NAMES.get(l, l), HORIZONTAL_ALIGNMENT_CENTER, 120, 17, Color(0.96, 0.92, 0.84)))
	_map.add_child(_dot)
	_map.hide()
	add_child(_map)


const SHOWS := 6080.0                                        # so many metres the picture of the map is wide, see world.py
const NAMES := {cliffs = "sea cliffs", pine = "pine forest", snow = "snow", volcanic = "volcano", autumn = "autumn", green = "green valley", caves = "caves", steppe = "steppe", terraces = "rice terraces", meadow = "farm meadow", canyon = "red canyon",
		towers = "stone towers", bloom = "flower hills", sunny = "sunny hills", salt = "salt flat", beach = "beach", rainforest = "rainforest", marsh = "reed marsh", savanna = "savanna", desert = "desert"}


func _open_map(open: bool) -> void:
	_map.visible = open
	_dot.queue_redraw()
	if not _still:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED


func _jump(q: Vector2) -> void:
	_wait.modulate.a = 1.0
	_wait.show()
	_open_map(false)
	await get_tree().process_frame
	await get_tree().process_frame
	go_to(_dry(Vector3(q.x, 0.0, q.y)), yaw)
	realm.show_hour(hour)
	for i in 4:
		await get_tree().process_frame
	_uncover(0.5)


func _uncover(secs: float) -> void:
	var t := create_tween()
	t.tween_property(_wait, "modulate:a", 0.0, secs)
	t.tween_callback(_wait.hide)


## the nearest place on a road
func _dry(p: Vector3) -> Vector3:
	var best := Vector3(0, 0, 0)
	for r: Array in realm.told.roads:
		for a: Array in r:
			var q := Vector3(a[0], 0, a[1])
			if q.distance_to(p) < best.distance_to(p):
				best = q
	return best if best.distance_to(p) < 260.0 or realm.ground(p.x, p.z) < 0.5 else p


# ------------------------------------------------------------ tests

func _test(a: PackedStringArray) -> void:
	for c in " ".join(a.slice(1)).split(";"):
		var w := c.strip_edges().split(" ", false)
		match w[0] if w else "":
			"at":
				var o: Vector3 = realm.each[w[1]].at
				go_to(o + Vector3(float(w[2]), 0, float(w[3])), -deg_to_rad(float(w[4])))
			"road":                                          # road N METRES [TURN]: rides on it from there
				var r: Array = realm.told.roads[int(w[1])]
				var i := clampi(int(float(w[2]) / 8.0), 0, r.size() - 2)
				go_to(Vector3(r[i][0], 0, r[i][1]), Horse.yaw_to(Vector3(r[i + 1][0] - r[i][0], 0, r[i + 1][1] - r[i][1])) - (deg_to_rad(float(w[3])) if w.size() > 3 else 0.0))
			"hour":
				hour = float(w[1])
				realm.show_hour(hour)
			"look":
				yaw = -deg_to_rad(float(w[1]))
				pitch = deg_to_rad(float(w[2]))
			"press":
				press(OS.find_keycode_from_string(w[1]))
			"key":                                           # key W+Shift SECONDS
				for k in w[1].split("+"):
					_keys[k] = true
				var from := feet
				var most := 0.0
				var many := int(float(w[2]) * 30.0)
				for i in many:
					var t := Time.get_ticks_usec()
					_process(1.0 / 30.0)
					horse._process(1.0 / 30.0)
					await get_tree().physics_frame
					most = maxf(most, (Time.get_ticks_usec() - t) / 1000.0)
				_keys.clear()
				print("ROAM %s for %s s: from %s to %s, %.1f m, solid %d, %s, longest frame %.0f ms" % [w[1], w[2], from.snapped(Vector3.ONE * 0.1), feet.snapped(Vector3.ONE * 0.1), from.distance_to(feet), solids._up.size(), "riding" if riding else "on foot", most])
			"follow":                                        # follow N [FROM]: rides along the whole road and says where it does not get on
				RenderingServer.render_loop_enabled = false
				var r: Array = realm.told.roads[int(w[1])]
				var i := int(float(w[2]) / 8.0) if w.size() > 2 else 0
				go_to(Vector3(r[i][0], 0, r[i][1]), 0.0)
				_keys = {"W": true}
				var stuck := []
				var since := 0
				var times := []
				while i < r.size() - 1:
					var to := Vector3(r[i + 1][0] - feet.x, 0, r[i + 1][1] - feet.z)
					horse.yaw = Horse.yaw_to(to)
					yaw = horse.yaw
					_keys.erase("Shift") if to.length() < 3.0 else _keys.set("Shift", true)
					var t := Time.get_ticks_usec()
					_process(1.0 / 20.0)
					horse._process(1.0 / 20.0)
					await get_tree().physics_frame
					times.append((Time.get_ticks_usec() - t) / 1000.0)
					since += 1
					if to.length() < 4.0:
						i += 1
						since = 0
					elif since > 90:
						var what := ""
						body.global_position = feet
						var hit := body.move_and_collide(to.normalized() * 2.0, true)
						if hit:
							what = "solid at %s" % hit.get_position().snapped(Vector3.ONE * 0.1)
						stuck.append("%s %s, ground from %.1f to %.1f %s" % [i * 8, feet.snapped(Vector3.ONE * 0.1), feet.y, realm.floor_at(r[i + 1][0], r[i + 1][1]), what])
						i += 2
						go_to(Vector3(r[mini(i, r.size() - 1)][0], 0, r[mini(i, r.size() - 1)][1]), 0.0)
						since = 0
				_keys.clear()
				times.sort()
				print("ROAM road %s, %d m, stuck %d times: %s; frames: middle %.1f ms, longest %.1f ms" % [w[1], r.size() * 8, stuck.size(), stuck, times[times.size() / 2], times[-1]])
				RenderingServer.render_loop_enabled = true
			"shot":
				_dot.queue_redraw()
				for i in 6:
					await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(a[0].path_join(w[1] + ".png"))
				print("SHOT ", w[1], " at ", cam.global_position.round())
