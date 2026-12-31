extends Node
## Out on the open sea in a small boat, to try the water by hand. No game in it yet: no goal, no way to fall in.
##   godot res://lands/ocean/try.tscn      (Windows: preset "Windows sea", its own feature `sea` starts this scene and not the kitchen)

const WINDS := [[3.0, "Calm"], [8.0, "Fresh wind"], [13.0, "Rough sea"], [19.0, "Gale"], [26.0, "Storm"]]
const FASTEST := 4.5                                         # metres a second
const DAY := 0.10                                            # hours a second while the hours run

var view := PixelView.new()
var world := Node3D.new()
var cam := Camera3D.new()
var land: Land
var boat: Floater
var hour := 9.5
var runs := false
var strong := 1
var outside := false
var yaw := 0.0                                               # where one looks, from the bow
var pitch := -0.08
var _wants := 0.0
var _told := -1.0
var _round := 0.6
var _words := Label.new()
var _says := Label.new()
var _show := 12.0
var _eye := Vector3.ZERO


func _ready() -> void:
	get_window().title = "The open sea"
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	add_child(view)
	view.view.add_child(world)
	land = Land.of("ocean")
	land.ink = view.ink.material_override
	world.add_child(land)
	world.add_child(cam)
	cam.near = 0.05
	cam.far = 5000.0
	cam.fov = 75.0
	cam.make_current()
	view.use_camera(cam)
	boat = land.own.boat
	land.own.sounds = true
	land.own.wind = WINDS[strong][0]
	land.own.sea.waves.settle()
	land.show_hour(hour)
	for l: Label in [_words, _says]:
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", Color(0.93, 0.91, 0.84))
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.06))
		l.add_theme_constant_override("outline_size", 6)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
	_words.position = Vector2(24, 20)
	_words.text = "Mouse   look\nW S   faster, slower\nA D   steer\n1 to 5   calm to storm\nT   let the hours run\nC   see the boat from outside\nH   hide this\nEsc   free the mouse, again to leave"
	_says.position = Vector2(24, 20)
	_says.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw = wrapf(yaw - e.relative.x * 0.0022, -PI, PI)
		pitch = clampf(pitch - e.relative.y * 0.0022, -1.3, 1.3)
	elif e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				strong = e.physical_keycode - KEY_1
				land.own.wind = WINDS[strong][0]
				_say(WINDS[strong][1])
			KEY_T:
				runs = not runs
				_say("The hours run" if runs else "The hours stand still")
			KEY_C:
				outside = not outside
			KEY_H:
				_words.visible = not _words.visible
				_says.visible = false
			KEY_ESCAPE:
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				else:
					get_tree().quit()


func _say(what: String) -> void:
	_says.text = what
	_says.position.y = 20.0 if not _words.visible else _words.position.y + _words.size.y + 14.0
	_says.visible = true
	_show = 3.0


func _process(dt: float) -> void:
	_show -= dt
	if _show < 0.0:
		_says.visible = false
	var push := float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	_wants = clampf(_wants + push * dt * 1.6, 0.0, FASTEST)
	boat.going = lerpf(boat.going, _wants, 1.0 - exp(-dt * 0.9))
	var turn := float(Input.is_physical_key_pressed(KEY_A)) - float(Input.is_physical_key_pressed(KEY_D))
	boat.turning = lerpf(boat.turning, turn * (0.16 + 0.05 * boat.going), 1.0 - exp(-dt * 1.8))
	if runs:
		hour = fposmod(hour + dt * DAY, 24.0)
	_round -= dt
	if _round < 0.0:                                          # the sky goes with the wind, a little at a time
		_round = 0.1
		land.show_hour(hour)
	_look(dt)


func _look(dt: float) -> void:
	var up := boat.global_basis.y.lerp(Vector3.UP, 0.55).normalized()      # one keeps oneself upright, but not all the way
	var way := boat.yaw + yaw
	var to := Vector3(cos(way) * cos(pitch), sin(pitch), -sin(way) * cos(pitch))
	if outside:
		var p := boat.global_position + Vector3(0, 0.8, 0) - to * 9.0
		var least: float = land.own.sea.waves.height(Vector2(p.x, p.z), 0.0, 6.0) + 0.7
		p.y = maxf(p.y, least)
		_eye = p if _eye == Vector3.ZERO else _eye.lerp(p, 1.0 - exp(-dt * 9.0))
		cam.look_at_from_position(_eye, boat.global_position + Vector3(0, 0.8, 0))
	else:
		_eye = Vector3.ZERO
		cam.global_position = boat.global_position + boat.global_basis * Vector3(-0.6, -0.38, 0.0) + up * 1.62
		cam.look_at(cam.global_position + to, up)
