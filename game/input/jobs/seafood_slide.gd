extends HandJob
## A full narrow iron over a bowl, a pot or a pan: press, and your left hand strips it, and everything drops in, the tip's piece first.

const STRIPS := 0.75             # seconds for a full one

var _iron: ThinSkewer
var _on: Item
var _t := 0.0
var _busy := false


func title() -> String:
	return "strip"


func _threads() -> Threads:
	var s := f.cook.kitchen.get_node_or_null("Seafood") as Seafood
	return s.threads if s else null


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is ThinSkewer or _threads() == null:
		_busy = false
		return null
	if _busy:
		return held
	if hit.is_empty() or not _threads().has(held):
		return null
	var it: Item = hit.collider as Item
	if it == null or not it.is_vessel():
		it = f.cook.kitchen.vessel_at(hit.position, held)
	return it if it and it != held else null


func begin(on: Item, _at: Vector3) -> void:
	if _busy:
		return
	_iron = f.hand().held
	_on = on
	_t = 0.0
	_busy = true


func hover(dt: float) -> Variant:
	return frame(dt, Vector2.ZERO) if _busy else null


func _rim() -> Vector3:
	var p := _on.global_position
	p.y = f.cook.kitchen.rim_of(_on)
	return p


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var all := _threads()
	if not is_instance_valid(_on) or _iron != f.hand().held or not f._near(_on.global_position):
		_stop()
		return f.hand().aim
	var to := f.cook.facing()
	var iron := (to * Vector3(-0.52, -0.62, -0.62)).normalized()          # down into it, away from you
	var y := Vector3.UP - iron * iron.y
	y = y.normalized()
	var b := Basis(y.cross(-iron), y, -iron)
	var go := clampf((_t - 0.30) / STRIPS, 0.0, 1.0)
	if go > 0.0:
		all.shift[_iron.id] = go * 0.45
		var bits: Array = all.on.get(_iron.id, [])
		if bits and bits[-1].at > 0.445:
			all.pull(_iron, 1, iron * 0.4 + Vector3.DOWN * 0.4 + Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35)))
			Sfx.play("squish", _rim(), 0.25, 1.4)
			Sfx.buzz(8)
	if go >= 1.0 or _t > 0.35 and not all.has(_iron):
		if all.has(_iron):
			all.pull(_iron, 99, iron * 0.4 + Vector3.DOWN * 0.4)
		_stop()
	return Transform3D(b, _rim() + Vector3.UP * 0.045 - iron * 0.47 + to * Vector3(0, 0, 0.02))


func left(_dt: float) -> Variant:
	var o := f.cook.hands[1]
	o.mood = "squeeze"
	o.push = 0.8
	var go := clampf((_t - 0.30) / STRIPS, 0.0, 1.0)
	var p := _iron.global_transform * Vector3(0, 0, -(Threads.STARTS - 0.01 + go * 0.41))
	var arm := f._arm(p, -1.0)
	var z := (Vector3(arm.x, 0, arm.z).normalized() + Vector3.UP * 0.35).normalized()
	var y := (Vector3.UP - z * z.y).normalized()
	var b := Basis(y.cross(z), y, z)
	return [Transform3D(b, p - b * Vector3(0, -0.035, -0.080)), 0.10]


func _stop() -> void:
	_busy = false
	if _iron and is_instance_valid(_iron):
		_threads().shift.erase(_iron.id)


func work_at() -> Vector3:
	return _rim() if is_instance_valid(_on) else f.cook.head


func near() -> float:
	return 0.60


func end(_moved: float, _seconds: float) -> void:
	pass


func busy() -> bool:
	return _busy
