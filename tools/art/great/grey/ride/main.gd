extends Control
## The grey ride: the real land of the first forest, 6.6 km wide, in plain grey, to be ridden through and judged. Throwaway: nothing of the game itself is changed by it.

const SEAT := 2.24                                            # eyes over the ground on horseback: saddle 1.425, and how one sits on it (core/cook.gd)
const TALL := 1.64
const WALK := 3.9
const RUN := 5.6
const PLACES := ["Camp", "Village", "Wide hill", "Sea bay", "North coast", "Deep wood"]
const HOURS := ["Morning", "Noon", "Evening"]
# sun: how high, where (degrees from north over east; south is 180). 10 September, 46.7 north
const LIGHT := [
	{high = 17.0, at = 103.0, sun = Vector3(0.86, 0.66, 0.45), amb = Vector3(0.53, 0.55, 0.60), near = Vector3(0.70, 0.66, 0.60), top = Vector3(0.36, 0.43, 0.52), by = Vector3(0.98, 0.84, 0.64), haze = 1.0 / 5200.0},
	{high = 47.0, at = 180.0, sun = Vector3(0.80, 0.77, 0.69), amb = Vector3(0.56, 0.59, 0.63), near = Vector3(0.68, 0.71, 0.73), top = Vector3(0.34, 0.45, 0.57), by = Vector3(0.90, 0.88, 0.82), haze = 1.0 / 8000.0},
	{high = 10.0, at = 262.0, sun = Vector3(0.86, 0.52, 0.30), amb = Vector3(0.47, 0.48, 0.55), near = Vector3(0.68, 0.55, 0.46), top = Vector3(0.28, 0.33, 0.44), by = Vector3(0.98, 0.70, 0.44), haze = 1.0 / 5600.0}]

var land: RefCounted
var view := preload("res://view.gd").new()
var mount := preload("res://mount.gd").new()
var screen := PixelView.new()
var cam := Camera3D.new()
var sun := DirectionalLight3D.new()
var env := Environment.new()
var horse := Horse.new()
var camp := Node3D.new()
var me := Vector2.ZERO                                        # where one stands, on the land
var feet := 0.0
var up := 0.0                                                 # speed of the feet, falling or not
var yaw := 0.0
var pitch := -0.05
var riding := true
var mounting := 1.0                                           # 0..1 on the way up
var _from := Vector3.ZERO
var hour := 1.0
var hour_to := 1
var trees := true
var ridden := 0.0
var gone := 0.0
var last := ""
var auto := Callable()                                        # a test steers: gives [keys, fast]
var places: Array = []                                        # [where, which way one looks]
var _line := Label.new()
var _say := Label.new()
var _count := Label.new()
var _help := Label.new()
var map := preload("res://map.gd").new()
var _said := 0.0
var _whoa := false
var _bob := 0.0
var _hoofs: Array[AudioStreamPlayer] = []
var _wind := AudioStreamPlayer.new()
var _quit_t := 0.0
var _times := {}                                              # place -> frame times
var _slow := PackedFloat32Array()
var _write := 0.0
var _tick := 0
var _card := 0.0                                              # milliseconds the graphics card needs for a picture,
var _cards := {}                                              # and the most of it on the way from each place
var _cull := 0.0
var _shake := Vector2.ZERO
var resting := false
var _trust := true                                            # the window says truly whether it is in front
var _here_at := 0                                             # when the window last was in front, in milliseconds


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words()
	_tell("One moment, the land is being laid out ...", 99.0)
	await get_tree().process_frame
	await get_tree().process_frame
	land = preload("res://land.gd").new()
	mount.land = land
	_picture()
	var i: Dictionary = land.info
	var p := func(k: String) -> Vector2: return Vector2(i[k][0], i[k][1])
	var s := Vector2(i.road[int(i.at_camp)][0], i.road[int(i.at_camp)][1])
	places = [[s, _to(s, p.call("camp"))], [Vector2(i.road[140][0], i.road[140][1]), _to(Vector2(i.road[140][0], i.road[140][1]), p.call("village"))], [p.call("hill"), 0.0], [_back_from_sea(p.call("bay")), 0.0], [_back_from_sea(p.call("north")), 0.0], [_free_spot(p.call("wood")), 0.0]]
	places[5][1] = _free_way(places[5][0])
	for k in [2, 3, 4]:
		places[k][1] = _widest(places[k][0])
	_light(1.0)
	jump(0, false)
	map.lay(self)
	_tell("The first forest, in grey\nW rides, A and D turn\nMouse looks around, Shift gallops\nM shows the big map, H all keys", 9.0)
	var a := OS.get_cmdline_user_args()
	if a.has("test"):
		var t: Node = load("res://test.gd").new()
		t.main = self
		t.args = a.slice(a.find("test") + 1)
		add_child(t)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		Engine.max_fps = _pace()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _to(a: Vector2, b: Vector2) -> float:
	return atan2(-(b.x - a.x), -(b.y - a.y))


