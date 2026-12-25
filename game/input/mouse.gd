class_name MouseInput
extends Node
## Mouse and keys, as in any first-person game: the mouse looks, the left button is the hand, WASD walks, Shift sprints, Space jumps.
## The right button, or G: throw it. Q: the other hand leads. E does what the left button does.
## While a job runs, the mouse moves the hand instead of the head.

const TURN := 0.0021             # radians for one step of the mouse
var flat: FlatHands
var view: PixelView


func _unhandled_input(e: InputEvent) -> void:
	if flat == null or e.device == InputEvent.DEVICE_ID_EMULATION or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if e is InputEventMouseMotion:
		if flat.working():
			flat.drag += e.relative / view.size.y
		else:
			flat.look += e.relative * TURN * Settings.turn()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_SPACE:
		flat.hop = true
	elif e is InputEventKey and e.physical_keycode == KEY_Q and not e.echo:
		flat.swap = flat.swap or e.pressed
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT or e is InputEventKey and e.physical_keycode == KEY_G and not e.echo:
		flat.hurl = e.pressed
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT or e is InputEventKey and e.physical_keycode == KEY_E and not e.echo:
		flat.grip = e.pressed
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		flat.turn += 0.13 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -0.13


func _process(_dt: float) -> void:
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
	if flat:
		flat.grip = false
		flat.hurl = false
		flat.walk = Vector2.ZERO
