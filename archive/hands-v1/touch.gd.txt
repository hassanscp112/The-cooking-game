class_name TouchInput
extends Node
## Fingers: the first finger is the hand (it floats a little above the finger, so you see what you do),
## it grips or presses for as long as it stays down. A second finger tilts. Buttons are checked here too,
## because several fingers can be down at once.

var flat: FlatHands
var view: PixelView
var hud: Hud
var used := false
var _hand_finger := -1
var _tilt_finger := -1
var _walk_finger := -1
var _look_finger := -1
var _walk_from := Vector2.ZERO
var _at := Vector2.ZERO
var _rise := 0.0                 # how far the hand has floated up from the finger
var _pressed_at := 0.0
var _grip_wait := 0.0
var _tap := Vector2.ZERO


func above() -> float:
	# about 11 mm of glass, whatever the phone
	var dpi := DisplayServer.screen_get_dpi()
	var px := 11.0 / 25.4 * dpi if dpi > 0 else 70.0
	return px * view.size.y / maxf(1.0, get_window().size.y)


func _unhandled_input(e: InputEvent) -> void:
	if flat == null:
		return
	if e is InputEventScreenTouch:
		used = true
		if e.pressed:
			_down(e.index, e.position)
		else:
			_up(e.index, e.position)
	elif e is InputEventScreenDrag:
		if e.index == _hand_finger:
			_at = e.position
		elif e.index == _tilt_finger:
			flat.tilt = (flat.tilt + e.relative * 0.0085).clamp(Vector2(-2.6, -1.9), Vector2(2.6, 1.9))
		elif e.index == _walk_finger:
			var d: Vector2 = (e.position - _walk_from) / 90.0
			flat.walk = d.limit_length(1.0) if d.length() > 0.15 else Vector2.ZERO
			hud.stick(_walk_from, flat.walk)
		elif e.index == _look_finger:
			flat.look += e.relative * 0.0052


func _down(i: int, p: Vector2) -> void:
	var b := hud.button_at(p)
	if b != "":
		hud.press(b)
		return
	if not flat.cook.leaning:
		_tap = p
		_pressed_at = Time.get_ticks_msec()
		if p.x < view.size.x * 0.42 and _walk_finger < 0:
			_walk_finger = i
			_walk_from = p
			hud.stick(p, Vector2.ZERO)
		elif _look_finger < 0:
			_look_finger = i
		return
	if _hand_finger < 0:
		_hand_finger = i
		_at = p
		_rise = 0.0 if flat.hand().held == null else 1.0
		_grip_wait = 0.045           # let the hand arrive under the finger before it closes
	elif _tilt_finger < 0:
		_tilt_finger = i
		flat.tilting = true


func _up(i: int, p: Vector2) -> void:
	if i == _hand_finger:
		_hand_finger = -1
		flat.grip = false
	elif i == _tilt_finger:
		_tilt_finger = -1
		flat.tilting = false
	elif i == _walk_finger:
		_walk_finger = -1
		flat.walk = Vector2.ZERO
		hud.stick(Vector2.ZERO, Vector2.ZERO, false)
	elif i == _look_finger:
		_look_finger = -1
	if not flat.cook.leaning and Time.get_ticks_msec() - _pressed_at < 260 and p.distance_to(_tap) < 24.0:
		flat.cook.kitchen.toggle_lean(flat.cook)


func _process(dt: float) -> void:
	if flat == null or not used:
		return
	flat.edge_turn = _hand_finger >= 0
	flat.fat = 0.042
	if _hand_finger >= 0:
		_rise = move_toward(_rise, 1.0 if flat.hand().held else 0.55, dt * 4.0)
		flat.at = view.to_view(_at - Vector2(0, above() * _rise)).clamp(Vector2.ONE, Vector2(view.view.size) - Vector2.ONE)
		_grip_wait -= dt
		if _grip_wait <= 0.0:
			flat.grip = true


## a call or a locked screen: open the hand, forget the fingers
func forget() -> void:
	_hand_finger = -1
	_tilt_finger = -1
	_walk_finger = -1
	_look_finger = -1
	if flat:
		flat.grip = false
		flat.tilting = false
		flat.walk = Vector2.ZERO