## the road ends at the water: one stands a little before it
func _back_from_sea(p: Vector2) -> Vector2:
	var best := p
	var cost := INF
	for r in range(0, 240, 4):
		for k in 24:
			var q := p + Vector2.from_angle(TAU * k / 24.0) * r
			if land.deep(q.x, q.y) > 0.0 or land.trunks(q.x, q.y, 4.0).size() > 0:
				continue
			var near := 99.0
			var wide := 0
			for a in 16:
				for d: float in [5.0, 9.0, 14.0, 40.0, 70.0]:
					var w := q + Vector2.from_angle(TAU * a / 16.0) * d
					if land.deep(w.x, w.y) > 0.3 and land.height(w.x, w.y) < 0.0:
						near = minf(near, d)
						wide += int(d > 30.0)
			if near > 20.0 or wide < 8:                      # a brook is no sea
				continue
			var c: float = near * 4.0 + r * 0.12 + absf(land.height(q.x + 3.0, q.y) - land.height(q.x - 3.0, q.y)) * 8.0 + absf(land.height(q.x, q.y + 3.0) - land.height(q.x, q.y - 3.0)) * 8.0 + land.trunks(q.x, q.y, 9.0).size() * 2.0
			if c < cost:
				cost = c
				best = q
	return best


## a place in the wood with no trunk right before one's nose
func _free_spot(p: Vector2) -> Vector2:
	var best := p
	var most := 0.0
	for z in range(-24, 25, 3):
		for x in range(-24, 25, 3):
			var q := p + Vector2(x, z)
			var r := 9.0
			for t: Vector3 in land.trunks(q.x, q.y, 9.0):
				r = minf(r, Vector2(t.x, t.y).distance_to(q))
			if r > most and land.deep(q.x, q.y) == 0.0:
				most = r
				best = q
	return best


func _free_way(p: Vector2) -> float:
	var best := 0.0
	var most := -1.0
	for k in 48:
		var a := TAU * k / 48.0
		var d := Vector2(-sin(a), -cos(a))
		var least := 40.0
		for t: Vector3 in land.trunks(p.x, p.y, 40.0):
			var q := Vector2(t.x, t.y) - p
			if q.dot(d) > 0.0 and absf(q.cross(d)) < 1.0 + q.dot(d) * 0.06:
				least = minf(least, q.dot(d))
		if least > most:
			most = least
			best = a
	return wrapf(best, -PI, PI)


## the way with the longest free view over the round land, looked at from a rider's height
func _widest(p: Vector2) -> float:
	var best := -INF
	var out := 0.0
	var h: float = land.height(p.x, p.y) + SEAT
	for k in 48:
		var a := TAU * k / 48.0
		var d := Vector2(-sin(a), -cos(a))
		var top := -INF
		var got := 0.0
		for n in range(1, 60):
			var far := 8.0 * n * (1.0 + n * 0.09)
			var q := p + d * far
			var wood := 20.0 if far > 60.0 and _wooded(q) else 0.0
			var s: float = (maxf(land.height(q.x, q.y), 0.0) + wood - far * far * PI / 300000.0 - h) / far
			if s >= top:
				got += sqrt(far)
				top = s
		if got > best:
			best = got
			out = a
	return wrapf(out, -PI, PI)


