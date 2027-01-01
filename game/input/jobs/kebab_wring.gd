extends HandJob
## Chopped onion is wet, and wet meat slides off the iron. Hold the heap over the water bowl and keep pressing: both hands squeeze the juice out of it.

const BEAT := 0.55

var _p: Mince
var _bowl: Item
var _phase := 0.0
var _done := false


func title() -> String:
	return "squeeze"


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is Mince or hit.is_empty() or not hit.collider is Item or hit.collider.kind != "water_bowl" or f.cook.kitchen.get_node_or_null("Manqal") == null:
		return null
	return hit.collider if held.mix.parts.get("onion_water", 0.0) > 1.0 else null


func hover(_dt: float) -> Variant:
	return _pose(0.17)


func _pose(high: float) -> Transform3D:
	var o: Variant = f.over if f.over else _bowl
	var p: Vector3 = (o.global_position if is_instance_valid(o) else f.hand().aim.origin) + Vector3.UP * high
	return Transform3D(f._turned(p, false), p)


func begin(on: Item, _at: Vector3) -> void:
	_p = f.hand().held
	_bowl = on
	_phase = 0.0
	_done = false


func work_at() -> Vector3:
	return _bowl.global_position + Vector3.UP * 0.08 if is_instance_valid(_bowl) else f.hand().aim.origin


func frame(dt: float, _drag: Vector2) -> Transform3D:
	if not is_instance_valid(_p) or f.hand().held != _p or not is_instance_valid(_bowl):
		return f.hand().aim
	_phase += dt / BEAT
	if _phase >= 1.0:
		_phase = fmod(_phase, 1.0)
		_done = false
	var hard := smoothstep(0.10, 0.45, _phase) * (1.0 - smoothstep(0.65, 0.95, _phase))
	_p.mound.scale = Vector3(1.0 - 0.16 * hard, 1.0 + 0.10 * hard, 1.0 - 0.16 * hard)
	if _phase > 0.42 and not _done:
		_done = true
		var m := f.cook.kitchen.get_node("Manqal") as Manqal
		m.butcher.wring(_p, _bowl)
		Sfx.buzz(16)
	return _pose(0.135 - 0.012 * hard)


func end(_moved: float, _seconds: float) -> void:
	if is_instance_valid(_p):
		_p.mound.scale = Vector3.ONE


func motion() -> String:
	return "still"
