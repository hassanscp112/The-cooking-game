class_name Thumb
extends Node
## Somebody with a controller in their hands, for the tests: sticks, triggers, buttons, and a thumb that is neither quick nor exact.

var LATE := 11                   # pictures until the thumb answers what the eye saw
var hasty := 3.4                 # how quickly they try to get there
var dev := 0
var c: Cook                      # whose eyes
var _noise := RandomNumberGenerator.new()


func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = dev
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)


func btn(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = dev
	e.button_index = b
	e.pressed = down
	e.pressure = 1.0 if down else 0.0
	Input.parse_input_event(e)


func tap(b: JoyButton, secs := 0.06) -> void:
	btn(b, true)
	await wait(secs)
	btn(b, false)
	await wait(0.05)


func left(v: Vector2) -> void:
	axis(JOY_AXIS_LEFT_X, v.x)
	axis(JOY_AXIS_LEFT_Y, v.y)


func right(v: Vector2) -> void:
	axis(JOY_AXIS_RIGHT_X, v.x)
	axis(JOY_AXIS_RIGHT_Y, v.y)


## 0 the right trigger, 1 the left one
func pull(n: int, down: bool) -> void:
	axis(JOY_AXIS_TRIGGER_RIGHT if n == 0 else JOY_AXIS_TRIGGER_LEFT, 1.0 if down else 0.0)


func squeeze(n := 0, secs := 0.12) -> void:
	pull(n, true)
	await wait(secs)
	pull(n, false)
	await wait(0.05)


func frame() -> void:
	await get_tree().process_frame


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


## how far what one wants is from the middle of the picture, radians to the right and down
func off(p: Vector3) -> Vector2:
	var d := p - c.head
	return Vector2(-wrapf(atan2(-d.x, -d.z) - c.yaw, -PI, PI), c.pitch - atan2(d.y, Vector2(d.x, d.z).length()))


## Turns to it with the right stick until `there` says it is meant, or so many seconds are over. Gives back how long it took, or -1
func human(p: Callable, there: Callable, most := 6.0) -> float:
	var seen: Array[Vector2] = []
	var thumb := Vector2.ZERO
	var drift := Vector2.ZERO
	var t := 0.0
	var on := 0
	while t < most:
		seen.append(off(p.call()))
		var e: Vector2 = seen[maxi(0, seen.size() - 1 - LATE)]
		if t < LATE / 60.0:
			e = Vector2.ZERO
		drift = drift * 0.92 + Vector2(_noise.randfn(), _noise.randfn()) * 0.03
		var fast := e * hasty                                # so quickly they would like to turn, radians a second, and they know their stick
		var want := Vector2.ZERO
		if e.length() > 0.006:
			want = fast.normalized() * (PadInput.REST + (PadInput.FULL - PadInput.REST) * minf(1.0, pow(fast.length() / PadInput.TURN.x, 1.0 / 1.9))) + drift
		thumb = thumb.move_toward(want, 9.0 / 60.0)
		right(thumb.limit_length(1.0))
		await frame()
		t += 1.0 / 60
		on = on + 1 if there.call() else 0
		if on > LATE + 3:                                    # seen, and the thumb lets go
			right(Vector2.ZERO)
			await wait(0.1)
			return t if there.call() else await human(p, there, most - t)
	right(Vector2.ZERO)
	return -1.0


## walks there with the left stick, looking wherever they look
func goes(to: Vector2, near := 0.25, most := 8.0) -> bool:
	var t := 0.0
	while c.place.distance_to(to) > near and t < most:
		var d := to - c.place
		var way := c.facing().inverse() * Vector3(d.x, 0, d.y)
		left(Vector2(way.x, way.z).normalized() * clampf(d.length() * 1.6, 0.45, 1.0))
		await frame()
		t += 1.0 / 60
	left(Vector2.ZERO)
	await wait(0.2)
	return t < most