func _wooded(q: Vector2) -> bool:
	return view._closed(q.x, q.y) > 0.5


# ------------------------------------------------------------------ what one sees

func _picture() -> void:
	screen.look = 2
	add_child(screen)
	move_child(screen, 0)
	var rs := RenderingServer
	rs.global_shader_parameter_set("world_noise", ImageTexture.create_from_image(Image.create_from_data(64, 64, false, Image.FORMAT_R8, Marshalls.base64_to_raw(preload("res://noise.gd").DOTS))))
	var f := FastNoiseLite.new()
	f.frequency = 0.022
	f.fractal_octaves = 4
	var a := f.get_seamless_image(256, 256)
	f.seed = 7
	var b := f.get_seamless_image(256, 256)
	a.convert(Image.FORMAT_L8)
	b.convert(Image.FORMAT_L8)
	var raw := PackedByteArray()
	raw.resize(256 * 256 * 2)
	var ra := a.get_data()
	var rb := b.get_data()
	for k in 65536:
		raw[k * 2] = ra[k]
		raw[k * 2 + 1] = rb[k]
	var i := Image.create_from_data(256, 256, false, Image.FORMAT_RG8, raw)
	i.generate_mipmaps()
	rs.global_shader_parameter_set("g_puffs", ImageTexture.create_from_image(i))
	screen.view.add_child(view)
	view.begin(land)
	RenderingServer.viewport_set_measure_render_time(screen.view.get_viewport_rid(), true)
	var we := WorldEnvironment.new()
	var sky := Sky.new()
	sky.sky_material = ShaderMaterial.new()
	sky.sky_material.shader = preload("res://sky.gdshader")
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	we.environment = env
	view.add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 96.0
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.2
	sun.directional_shadow_split_3 = 0.5
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.0
	view.add_child(sun)
	cam.near = 0.08
	cam.far = 30000.0
	cam.fov = 68.0
	view.add_child(cam)
	cam.make_current()
	screen.use_camera(cam)
	horse.dress("brown", ["Packs"])
	Horse.also(horse.bones.bones, "res://assets/horse/saddle.glb", "res://assets/horse/saddle.png")
	horse.ground = func(p: Vector3) -> float: return land.floor_at(p.x + view.zero.x, p.z + view.zero.y)
	horse.led = _lead
	horse.set_process(false)
	horse.stepped.connect(_hoof)
	view.add_child(horse)
	_camp()
	for n in 5:
		var s := AudioStreamPlayer.new()
		s.stream = load("res://assets/sound/hoof_%d.ogg" % n)
		add_child(s)
		_hoofs.append(s)
	_wind.stream = load("res://assets/sound/wind.ogg")
	_wind.volume_db = -24.0
	_wind.finished.connect(_wind.play)
	add_child(_wind)
	_wind.play()


## the real cart and the real fire, and nothing else
func _camp() -> void:
	var c: Array = land.info.camp
	var at := Vector2(c[0], c[1])
	camp.set_meta("at", at)
	view.add_child(camp)
	var road := Vector2(land.info.road[int(land.info.at_camp)][0], land.info.road[int(land.info.at_camp)][1])
	var face := _to(at, road)
	var cart := Node3D.new()
	for m in ThinCart.look():
		cart.add_child(m)
		if m.name == "Cart":
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var out := (road - at).normalized()
	_sets(cart, at + out * 2.2, face)
	var fire := Hearth.new()
	var side := at - out * 1.2 + Vector2(-out.y, out.x) * 4.2
	_sets(fire, side, 0.0)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.58, 0.26)
	glow.light_energy = 0.9
	glow.omni_range = 6.0
	glow.position = Vector3(0, 0.7, 0)
	fire.add_child(glow)
	var s: Object = view.Shape.new()
	for k in 13:
		var a := TAU * k / 13.0
		var r := 0.60 + 0.02 * sin(k * 2.7)
		var w := 0.125 + 0.018 * sin(k * 1.9)
		var q := side + Vector2(cos(a), sin(a)) * r
		var g := 0.36 + 0.05 * sin(k * 3.1)
		s.box(Transform3D(Basis.from_euler(Vector3(0.1 * sin(k * 5.0), -a + 0.2 * sin(k * 3.3), 0.12 * sin(k * 2.0))), Vector3(q.x - at.x, land.height(q.x, q.y) + 0.05, q.y - at.y)), Vector3(-0.11, -0.12, -w), Vector3(0.11, 0.10, w), Color(g, g, g))
	view.add_shape(s, at)


