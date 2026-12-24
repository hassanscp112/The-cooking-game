class_name MouseInput
extends Node
## Mouse and keys: the mouse is the hand, left button grips or presses, right button tilts,
## the wheel brings the hand nearer, Q swaps hands, WASD walks, Space stands up or leans in.

var flat: FlatHands
var view: PixelView
var used := false                # true once a real mouse has moved
var point := Vector2(640, 470)


func _unhandled_input(e: InputEvent) -> void:
	if flat == null or e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseMotion:
		used = true
		if not flat.cook.leaning:
			flat.look += e.relative * 0.0030
		elif flat.tilting:
			flat.tilt = (flat.tilt + e.relative * 0.0062).clamp(Vector2(-2.6, -1.9), Vector2(2.6, 1.9))
		else:
			point = (point + e.relative).clamp(Vector2(4, 4), view.size - Vector2(4, 4))
	elif e is InputEventMouseButton:
		used = true
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				flat.grip = e.pressed
			MOUSE_BUTTON_RIGHT:
				flat.tilting = e.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if e.pressed:
					flat.lift = clampf(flat.lift - 0.03, 0.0, 0.45)
			MOUSE_BUTTON_WHEEL_DOWN:
				if e.pressed:
					flat.lift = clampf(flat.lift + 0.03, 0.0, 0.45)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_Q:
				flat.swap()
			KEY_SPACE:
				flat.cook.kitchen.toggle_lean(flat.cook)


func _process(_dt: float) -> void:
	if flat == null or not used:
		return
	flat.at = view.to_view(point)
	var k := func(a: Key, b: Key) -> float: return float(Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b))
	flat.walk = Vector2(k.call(KEY_D, KEY_RIGHT) - k.call(KEY_A, KEY_LEFT), k.call(KEY_S, KEY_DOWN) - k.call(KEY_W, KEY_UP))
