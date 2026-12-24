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
	# work the dough, then carry something around, in turn
	var k := int(_t / 2.5)
	var part := fmod(_t, 2.5)
	if k != _step:
		_step = k
		f.grip = false
	var what: Array = [["dough", Vector3(0, 0.05, 0)], ["bowl", Vector3(0.08, 0.06, 0)], ["dough", Vector3(0.03, 0.04, 0.02)], ["knife", Vector3(0, 0, 0.03)]][k % 4]
	var goal := Vector2(kitchen.view.view.size) * Vector2(0.5 + 0.22 * sin(_t * 1.9), 0.55 + 0.16 * sin(_t * 2.7))
	if part < 0.9 or what[0] == "dough":
		for it in kitchen.items:
			if it.kind == what[0]:
				goal = kitchen.my_cook().camera.unproject_position(it.global_transform * (what[1] as Vector3)) + Vector2(sin(_t * 5.0), cos(_t * 4.0)) * (14.0 if what[0] == "dough" else 0.0)
				break
	f.at = f.at.lerp(goal, 1.0 - exp(-9.0 * dt))
	f.grip = part > 0.7 and part < 2.4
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
