extends HandJob
## You took a piece off the tray in your left hand and keep pressing: the right hand goes on to the next one of that kind and the next, until you let go.
## So there is a handful for the board or the bread. It begins by itself, see SideTray.more().

const WAY := 0.17                # seconds from one to the next

var _next: Food
var _t := 0.0
var _over := true


func title() -> String:
	return "take"


func _heap() -> Heap:
	return f.cook.kitchen.get_node("Cuts").heap


func pace() -> float:
	return 0.09


func work_at() -> Vector3:
	return f.tray.pose().origin


func begin(on: Item, _at: Vector3) -> void:
	_next = on
	_t = 0.0
	_over = false


func lost() -> bool:
	return f.tray.held() == null


func frame(dt: float, _drag: Vector2) -> Transform3D:
	var it := f.hand().held
	if it == null or _over:
		_over = true
		return f.hand().aim
	if not is_instance_valid(_next) or _next.inside != f.tray.held():
		_next = f.tray.more(it)
		_t = 0.0
	if _next == null:
		_over = true
		return it.global_transform
	_t += dt
	var p: Vector3 = _next.global_transform * _next.heart() + Vector3.UP * (it.reach() * 0.5 + 0.02)
	var goal := Transform3D(f._turned(p, false), p)
	goal.origin -= goal.basis * (it as Food).heart()
	if _t >= WAY and it.global_position.distance_to(goal.origin) < 0.045 or _t > WAY * 3.0:
		if not _heap().add(it, _next):
			_over = true
			return goal
		Sfx.buzz(8)
		_next = f.tray.more(it)
		_t = 0.0
	return goal


func end(_moved: float, _seconds: float) -> void:
	_over = true


func busy() -> bool:
	return not _over
