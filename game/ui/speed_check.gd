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
	var s := Vector2(kitchen.view.view.size)
	var k := int(_t / 2.5)
	if k != _step:
		_step = k
		f.grip = false
	f.at = s * Vector2(0.5 + 0.30 * sin(_t * 1.9 + k), 0.55 + 0.20 * sin(_t * 2.7))
	if fmod(_t, 2.5) > 0.5:
		f.grip = true
	if _t >= LONG:
		f.grip = false
		_times.sort()
		var sum := 0.0
		for x in _times:
			sum += x
		var avg := 1000.0 * _times.size() / maxf(sum, 0.001)
		var slow := 1000.0 / _times[int(_times.size() * 0.99)]
		finished.emit("Average %d fps, slowest moments %d fps.\n%s, drawing: %s" % [round(avg), round(slow), OS.get_model_name(), RenderingServer.get_current_rendering_method()])
		queue_free()