func _sets(n: Node3D, at: Vector2, a: float) -> void:
	n.set_meta("at", at)
	n.set_meta("y", land.height(at.x, at.y))
	n.rotation.y = a
	camp.add_child(n)


func _words() -> void:
	var font: Font = load("res://assets/ui/chalk.ttf")
	var box := CanvasLayer.new()
	box.layer = 5
	add_child(box)
	box.add_child(map)
	for l: Array in [[_line, 30, PRESET_BOTTOM_LEFT, 0], [_say, 36, PRESET_TOP_WIDE, 1], [_count, 22, PRESET_TOP_LEFT, 0], [_help, 30, PRESET_CENTER, 1]]:
		var n: Label = l[0]
		n.add_theme_font_override("font", font)
		n.set_meta("big", l[1])
		n.add_theme_color_override("font_color", Color(0.94, 0.92, 0.86))
		n.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.05, 0.9))
		n.horizontal_alignment = l[3] as HorizontalAlignment
		n.set_anchors_preset(l[2])
		n.grow_horizontal = Control.GROW_DIRECTION_BEGIN if l[3] == 2 else (Control.GROW_DIRECTION_BOTH if l[2] == PRESET_CENTER else Control.GROW_DIRECTION_END)
		n.grow_vertical = Control.GROW_DIRECTION_BEGIN if l[2] == PRESET_BOTTOM_LEFT else (Control.GROW_DIRECTION_BOTH if l[2] == PRESET_CENTER else Control.GROW_DIRECTION_END)
		box.add_child(n)
	_help.text = "W A S D   ride or walk\nMouse   look around\nShift   gallop or run\nE   get down, get up\n1 2 3 4 5 6   camp, village, hill, sea bay, north coast, deep wood\nM   big map\nL   morning, noon, evening\nT   trees away and back\nP   other picture\nEsc   leave"
	_help.visible = false
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var k := get_viewport().get_visible_rect().size.y / 720.0
	for n: Label in [_line, _say, _count, _help]:
		n.add_theme_font_size_override("font_size", int(n.get_meta("big") * k))
		n.add_theme_constant_override("outline_size", int(9 * k))
	_line.offset_left = 22 * k
	_line.offset_bottom = -12 * k
	_say.offset_top = 64 * k
	_count.offset_left = 14 * k
	_count.offset_top = 8 * k


func _tell(t: String, secs := 4.0) -> void:
	_say.text = t
	_said = secs


# ------------------------------------------------------------------ keys

