class_name SpeedCheck
extends Node
## Cooks by itself for about twenty seconds and counts pictures, the same time for each picture one can choose in the menu.

signal finished(result: String)
const EACH := 7.0
const LONG := EACH * 3.0                                   # one EACH for each of PixelView.LOOKS
var kitchen: Kitchen
var hud: Hud
var view: PixelView
var _was := 0
var _look := 0
var _said := ""
var _t := 0.0
var _times := PackedFloat32Array()
var _step := -1
var _last := 0


func _ready() -> void:
	_was = view.look
	view.choose(0, false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0


func _exit_tree() -> void:
	view.choose(_was)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	Engine.max_fps = ProjectSettings.get_setting_with_override("application/run/max_fps")


func _sum_up() -> void:
	_times.sort()
	var sum := 0.0
	for x in _times:
		sum += x
	var avg := roundi(1000.0 * _times.size() / maxf(sum, 0.001))
	var slow := roundi(1000.0 / _times[int(_times.size() * 0.99)]) if _times else 0
	view.cost[_look] = "%d fps" % avg
	_said += "%s: %d fps, slowest %d.\n" % [PixelView.LOOKS[_look].title, avg, slow]
	_times.clear()


func _process(dt: float) -> void:
	var now := Time.get_ticks_usec()
	if _t >= EACH * (_look + 1) and _look + 1 < PixelView.LOOKS.size():
		_sum_up()
		_look += 1
		view.choose(_look, false)
		_last = 0
	if _last and _t - EACH * _look > 1.0:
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
	var part := fmod(_t, EACH) * 5.0 / EACH                  # the same work for each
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
		_sum_up()
		kitchen.straighten()                                # the same kitchen goes on afterwards
		finished.emit(_said + "%s, drawing: %s" % [OS.get_model_name(), RenderingServer.get_current_rendering_method()])
		queue_free()
