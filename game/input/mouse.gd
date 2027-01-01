class_name MouseInput
extends Node
## Mouse and keys, as in any first-person game: the mouse looks, the left button is the hand, WASD walks, Shift sprints, Space jumps.
## The right button, or G: throw it. Q: the other hand leads. R: back to its place with it. The wheel, or F: turn it.
## The wheel pressed down, or C: show friends what the dot is on. E does what the left button does.
## While a job runs, the mouse moves the hand instead of the head.

const TURN := 0.0021             # radians for one step of the mouse
var flat: FlatHands
var view: PixelView
var _on := false                 # let go of the button in the middle of some work, and it goes on: see Settings.works_on
const RELEASED := ["fishing_", "z_station", "wood_barrow"]      # jobs in which letting go is what one does
const LONG := 0.6                # seconds: shorter than this was a click


func _unhandled_input(e: InputEvent) -> void:
	if flat == null or e.device == InputEvent.DEVICE_ID_EMULATION or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if e is InputEventMouseMotion:
		if flat.working():
			flat.drag += e.relative / view.size.y
		else:
			flat.look += e.relative * Settings.way() * TURN * Settings.turn()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_SPACE:
		flat.hop = true
	elif e is InputEventKey and e.physical_keycode == KEY_Q and not e.echo:
		flat.swap = flat.swap or e.pressed
	elif e is InputEventKey and e.physical_keycode == KEY_R and not e.echo:
		flat.back = flat.back or e.pressed
	elif e is InputEventKey and e.physical_keycode == KEY_F and not e.echo:
		flat.turning = e.pressed
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_MIDDLE or e is InputEventKey and e.physical_keycode == KEY_C and not e.echo:
		flat.shows = flat.shows or e.pressed
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT or e is InputEventKey and e.physical_keycode == KEY_G and not e.echo:
		flat.hurl = e.pressed
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT or e is InputEventKey and e.physical_keycode == KEY_E and not e.echo:
		_hand(e.pressed)
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		flat.turn += 0.13 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -0.13


func _hand(down: bool) -> void:
	if not down and flat.grip and Settings.now.works_on and flat.working() and flat._t > LONG and _goes_on():
		_on = true
		return
	flat.grip = down and not _on
	_on = false


func _goes_on() -> bool:
	if flat._job == null:
		return true
	var file: String = flat._job.get_script().resource_path.get_file()
	return not RELEASED.any(func(w: String) -> bool: return file.begins_with(w))


func _process(_dt: float) -> void:
	if flat and _on and not flat.working():                  # done, or you walked away
		_on = false
		flat.grip = false
	if flat == null or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	flat.by_finger = false
	flat.fat = 0.022
	flat.hover = true
	var k := func(a: Key, b: Key) -> float: return float(Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b))
	flat.sprint = Input.is_physical_key_pressed(KEY_SHIFT)
	flat.walk = Vector2(k.call(KEY_D, KEY_RIGHT) - k.call(KEY_A, KEY_LEFT), k.call(KEY_S, KEY_DOWN) - k.call(KEY_W, KEY_UP))


## the menu is open, or the window lost the mouse: open the hand, stand still
func forget() -> void:
	_on = false
	if flat:
		flat.grip = false
		flat.hurl = false
		flat.turning = false
		flat.walk = Vector2.ZERO