## _input, not _unhandled_input: this node is a Control over the whole window, and such a one keeps every movement of the mouse for itself
func _input(e: InputEvent) -> void:
	if land == null or auto.is_valid():
		return
	if resting and (e is InputEventMouseButton or e is InputEventKey) and e.pressed:      # whoever clicks is here, whatever the window says about itself
		_trust = false
		_rest(false)
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw = wrapf(yaw - e.relative.x * 0.0022, -PI, PI)
		pitch = clampf(pitch - e.relative.y * 0.0022, -1.4, 1.35)
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.physical_keycode
		if k >= KEY_1 and k <= KEY_6:
			jump(k - KEY_1)
		elif k == KEY_E or k == KEY_SPACE:
			_up_or_down()
		elif k == KEY_L:
			hour_to = (hour_to + 1) % 3
			_tell(HOURS[hour_to])
		elif k == KEY_T:
			trees = not trees
			_tell("Trees are back" if trees else "Without trees")
		elif k == KEY_P:
			screen.choose((screen.look + 1) % 3, false)
			_tell(screen.LOOKS[screen.look].title)
		elif k == KEY_M:
			map.big = not map.big
			_help.visible = false
		elif k == KEY_H or k == KEY_F1:
			_help.visible = not _help.visible
			map.big = false
		elif k == KEY_ESCAPE and map.big:
			map.big = false
		elif k == KEY_ESCAPE:
			if _quit_t > 0.0:
				_speed_file()
				get_tree().quit()
			_quit_t = 4.0
			_help.visible = true
			_tell("Esc once more leaves", 4.0)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and land:
		_speed_file()


## Put away what the game's own code keeps outside the tree (the cart's model), or the engine trips on it while it closes: an access violation on Windows, every time
func _exit_tree() -> void:
	Paint.forget()


## Minimized or behind another window nothing is drawn, nothing moves and nothing sounds: the card rests. Asked every time instead of waiting for a message, and a click or a key wakes it too, so that it can never stay asleep
func _rests() -> bool:
	if auto.is_valid() or OS.get_cmdline_user_args().has("test") or DisplayServer.get_name() == "headless":
		return false
	var now := Time.get_ticks_msec()
	var front := get_window().has_focus() and get_window().mode != Window.MODE_MINIMIZED
	_trust = _trust or front
	if front or not _trust or _here_at == 0:
		_here_at = now
	if resting and _here_at == now:
		_rest(false)
	elif not resting and now - _here_at > 400:
		_rest(true)
	return resting


## A little more than the screen can show: where the driver has V-sync switched off, the card would else draw as many as it can
func _pace() -> int:
	var s := DisplayServer.screen_get_refresh_rate()
	return ceili(s) + 10 if s > 20.0 else 0


func _rest(on: bool) -> void:
	resting = on
	_tick = 0
	AudioServer.set_bus_mute(0, on)
	_wind.stream_paused = on
	Engine.max_fps = 10 if on else _pace()
	if on:
		_speed_file()
		_tell("Resting. Click here to ride on", 99.0)
		_say.modulate.a = 1.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		screen.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		for k in 3:                                              # the words are still drawn, over the last picture
			await get_tree().process_frame
		if resting:
			RenderingServer.render_loop_enabled = false
	else:
		RenderingServer.render_loop_enabled = true
		screen.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_said = 0.0
		_say.modulate.a = 0.0
		if _quit_t <= 0.0:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _keys() -> Vector2:
	var k := Vector2.ZERO
	k.x = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	k.y = float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	return k


func jump(n: int, tell := true) -> void:
	mount.stands(places[n][0], places[n][1])
	yaw = mount.yaw
	pitch = -0.04
	riding = true
	mounting = 1.0
	_whoa = false
	me = mount.at
	_settle(me)
	horse.stand_at(_here(me, 0.0), mount.yaw)
	last = PLACES[n]
	ridden = 0.0
	gone = 0.0
	view.still = true
	if tell:
		_tell(PLACES[n])


func _here(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x - view.zero.x, y, p.y - view.zero.y)


## the engine's zero comes along, by whole steps
func _settle(p: Vector2) -> void:
	var to := (p / 256.0).round() * 256.0
	if to != view.zero:
		var by: Vector2 = to - view.zero
		view.shifted(by)
		horse.position -= Vector3(by.x, 0, by.y)
		for f in horse._feet:
			f.at -= Vector3(by.x, 0, by.y)
			f.from -= Vector3(by.x, 0, by.y)
		_from -= Vector3(by.x, 0, by.y)
		cam.position -= Vector3(by.x, 0, by.y)


