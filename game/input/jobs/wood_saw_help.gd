extends HandJob
## The other handle of the long saw: while a friend saws, take hold there with your empty hand and pull along. Then it goes twice as fast.

const GRIP := [{bar = Vector3(0, 0.215, -0.676), to = Vector3(0, 0.075, -0.674), r = 0.0160, back = Vector3(-1, 0, 0), diag = 6.0, mug = true}]
const TELL := 0.12

var _saw: Item
var _much := 0.0
var _told := 0.0
var _still := 0.0
var _over := true


func title() -> String:
	return "saw"


func motion() -> String:
	return "fro"


func fits(held: Item, hit: Dictionary) -> Item:
	if held:
		return null
	var w := f.cook.kitchen.get_node_or_null("Woods") as Woods
	if w == null:
		return null
	for it in f.cook.kitchen.items:
		if it.kind == "long_saw" and it.holders and it.holders[0].cook != f.cook:
			var far := it.global_transform * Vector3(0, 0.15, -0.675)
			var on: bool = not hit.is_empty() and (hit.collider is Trunk or hit.collider == it)
			var ray := f.cook.camera.project_ray_normal(f.at)
			var to := far - f.cook.camera.project_ray_origin(f.at)
			if Vector2(far.x - f.cook.place.x, far.z - f.cook.place.y).length() < 1.5 and (on or ray.cross(to).length() < 0.30 and ray.dot(to) > 0.0) and _busy(w, it):
				_saw = it
				return it
	return null


## is it in a trunk just now?
func _busy(w: Woods, it: Item) -> bool:
	return w.trunks.any(func(t: Trunk) -> bool: return Time.get_ticks_msec() * 0.001 - t.pulled < 1.2 and t.global_position.distance_to(it.global_position) < 2.4)


func begin(_on: Item, _at: Vector3) -> void:
	_much = 0.0
	_told = 0.0
	_still = 0.0
	_over = false


func work_at() -> Vector3:
	return _saw.global_position if is_instance_valid(_saw) else f.cook.head


func near() -> float:
	return 1.15


func frame(dt: float, drag: Vector2) -> Transform3D:
	var w := f.cook.kitchen.get_node("Woods") as Woods
	if not is_instance_valid(_saw) or _saw.holders.is_empty() or not _busy(w, _saw):
		_over = true
		return f._r.x if _saw == null else f.cook.global_frame() * f._r.x
	_still = 0.0 if absf(drag.y) > 0.0015 else _still + dt
	_much += absf(drag.y) * 6.5 if _still < 0.3 else 2.6 * dt
	_told += dt
	if _told > TELL and _much > 0.0:
		w.act("tug", [_saw.id, _much])
		_told = 0.0
		_much = 0.0
	var h := f.hand()
	h.mood = "fist"
	var g := _saw.drawn()
	return g * Grips.best({grips = GRIP}, 1.0, Vector3(0, 0.15, -0.675), Vector3(0, 0, -1))


func end(_moved: float, _seconds: float) -> void:
	_over = true


func busy() -> bool:
	return false
