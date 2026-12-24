class_name SpeedCheck
extends Node
## Cooks by itself for twenty seconds and counts pictures: the number that decides how the game is drawn on phones.

signal finished(result: String)
const LONG := 20.0
var kitchen: Kitchen
var hud: Hud
var _t := 0.0
var _times := PackedFloat32Array()
var _step := -1
var _last := 0


func _process(dt: float) -> void:
	var now := Time.get_ticks_usec()
	if _last and _t > 1.0:
		_times.append((now - _last) / 1000.0)
	_last = now
	_t += dt
	hud.speed("Speed check  %d" % ceil(LONG - _t))
	var f := kitchen.flat
	if f == null:
		queue_free()
		finished.emit("Stopped.")
		return
	# knead for a while, then stir, in turn: the two busiest things there are
	var part := fmod(_t, 5.0)
	var what := "dough" if part < 2.4 else ("ladle" if f.hand().held == null else "pot")
	if f.state == FlatHands.FREE or f.state == FlatHands.CARRY:
		for it in kitchen.items:
			if it.kind == what:
				f.look_to(it.global_position + Vector3.UP * 0.04)
				break
	if part < 2.2:
		f.grip = part > 0.3 and f.hand().held == null
	elif f.hand().held == null:
		f.grip = part > 2.6 and fmod(part, 0.4) < 0.1
	else:
		f.grip = part > 3.0 and part < 4.7
	f.drag = Vector2.from_angle(_t * 7.0) * 0.9 * dt
	if _t >= LONG:
		f.grip = false
		_times.sort()
		kitchen.tidy()
		var sum := 0.0
		for x in _times:
			sum += x
		var avg := 1000.0 * _times.size() / maxf(sum, 0.001)
		var slow := 1000.0 / _times[int(_times.size() * 0.99)]
		finished.emit("Average %d fps, slowest moments %d fps.\n%s, drawing: %s" % [round(avg), round(slow), OS.get_model_name(), RenderingServer.get_current_rendering_method()])
		queue_free()