func _up_or_down() -> void:
	if riding:
		_whoa = true
	elif me.distance_to(mount.at) < 3.2:
		riding = true
		mounting = 0.0
		_from = _here(me, feet + TALL)
	else:
		mount.stands(_beside(me), yaw)                          # it has followed you: nobody has to look for it in the wood
		horse.stand_at(_here(mount.at, 0.0), yaw)
		_tell("Your horse has come after you")


func _beside(p: Vector2) -> Vector2:
	for r: float in [1.6, 2.6, 4.0, 6.0]:
		for k in 8:
			var q := p + Vector2.from_angle(TAU * k / 8.0 + 0.4) * r
			mount.at = q
			mount._asked = Vector2.INF
			if mount.room(q) > 0.75 and land.deep(q.x, q.y) < 0.5:
				return q
	return p


func _down() -> void:
	_whoa = false
	riding = false
	var side := Vector2(cos(mount.yaw), -sin(mount.yaw))
	var best := -INF
	for s: float in [-1.0, 1.0]:
		var q: Vector2 = mount.at + side * s * 1.0
		var r: float = mount.room(q)
		if r > best:
			best = r
			me = q
	feet = land.floor_at(me.x, me.y)
	up = 0.0


# ------------------------------------------------------------------ every frame

func _lead(_dt: float) -> void:
	horse.position = _here(mount.at, land.floor_at(mount.at.x, mount.at.y))
	horse.yaw = mount.yaw
	horse.speed = mount.v
	horse._turning = mount.turning


func _process(dt: float) -> void:
	if land == null or not horse.bones or places.is_empty():
		return
	if _rests():
		return
	_log(dt)
	dt = minf(dt, 0.05)
	var keys := _keys()
	var fast := Input.is_physical_key_pressed(KEY_SHIFT)
	if auto.is_valid():
		var a: Array = auto.call()
		keys = a[0]
		fast = a[1]
	var was := me
	if riding:
		if mounting < 1.0:
			mounting = minf(1.0, mounting + dt / 0.95)
			keys = Vector2.ZERO
		keys = _turns_back(keys)
		var y := mount.means
		mount.step(keys, fast, _whoa, dt)
		yaw = wrapf(yaw + angle_difference(y, mount.means), -PI, PI)               # the eyes stay on the way, while the horse goes round a trunk
		me = mount.at
		feet = land.floor_at(me.x, me.y)
		if _whoa and absf(mount.v) < 2.4:
			_down()
	else:
		mount.step(Vector2.ZERO, false, true, dt)
		_walks(keys, fast, dt)
	ridden += me.distance_to(was)
	gone += dt
	horse.reined = riding
	horse.frame(dt)
	if maxf(absf(me.x - view.zero.x), absf(me.y - view.zero.y)) > 400.0:
		_settle(me)
	_look(dt)
	_light(dt)
	_arrive()
	_said -= dt
	_quit_t -= dt
	if _quit_t <= 0.0 and _quit_t + dt > 0.0:
		_help.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_say.modulate.a = 0.0 if map.big else clampf(_said * 2.0, 0.0, 1.0)      # not over the names on the map
	_line.text = "From %s: %d:%02d, %s m" % [_low(last), int(gone) / 60, int(gone) % 60, _thousands(ridden)]


static func _low(t: String) -> String:
	return {"Camp": "the camp", "Village": "the village", "Wide hill": "the hill", "Sea bay": "the sea bay", "North coast": "the north coast", "Deep wood": "the deep wood"}.get(t, t)


static func _thousands(m: float) -> String:
	return "%d,%03d" % [int(m) / 1000, int(m) % 1000] if m >= 1000.0 else str(int(m))


## Past the edge of the made land it goes on a little, then the horse turns round by itself
func _turns_back(keys: Vector2) -> Vector2:
	var out := maxf(maxf(-me.x, me.x - 6656.0), maxf(-me.y, me.y - 6656.0))
	if out < 240.0:
		return keys
	var to := angle_difference(mount.yaw, _to(me, Vector2(3328, 3328)))
	if absf(to) < 0.5:
		return keys
	if _said < 1.0:
		_tell("The first land ends here. Your horse turns back.", 5.0)
	return Vector2(-signf(to), -1.0)


