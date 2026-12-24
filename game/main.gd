class_name Main
extends Node
## Puts the picture, the kitchen, the hands and the signs together.

var view := PixelView.new()
var world := Node3D.new()
var kitchen := Kitchen.new()
var mouse := MouseInput.new()
var touch := TouchInput.new()
var hud := Hud.new()
var title_cam := Camera3D.new()
var forest := AudioStreamPlayer.new()
var cooking := false
var _t := 0.0
var _keep := []                 # where you stood, for coming back after a cut
var _check: SpeedCheck


func _ready() -> void:
	get_tree().quit_on_go_back = false
	add_child(view)
	view.view.add_child(world)
	world.add_child(Clearing.new())
	kitchen.name = "Kitchen"
	kitchen.view = view
	world.add_child(kitchen)
	Net.kitchen = kitchen
	Sfx.move_in(world)
	title_cam.fov = 40
	title_cam.far = 70
	title_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(title_cam)
	add_child(hud)
	add_child(mouse)
	add_child(touch)
	for i in [mouse, touch]:
		i.view = view
	touch.hud = hud
	hud.start.connect(start)
	hud.go.connect(go)
	hud.leave.connect(leave)
	hud.check.connect(speed_check)
	hud.redraw_mode.connect(_other_mode)
	hud.tidy.connect(kitchen.tidy)
	hud.pressed_button.connect(_button)
	Net.joined.connect(_joined)
	Net.failed.connect(_failed)
	Net.lost.connect(_lost)
	Net.found_changed.connect(func() -> void: hud.kitchens(Net.found))
	kitchen.cooks_changed.connect(_company)
	if ResourceLoader.exists("res://assets/sound/forest.wav"):
		forest.stream = load("res://assets/sound/forest.wav")
		forest.volume_db = -13
		forest.finished.connect(forest.play)
		add_child(forest)
		forest.play()
	hud.mode_text("Drawing: %s" % _mode_name())
	to_front()


func to_front() -> void:
	cooking = false
	mouse.flat = null
	touch.flat = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title_cam.make_current()
	view.use_camera(title_cam)
	kitchen.clear_cooks()
	hud.cooking(false)
	Net.search(true)


func start() -> void:
	Net.search(false)
	if not Net.open():
		hud.toast("Friends can't join right now, but you can cook alone.")
	kitchen.add_cook(1, 0, Net.my_name())
	_sit_down()


func go(where: String) -> void:
	hud.note("Knocking ...")
	Net.join(where)


func _joined(whole: Dictionary) -> void:
	Net.search(false)
	hud.note("")
	hud.toast("", 0.0)
	if cooking:                                               # back after a cut
		kitchen.clear_cooks()
	kitchen.become(whole)
	_sit_down()
	if _keep:
		var c := kitchen.my_cook()
		c.place = _keep[0]
		c.yaw = _keep[1]
		c.leaning = _keep[2]
		_keep = []


func _sit_down() -> void:
	cooking = true
	mouse.flat = kitchen.flat
	touch.flat = kitchen.flat
	mouse.point = view.size * Vector2(0.52, 0.62)
	hud.cooking(true)
	_company()
	_capture()


func _capture() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if cooking and not hud.pause.visible and not hud.touch else Input.MOUSE_MODE_VISIBLE


func leave() -> void:
	await Net.give_up()
	to_front()


func _failed(why: String) -> void:
	hud.note(why)
	if cooking:
		to_front()
		hud.note(why)


func _lost() -> void:
	var c := kitchen.my_cook()
	if c:
		_keep = [c.place, c.yaw, c.leaning]
	hud.toast("Connection lost. Coming back ...", 30.0)


func _company() -> void:
	var names := []
	for c in kitchen.cooks.values():
		if c.peer != kitchen.me():
			names.append(c.title)
	hud.company("With " + ", ".join(names) if names else "")


func _button(b: String) -> void:
	match b:
		"swap":
			kitchen.flat.swap()
			hud.did("swap")
		"stand":
			kitchen.toggle_lean(kitchen.my_cook())
		"menu":
			hud.show_pause(not hud.pause.visible)


func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and cooking:
		hud.show_pause(not hud.pause.visible)
		_capture()
	elif e is InputEventKey and e.pressed and e.physical_keycode == KEY_F3:
		_show_speed = not _show_speed
		hud.speed("")
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION and cooking and not hud.pause.visible and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		hud.touch = false
		hud.cooking(true)
		_capture()


var _show_speed := false


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if cooking:
				hud.show_pause(not hud.pause.visible)
			else:
				get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			touch.forget()


func _process(dt: float) -> void:
	_t += dt
	if not cooking:
		var a := -0.62 + sin(_t * 0.10) * 0.16
		title_cam.look_at_from_position(Vector3(sin(a) * 6.6 - 0.5, 1.75, cos(a) * 6.6), Vector3(-0.75, 1.62, 0))
		return
	if hud.pause.visible != (Input.mouse_mode == Input.MOUSE_MODE_VISIBLE) and not hud.touch:
		_capture()
	_hints()
	if _show_speed and _check == null:
		hud.speed("%d fps" % Engine.get_frames_per_second())


func _hints() -> void:
	var f := kitchen.flat
	if f == null or hud.pause.visible or _check:
		hud.hint("", "", "")
		return
	var c := kitchen.my_cook()
	if f.state == FlatHands.HOLDING:
		hud.did("take")
		if f.tilting and f.tilt.length() > 0.6:
			hud.did("tilt")
	if f.state == FlatHands.PRESSING and f._press_food is Dough:
		hud.did("press")
	if not c.leaning:
		hud.hint("lean", "Walk with WASD. Space to lean in.", "Left thumb walks. Tap to lean in.")
	elif not hud._done.has("take"):
		hud.hint("take", "Hold the left button to take something.", "Touch something and keep your finger down.")
	elif f.state == FlatHands.HOLDING and not hud._done.has("tilt"):
		hud.hint("tilt", "Hold the right button and move to tilt.", "Slide a second finger to tilt.")
	elif f.state == FlatHands.HOLDING and not hud._done.has("swap") and hud._done.has("tilt"):
		hud.hint("swap", "Q uses your other hand. This one keeps its hold.", "The hands button uses your other hand.")
	elif f.state == FlatHands.FREE and not hud._done.has("press") and hud._done.has("tilt"):
		hud.hint("press", "Lean on the dough.", "Lean on the dough.")
	else:
		hud.hint("", "", "")


# ------------------------------------------------------------ measuring

func _mode_name() -> String:
	return "simple" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else "new"


## the other way of drawing starts with the next launch
func _other_mode() -> void:
	var now := RenderingServer.get_current_rendering_method()
	var next := "mobile" if now == "gl_compatibility" else "gl_compatibility"
	var f := FileAccess.open("user://drawing.cfg", FileAccess.WRITE)
	f.store_string("config_version=5\n\n[rendering]\n\nrenderer/rendering_method=\"%s\"\nrenderer/rendering_method.mobile=\"%s\"\n" % [next, next])
	f.close()
	hud.mode_text("Close the game and open it again")


func speed_check() -> void:
	if _check:
		return
	_check = SpeedCheck.new()
	_check.kitchen = kitchen
	_check.hud = hud
	_check.finished.connect(func(t: String) -> void:
		_check = null
		hud.speed("")
		hud.toast(t, 30.0))
	add_child(_check)