func _walks(keys: Vector2, fast: bool, dt: float) -> void:
	var d := Vector2.ZERO
	if keys != Vector2.ZERO:
		d = keys.normalized().rotated(-yaw)
	mount._asked = Vector2.INF
	var horse_at := mount.at
	mount.at = me                                             # it knows which trunks are near
	var step_ := d * (RUN if fast else WALK) * dt
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.4, -1.4]:
		var to := me + step_.rotated(turn) * cos(turn)
		var r := mount.room(to)
		var rise: float = (land.floor_at(to.x, to.y) - feet) / maxf(to.distance_to(me), 0.001)
		if (r > 0.28 or r > mount.room(me)) and land.deep(to.x, to.y) < 1.15 and rise < 1.3 and (to.distance_to(horse_at) > 0.75 or to.distance_to(horse_at) > me.distance_to(horse_at)) and maxf(maxf(-to.x, to.x - 6656.0), maxf(-to.y, to.y - 6656.0)) < 260.0:
			me = to
			break
	mount.at = horse_at
	var g: float = land.floor_at(me.x, me.y)
	if feet > g + 0.35:
		up -= 9.8 * dt
		feet = maxf(g, feet + up * dt)
	else:
		up = 0.0
		feet = lerpf(feet, g, 1.0 - exp(-22.0 * dt)) if absf(feet - g) < 0.35 else g


func _look(dt: float) -> void:
	var p: Vector3
	if riding:
		_bob += absf(mount.v) * dt * (2.3 if mount.v < 6.0 else 1.5)
		var much := clampf(absf(mount.v) / 8.0, 0.0, 1.0) * 0.035
		p = horse.global_transform * horse.bones.carried("body", Vector3(0, 1.425, 0.12)) + Vector3.UP * (SEAT - 1.425 + sin(_bob) * much)      # one sits where the saddle is, also when the horse stands on a slope
		p.y = lerpf(cam.position.y, p.y, 1.0 - exp(-14.0 * dt)) if absf(cam.position.y - p.y) < 0.6 and mounting >= 1.0 else p.y
		if mounting < 1.0:
			var e := smoothstep(0.0, 1.0, mounting)
			p = _from.lerp(p, e) + Vector3.UP * 0.25 * sin(PI * e)
			yaw = lerp_angle(yaw, mount.yaw, e * 0.2)
	else:
		p = _here(me, feet + TALL)
	cam.position = p
	cam.rotation = Vector3(pitch, yaw, 0)
	view.show_from(p)
	view.still = false
	for n: Node3D in camp.get_children():
		var at: Vector2 = n.get_meta("at")
		n.position = _here(at, n.get_meta("y") - at.distance_squared_to(me) * PI / 300000.0)
		n.visible = at.distance_squared_to(me) < 250000.0


func _light(dt: float) -> void:
	var want := float(hour_to)
	hour = want if dt >= 1.0 else move_toward(hour, want, dt * (0.7 if hour_to != 0 or hour < 1.0 else 1.4))
	var a: Dictionary = LIGHT[int(hour)]
	var b: Dictionary = LIGHT[mini(int(hour) + 1, 2)]
	var t := hour - int(hour)
	var high := deg_to_rad(lerpf(a.high, b.high, t))
	var az := deg_to_rad(lerpf(a.at, b.at, t))
	var way := Vector3(sin(az) * cos(high), sin(high), -cos(az) * cos(high))
	var rs := RenderingServer
	rs.global_shader_parameter_set("g_sun", way)
	var s: Vector3 = a.sun.lerp(b.sun, t)
	var m: Vector3 = a.amb.lerp(b.amb, t)
	rs.global_shader_parameter_set("g_sun_col", s)
	rs.global_shader_parameter_set("g_amb", m)
	rs.global_shader_parameter_set("g_near_sky", a.near.lerp(b.near, t))
	rs.global_shader_parameter_set("g_top_sky", a.top.lerp(b.top, t))
	rs.global_shader_parameter_set("g_by_sun", a.by.lerp(b.by, t))
	rs.global_shader_parameter_set("g_haze", lerpf(a.haze, b.haze, t))
	_cull = move_toward(_cull, float(trees), dt * 1.5) if dt < 1.0 else float(trees)
	rs.global_shader_parameter_set("g_trees", _cull)
	sun.look_at_from_position(Vector3.ZERO, -way, Vector3.UP)
	sun.light_color = Color(s.x, s.y, s.z)
	env.ambient_light_color = Color(m.x, m.y, m.z)
	env.ambient_light_energy = 0.9


## a place counts when one comes to it
func _arrive() -> void:
	for n in PLACES.size():
		if PLACES[n] != last and me.distance_to(places[n][0]) < (45.0 if n < 2 else 30.0):
			_tell("%s. From %s %d:%02d, %s m" % [PLACES[n], _low(last), int(gone) / 60, int(gone) % 60, _thousands(ridden)], 9.0)
			last = PLACES[n]
			gone = 0.0
			ridden = 0.0


func _hoof(_foot: int, hard: float) -> void:
	var s := _hoofs[randi() % 5]
	var on_wood: bool = not land.deck(mount.at.x, mount.at.y).is_empty()
	s.volume_db = linear_to_db(clampf(0.10 + hard * 0.18, 0.02, 0.5)) + (4.0 if on_wood else 0.0)
	s.pitch_scale = randf_range(0.88, 1.06) * (0.8 if on_wood else 1.0)
	s.play()


# ------------------------------------------------------------------ how fast it runs

func _log(dt: float) -> void:
	var now := Time.get_ticks_usec()                          # the engine's own step is never longer than an eighth of a second, a real hitch is
	if _tick:
		dt = (now - _tick) / 1e6
	_tick = now
	_slow.append(dt)
	if _slow.size() > 240:
		_slow = _slow.slice(120)
	if Engine.get_process_frames() % 20 == 0:
		var sum := 0.0
		for x in _slow:
			sum += x
		_count.text = "%d" % roundi(_slow.size() / maxf(sum, 0.001))
	if gone > 3.0:                                            # not the moment of a jump
		if not _times.has(last):
			_times[last] = PackedFloat32Array()
		if _times[last].size() < 200000:
			_times[last].append(dt)
	_card += (RenderingServer.viewport_get_measured_render_time_gpu(screen.view.get_viewport_rid()) - _card) * 0.05
	_cards[last] = maxf(_cards.get(last, 0.0), _card) if gone > 3.0 else _cards.get(last, 0.0)
	_write += dt
	if _write > 20.0:
		_write = 0.0
		_speed_file()


func _speed_file() -> void:
	if auto.is_valid() or OS.get_cmdline_user_args().has("test"):
		return
	var t := "Grey ride, how fast it ran\n%s, %s\nWindow %s, picture %s, vsync %s\n\n" % [RenderingServer.get_video_adapter_name(), OS.get_processor_name(), get_window().size, screen.view.size, DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED]
	for k: String in _times:
		var a: PackedFloat32Array = _times[k].duplicate()
		if a.size() < 20:
			continue
		a.sort()
		var sum := 0.0
		for x in a:
			sum += x
		t += "From %s: %d pictures a second, slowest hundredth %d, longest single one %d ms, the graphics card alone needs up to %.1f ms, over %d s\n" % [_low(k), roundi(a.size() / sum), roundi(1.0 / a[int(a.size() * 0.99)]), roundi(a[-1] * 1000.0), _cards.get(k, 0.0), int(sum)]
	for dir: String in [OS.get_executable_path().get_base_dir(), OS.get_user_data_dir()]:
		var f := FileAccess.open(dir.path_join("grey-ride-speed.txt"), FileAccess.WRITE)
		if f:
			f.store_string(t)
			return
